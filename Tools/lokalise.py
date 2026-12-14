#!/usr/bin/env python3
"""Syncs Core/Localization's Localizable tables with the Quran iOS project on Lokalise.

    Tools/lokalise.py push [--since REV]  upload English and translation changes, and delete keys English dropped
    Tools/lokalise.py pull                write Lokalise's translations into the translation files

The repo owns English: a push replaces Lokalise's English, and a pull never writes it. Translations
merge per string and per plural variable: a push uploads a translation the repo changed since REV
while Lokalise still has REV's value, or whose English changed too; otherwise a reviewer's edit on
Lokalise wins. Without REV, a push only adds translations Lokalise lacks. A pull edits translation
files entry by entry, keeping their order and comments. The Lokalise workflow pushes from main;
pushing a local checkout needs --force. Reads the API token from LOKALISE_API_TOKEN. Needs macOS for plutil.
"""

import argparse
import base64
import html
import io
import json
import os
import plistlib
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request
import zipfile
from pathlib import Path

PROJECT_ID = os.environ.get("LOKALISE_PROJECT_ID", "669579836b19d4076eb6f4.29348498")
API = f"https://api.lokalise.com/api2/projects/{PROJECT_ID}"
ROOT = Path(__file__).resolve().parent.parent
RESOURCES = Path("Core/Localization/Sources/Resources")
TABLES = ("Localizable.strings", "Localizable.stringsdict")
# Repo localization: Lokalise language code.
LANGUAGES = {
    "ar": "ar", "de": "de", "en": "en", "es": "es_US", "fa": "fa", "fr": "fr", "kk": "kk", "ms": "ms",
    "nl": "nl", "pt": "pt", "ru": "ru", "tr": "tr", "ug": "ug", "uz": "uz", "vi": "vi", "zh": "zh_CN",
}
TRANSLATIONS = [language for language in LANGUAGES if language != "en"]
INTEGER = re.compile(r"%(\d+\$)?l?[di]")


def lokalise_filename(table):
    return f"%LANG_ISO%.lproj/{table}"


# MARK: - Lokalise API


def request(method, path, body=None):
    token = os.environ.get("LOKALISE_API_TOKEN") or sys.exit("Set LOKALISE_API_TOKEN.")
    data = None if body is None else json.dumps(body).encode()
    headers = {"X-Api-Token": token, "Accept": "application/json", "Content-Type": "application/json"}
    for attempt in range(6):
        try:
            with urllib.request.urlopen(urllib.request.Request(API + path, data, headers, method=method), timeout=120) as r:
                return json.load(r)
        except urllib.error.HTTPError as error:
            # Lokalise allows 6 requests a second and one concurrent request per token.
            retry = error.code == 429 or error.code >= 500
            problem = f"HTTP {error.code}: {error.read().decode(errors='replace')}"
        except (urllib.error.URLError, TimeoutError) as error:
            retry, problem = True, str(error)
        if not retry or attempt == 5:
            sys.exit(f"{method} {path.split('?')[0]}: {problem}")
        time.sleep(2**attempt)


def upload(language, table, content, *, replace_modified, tag_new_keys=False):
    body = {
        "data": base64.b64encode(content).decode(),
        "filename": lokalise_filename(table),
        "lang_iso": LANGUAGES[language],
        "skip_detect_lang_iso": True,
        # Lokalise's universal placeholders would turn "[%d]" into "%d" and "%d" into "%li" on export.
        "convert_placeholders": False,
        "detect_icu_plurals": False,
        "replace_modified": replace_modified,
        # Cleanup mode deletes every key missing from the file, other tables' keys included.
        "cleanup_mode": False,
        "apply_tm": False,
        "use_automations": False,
    }
    if tag_new_keys:
        body |= {"tags": ["needs-review"], "tag_inserted_keys": True, "tag_updated_keys": False, "tag_skipped_keys": False}
    process_id = request("POST", "/files/upload", body)["process"]["process_id"]
    deadline = time.monotonic() + 600
    while time.monotonic() < deadline:
        process = request("GET", f"/processes/{process_id}")["process"]
        if process["status"] == "finished":
            for file in process["details"]["files"]:
                print(
                    f"{language}/{table}: {file['key_count_inserted']} inserted, "
                    f"{file['key_count_updated']} updated, {file['key_count_skipped']} skipped"
                )
            return
        if process["status"] in ("failed", "cancelled"):
            sys.exit(f"{language}/{table}: upload {process['status']}: {process.get('message', '')}")
        time.sleep(1)
    sys.exit(f"{language}/{table}: upload {process_id} did not finish in 10 minutes.")


