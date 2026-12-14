"""Reading, writing and editing the Localizable .strings and .stringsdict files for Tools/lokalise.py."""

import html
import json
import plistlib
import re
import subprocess
import sys

INTEGER = re.compile(r"%(\d+\$)?l?[di]")


def parse(table, data):
    if not data:
        return {}
    if table.endswith(".stringsdict"):
        return plistlib.loads(data)
    # .strings files are old-style property lists; only plutil reads them.
    result = subprocess.run(["plutil", "-convert", "json", "-o", "-", "-"], input=data, capture_output=True, check=True)
    return json.loads(result.stdout)


def serialize(table, entries):
    if table.endswith(".stringsdict"):
        return plistlib.dumps(entries)

    def quoted(text):
        escaped = text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t")
        return f'"{escaped}"'

    return "".join(f"{quoted(key)} = {quoted(value)};\n" for key, value in entries.items()).encode()


def normalized(table, entries, forms):
    """Entries as Lokalise exports them: integer counts as %li, only the language's plural categories."""
    if entries is None or table.endswith(".strings"):
        return entries

    def rule(categories):
        result = {}
        for category, text in categories.items():
            if category == "NSStringFormatValueTypeKey":
                result[category] = "li" if text in ("d", "i", "ld", "li") else text
            elif category.startswith("NSString"):
                result[category] = text
            elif category in forms:
                result[category] = INTEGER.sub(lambda match: f"%{match.group(1) or ''}li", text)
        return result

    return {
        key: {name: rule(value) if isinstance(value, dict) else value for name, value in entry.items()}
        for key, entry in entries.items()
    }


# MARK: - Editing files in place

PLIST_HEADER = (
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n'
    '<plist version="1.0">\n'
)
STRINGS_ENTRY = re.compile(r'/\*.*?\*/|//[^\n]*|"(?P<key>(?:[^"\\]|\\.)*)"\s*=\s*"(?:[^"\\]|\\.)*"\s*;', re.S)
STRINGSDICT_ENTRY = re.compile(r"^    <key>(?P<key>[^<]*)</key>\n    <dict>\n.*?\n    </dict>\n", re.M | re.S)


def spans(table, text):
    """Each entry's (start, end, start of the comment lines right above it) by key."""
    found = {}
    if table.endswith(".stringsdict"):
        for match in STRINGSDICT_ENTRY.finditer(text):
            found[html.unescape(match["key"])] = (match.start(), match.end(), match.start())
        return found
    comment = None
    for match in STRINGS_ENTRY.finditer(text):
        if match["key"] is None:
            # A comment block belongs to the entry right below it.
            joined = comment is not None and text[comment[1] : match.start()].count("\n") == 1
            comment = (comment[0] if joined else match.start(), match.end())
            continue
        line_start = text.rfind("\n", 0, match.start()) + 1
        start = line_start
        if comment and text[comment[1] : line_start].strip() == "" and text[comment[1] : line_start].count("\n") == 1:
            start = text.rfind("\n", 0, comment[0]) + 1
        end = text.find("\n", match.end())
        key = match["key"]
        try:
            key = json.loads(f'"{key}"')
        except ValueError:
            pass
        found[key] = (line_start, len(text) if end == -1 else end + 1, start)
        comment = None
    return found


def entry_text(table, key, value):
    if table.endswith(".strings"):
        return serialize(table, {key: value}).decode()

    def escaped(text):
        return html.escape(text, quote=False)

    lines = [f"    <key>{escaped(key)}</key>", "    <dict>"]
    for name, item in value.items():
        lines.append(f"      <key>{escaped(name)}</key>")
        if isinstance(item, dict):
            lines.append("      <dict>")
            for rule, text in item.items():
                lines += [f"        <key>{escaped(rule)}</key>", f"        <string>{escaped(text)}</string>"]
            lines.append("      </dict>")
        else:
            lines.append(f"      <string>{escaped(item)}</string>")
    return "\n".join(lines + ["    </dict>"]) + "\n"


def incomplete_plural(entry):
    """Whether a stringsdict entry lacks a plural its format names, or one lacks "other", which iOS falls back to."""
    if not isinstance(entry, dict):
        return False
    named = re.findall(r"%(?:\d+\$)?#@(\w+)@", entry.get("NSStringLocalizedFormatKey", ""))
    return any(not isinstance(entry.get(name), dict) for name in named) or any(
        isinstance(rule, dict) and rule.get("NSStringFormatSpecTypeKey") == "NSStringPluralRuleType" and not rule.get("other")
        for rule in entry.values()
    )


def merged(table, current, lokalise, english_text, forms):
    """current's text with the entries English has added, changed or removed to match lokalise.

    Edits keep the file's order, comments and formatting; entries English lacks stay, and so does an
    entry when Lokalise's has a plural without "other". A removed entry's comment goes with it, and an
    added one comes after the entry English has before it, with English's comment.
    """
    if table.endswith(".stringsdict") and "\n  </dict>" not in current and not parse(table, current.encode()):
        current = PLIST_HEADER + "  <dict>\n  </dict>\n</plist>\n"
    entries, where = parse(table, current.encode()), spans(table, current)
    english, english_where = parse(table, english_text.encode()), spans(table, english_text)
    for text, positions, parsed in ((current, where, entries), (english_text, english_where, english)):
        if set(positions) != set(parsed):
            sys.exit(f"Couldn't find every {table} entry in its text: {sorted(set(parsed) ^ set(positions))[:5]}")
    # plutil returns keys in no particular order, so English's order comes from its text.
    english_order = sorted(english, key=lambda key: english_where[key][0])
    edits, additions, order = [], {}, {key: index for index, key in enumerate(english_order)}
    expected = dict(entries)
    for key in english_order:
        if key in lokalise and incomplete_plural(lokalise[key]):
            continue
        if key in where:
            start, end, comment_start = where[key]
            if key not in lokalise:
                edits.append((comment_start, end, ""))
                del expected[key]
            elif normalized(table, {key: entries[key]}, forms) != normalized(table, {key: lokalise[key]}, forms):
                edits.append((start, end, entry_text(table, key, lokalise[key])))
                expected[key] = lokalise[key]
        elif key in lokalise:
            present = [other for other in where if other in order]
            before = max((other for other in present if order[other] < order[key]), key=order.get, default=None)
            after = min((other for other in present if order[other] > order[key]), key=order.get, default=None)
            if before is not None:
                at = where[before][1]
            elif after is not None:
                at = where[after][2]
            else:
                at = current.rfind("\n  </dict>") + 1 if table.endswith(".stringsdict") else len(current)
            expected[key] = lokalise[key]
            comment = english_text[english_where[key][2] : english_where[key][0]] if table.endswith(".strings") else ""
            additions.setdefault(at, []).append(comment + entry_text(table, key, lokalise[key]))
    replaces_last = any(end == len(current) and replacement for _, end, replacement in edits)
    for at, texts in additions.items():
        lead = "\n" if at == len(current) and current and not current.endswith("\n") and not replaces_last else ""
        edits.append((at, at, lead + "".join(texts)))
    text = current
    # Apply from the end, so earlier offsets stay valid.
    for start, end, replacement in sorted(edits, key=lambda edit: (edit[0], edit[1]), reverse=True):
        text = text[:start] + replacement + text[end:]
    # Unusual layouts, such as two entries on one line, would otherwise lose an entry.
    if parse(table, text.encode()) != expected:
        sys.exit(f"Editing {table} in place went wrong; format it one entry per line and pull again.")
    return text