def download():
    """Lokalise's tables by (language, table): the exported bytes and their entries."""
    body = {
        "format": "strings",
        "original_filenames": True,
        "directory_prefix": "",
        "filter_filenames": [lokalise_filename(table) for table in TABLES],
        "filter_langs": list(LANGUAGES.values()),
        "language_mapping": [
            {"original_language_iso": code, "custom_language_iso": language}
            for language, code in LANGUAGES.items()
            if code != language
        ],
        # Leave untranslated strings out; Localizations.swift falls back to English for them.
        "export_empty_as": "skip",
        "export_sort": "first_added",
        "placeholder_format": "raw",
        "include_description": True,
        "add_newline_eof": True,
    }
    bundle_url = request("POST", "/files/download", body)["bundle_url"]
    with urllib.request.urlopen(bundle_url, timeout=120) as response:
        bundle = zipfile.ZipFile(io.BytesIO(response.read()))
    files = {}
    for language in LANGUAGES:
        for table in TABLES:
            name = f"{language}.lproj/{table}"
            if name not in bundle.namelist():
                sys.exit(f"Lokalise's export has no {name}.")
            data = bundle.read(name)
            files[language, table] = (data, parse(table, data))
    return files


def plural_forms():
    """The plural categories Lokalise keeps, by repo localization."""
    codes = {code: language for language, code in LANGUAGES.items()}
    languages = request("GET", "/languages?limit=500")["languages"]
    return {codes[entry["lang_iso"]]: set(entry["plural_forms"]) for entry in languages if entry["lang_iso"] in codes}


# MARK: - String tables


def parse(table, data):
    if not data:
        return {}
    if table.endswith(".stringsdict"):
        return plistlib.loads(data)
    # .strings files are old-style property lists; only plutil reads them.
    result = subprocess.run(["plutil", "-convert", "json", "-o", "-", "-"], input=data, capture_output=True, check=True)
    return json.loads(result.stdout)


def read(language, table, revision=None):
    """The table's entries, or None when it doesn't exist at revision."""
    path = RESOURCES / f"{language}.lproj" / table
    if revision is None:
        if not (ROOT / path).exists():
            sys.exit(f"{path} is missing; add it, even empty, for every language in LANGUAGES.")
        return parse(table, (ROOT / path).read_bytes())
    spec = f"{revision}:{path}"
    if subprocess.run(["git", "cat-file", "-e", spec], cwd=ROOT, capture_output=True).returncode != 0:
        return None
    return parse(table, subprocess.run(["git", "show", spec], cwd=ROOT, capture_output=True, check=True).stdout)


def serialize(table, entries):
    if table.endswith(".stringsdict"):
        return plistlib.dumps(entries)

    def quoted(text):
        escaped = text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t")
        return f'"{escaped}"'

    return "".join(f"{quoted(key)} = {quoted(value)};\n" for key, value in entries.items()).encode()


# MARK: - Editing files in place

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
    """Whether a stringsdict entry has a plural without "other", the form iOS falls back to."""
    return isinstance(entry, dict) and any(
        isinstance(rule, dict) and rule.get("NSStringFormatSpecTypeKey") == "NSStringPluralRuleType" and not rule.get("other")
        for rule in entry.values()
    )


def merged(table, current, lokalise, english_text, forms):
    """current's text with the entries English has added, changed or removed to match lokalise.

    Edits keep the file's order, comments and formatting; entries English lacks stay, and so does an
    entry when Lokalise's has a plural without "other". A removed entry's comment goes with it, and an
    added one comes after the entry English has before it, with English's comment.
    """
    entries, where = parse(table, current.encode()), spans(table, current)
    english, english_where = parse(table, english_text.encode()), spans(table, english_text)
    for text, positions, parsed in ((current, where, entries), (english_text, english_where, english)):
        if set(positions) != set(parsed):
            sys.exit(f"Couldn't find every {table} entry in its text: {sorted(set(parsed) ^ set(positions))[:5]}")
    # plutil returns keys in no particular order, so English's order comes from its text.
    english_order = sorted(english, key=lambda key: english_where[key][0])
    edits, additions, order = [], {}, {key: index for index, key in enumerate(english_order)}
    for key in english_order:
        if key in lokalise and incomplete_plural(lokalise[key]):
            continue
        if key in where:
            start, end, comment_start = where[key]
            if key not in lokalise:
                edits.append((comment_start, end, ""))
            elif normalized(table, {key: entries[key]}, forms) != normalized(table, {key: lokalise[key]}, forms):
                edits.append((start, end, entry_text(table, key, lokalise[key])))
        elif key in lokalise:
            before = max((other for other in where if other in order and order[other] < order[key]), key=order.get, default=None)
            if before is not None:
                at = where[before][1]
            else:
                at = current.rfind("\n  </dict>") + 1 if table.endswith(".stringsdict") else len(current)
            comment = english_text[english_where[key][2] : english_where[key][0]] if table.endswith(".strings") else ""
            additions.setdefault(at, []).append(comment + entry_text(table, key, lokalise[key]))
    for at, texts in additions.items():
        lead = "\n" if at == len(current) and current and not current.endswith("\n") else ""
        edits.append((at, at, lead + "".join(texts)))
    text = current
    # Apply from the end, so earlier offsets stay valid.
    for start, end, replacement in sorted(edits, key=lambda edit: (edit[0], edit[1]), reverse=True):
        text = text[:start] + replacement + text[end:]
    return text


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


def entries_to_upload(base, lokalise, repo, *, new_keys=frozenset(), english_changed=frozenset()):
    """The keys whose repo translation Lokalise should take, and the keys both changed since base.

    A key new to Lokalise, or one Lokalise lacks with no base, takes the repo's translation. A key the
    repo changed since base does too if Lokalise still has base's value or its English changed. A
    translation a reviewer cleared stays cleared.
    """
    upload, conflicts = [], []
    for key, value in repo.items():
        if value == lokalise.get(key):
            continue
        if key not in lokalise and (base is None or key in new_keys):
            upload.append(key)
        elif base is None:
            conflicts.append(key)
        elif value == base.get(key):
            continue
        elif lokalise.get(key) == base.get(key) or key in english_changed:
            upload.append(key)
        else:
            conflicts.append(key)
    return upload, conflicts


def by_variable(table, entries):
    """entries with each stringsdict entry split as Lokalise keys it: "key" and "key::variable"."""
    if entries is None or table.endswith(".strings"):
        return entries
    split = {}
    for key, entry in entries.items():
        for name, value in entry.items():
            split[f"{key}::{name}" if isinstance(value, dict) else key] = value
    return split


def upload_entries(table, keys, repo, lokalise):
    """The repo entries to upload for keys. A stringsdict entry sends Lokalise's other variables."""
    if table.endswith(".strings"):
        return {key: repo[key] for key in keys}
    chosen = {}
    for key in keys:
        entry = key.split("::", 1)[0]
        chosen.setdefault(entry, set()).add(key)
    return {
        entry: {
            name: value if (f"{entry}::{name}" if isinstance(value, dict) else entry) in parts else lokalise.get(entry, {}).get(name, value)
            for name, value in repo[entry].items()
        }
        for entry, parts in chosen.items()
    }


def lokalise_key_names(table, entries):
    if table.endswith(".strings"):
        return set(entries)
    # Lokalise splits each stringsdict entry into its format key and a "key::variable" key per plural.
    return set(entries) | {
        f"{key}::{variable}" for key, entry in entries.items() for variable, rule in entry.items() if isinstance(rule, dict)
    }


def differing_keys(old, new):
    return sorted(key for key in old.keys() | new.keys() if old.get(key) != new.get(key))


def keys_to_delete(keys, expected):
    """Lokalise keys of a Localizable table that English no longer has; other files' keys never."""
    removed = []
    for key in keys:
        table = next((t for t in TABLES if key["filenames"].get("ios") == lokalise_filename(t)), None)
        if table and key["key_name"]["ios"] not in expected[table]:
            removed.append(key)
    return removed


# MARK: - Commands


def git(*arguments):
    return subprocess.run(["git", *arguments], cwd=ROOT, capture_output=True).returncode == 0


def push(since, max_deletions, force):
    if os.environ.get("GITHUB_ACTIONS") != "true" and not force:
        sys.exit("The Lokalise workflow pushes main. Pass --force to push this checkout's files.")
    if since and not git("merge-base", "--is-ancestor", since, "HEAD"):
        print(f"{since} isn't in this branch's history; only adding translations Lokalise lacks.")
        since = None
    forms = plural_forms()
    lokalise = download()
    new_keys, english_changed = {}, {}
    for table in TABLES:
        # Plurals merge variable by variable, as Lokalise keys them, so an edit to one leaves the others.
        english = by_variable(table, normalized(table, read("en", table), forms["en"]))
        new_keys[table] = set(english) - set(by_variable(table, lokalise["en", table][1]))
        base = by_variable(table, normalized(table, read("en", table, since), forms["en"])) if since else None
        english_changed[table] = {key for key, value in english.items() if base is not None and base.get(key) != value}
        upload("en", table, (ROOT / RESOURCES / "en.lproj" / table).read_bytes(), replace_modified=True, tag_new_keys=True)
    for language in TRANSLATIONS:
        for table in TABLES:
            repo = read(language, table)
            keys, conflicts = entries_to_upload(
                by_variable(table, normalized(table, read(language, table, since), forms[language])) if since else None,
                by_variable(table, normalized(table, lokalise[language, table][1], forms[language])),
                by_variable(table, normalized(table, repo, forms[language])),
                new_keys=new_keys[table],
                english_changed=english_changed[table],
            )
            for key in sorted(conflicts):
                print(f"::warning::{language}/{table}: kept Lokalise's translation of {key}, changed there and in the repo")
            for key in sorted(key for key, entry in repo.items() if incomplete_plural(entry)):
                print(f'::warning::{language}/{table}: {key} has a plural without "other", which iOS falls back to')
            if keys:
                entries = upload_entries(table, keys, repo, lokalise[language, table][1])
                upload(language, table, serialize(table, entries), replace_modified=True)
    delete_removed_keys(max_deletions)


def delete_removed_keys(max_deletions):
    keys = request("GET", "/keys?filter_platforms=ios&limit=5000")["keys"]
    if len(keys) >= 5000:
        sys.exit("The project has 5000 keys or more; page through them before deleting any.")
    removed = keys_to_delete(keys, {table: lokalise_key_names(table, read("en", table)) for table in TABLES})
    if not removed:
        return
    names = ", ".join(sorted(key["key_name"]["ios"] for key in removed))
    if len(removed) > max_deletions:
        sys.exit(f"Refusing to delete {len(removed)} keys (limit {max_deletions}): {names}")
    request("DELETE", "/keys", {"keys": [key["key_id"] for key in removed]})
    print(f"Deleted {len(removed)} keys English no longer has: {names}")


def pull():
    forms_by_language = plural_forms()
    forms = forms_by_language["en"]
    lokalise = download()
    # Lokalise behind the repo would drop the repo's newest strings.
    for table in TABLES:
        differing = differing_keys(normalized(table, read("en", table), forms), normalized(table, lokalise["en", table][1], forms))
        if differing:
            sys.exit(
                f"Lokalise's English {table} differs from the repo's in {', '.join(differing[:10])}. "
                "Run the Lokalise workflow, which pushes main first."
            )
    changed = 0
    for language in TRANSLATIONS:
        for table in TABLES:
            path = ROOT / RESOURCES / f"{language}.lproj" / table
            current = path.read_text(encoding="utf-8")
            text = merged(table, current, lokalise[language, table][1], (ROOT / RESOURCES / "en.lproj" / table).read_text(encoding="utf-8"), forms_by_language[language])
            if text == current:
                continue
            # LocalizationCatalogTests expects each language to have English's keys, except its fallbacks.
            before, after = set(parse(table, current.encode())), set(parse(table, text.encode()))
            for change, keys in (("drops", before - after), ("adds", after - before)):
                if keys:
                    print(f"::warning::{language}/{table}: the pull {change} {', '.join(sorted(keys))}")
            path.write_text(text, encoding="utf-8")
            changed += 1
    print(f"Updated {changed} translation files from Lokalise; English stays the repo's.")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    push_parser = commands.add_parser("push")
    push_parser.add_argument("--since", help="the last revision pushed; translations the repo changed after it merge in")
    push_parser.add_argument("--max-deletions", type=int, default=20)
    push_parser.add_argument("--force", action="store_true", help="push outside the Lokalise workflow")
    commands.add_parser("pull")
    arguments = parser.parse_args()
    if arguments.command == "push":
        push(arguments.since, arguments.max_deletions, arguments.force)
    else:
        pull()


if __name__ == "__main__":
    main()
