#!/usr/bin/env python3
"""Syncs Core/Localization's Localizable tables with the Quran iOS project on Lokalise.

    Tools/lokalise.py push [--since REV] [--conflicts FILE]  upload English and translation changes, and delete keys English dropped
    Tools/lokalise.py pull [--conflicts FILE]                write Lokalise's translations into the translation files

The repo owns English: a push replaces Lokalise's English, and a pull never writes it. Translations
merge per string and per plural variable: a push uploads a translation the repo changed since REV
while Lokalise still has REV's value, or whose English changed too; otherwise a reviewer's edit on
Lokalise wins. Without REV, a push only adds translations Lokalise lacks. A pull edits translation
files entry by entry, keeping their order and comments. FILE keeps the conflicts a push kept
Lokalise's side of until a pull applies them, so the pull can warn that it replaces the repo's
translation. The Lokalise workflow pushes from main;
pushing a local checkout needs --force. Reads the API token from LOKALISE_API_TOKEN. Needs macOS for plutil.
"""

import argparse
import base64
import io
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request
import zipfile
from pathlib import Path

from lokalise_files import incomplete_plural, merged, normalized, parse, serialize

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


def unresolved(conflicts, uploaded, repo, lokalise):
    """The conflicted keys a pull would still change: in the repo, not uploaded, and unlike Lokalise's."""
    return sorted(key for key in conflicts if key in repo and key not in uploaded and repo[key] != lokalise.get(key))


def replaced(keys, table, current, text, forms):
    """The keys whose translation differs between the table texts current and text."""
    before, after = (by_variable(table, normalized(table, parse(table, file.encode()), forms)) for file in (current, text))
    return sorted(key for key in keys if before.get(key) != after.get(key))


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
    entries = {}
    for entry, parts in chosen.items():
        entries[entry] = {}
        for name, value in repo[entry].items():
            part = f"{entry}::{name}" if isinstance(value, dict) else entry
            if part in parts:
                entries[entry][name] = value
            elif name in lokalise.get(entry, {}):
                entries[entry][name] = lokalise[entry][name]
            elif not isinstance(value, dict):
                # The format string, which a variable can't upload without; a variable Lokalise lacks stays empty.
                entries[entry][name] = value
    return entries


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


def warn(message):
    """A GitHub Actions warning, also kept in the LOKALISE_WARNINGS file so the workflow can fail on it."""
    print(f"::warning::{message}")
    if os.environ.get("LOKALISE_WARNINGS"):
        with open(os.environ["LOKALISE_WARNINGS"], "a", encoding="utf-8") as file:
            file.write(message + "\n")


def read_conflicts(path):
    """The keys of each table a push kept Lokalise's translation of, from path's "language/table<TAB>key" lines."""
    conflicts = {}
    if path and os.path.exists(path):
        with open(path, encoding="utf-8") as file:
            for line in file.read().splitlines():
                if "\t" in line:
                    name, key = line.split("\t", 1)
                    conflicts.setdefault(name, set()).add(key)
    return conflicts


def write_conflicts(path, conflicts):
    with open(path, "w", encoding="utf-8") as file:
        file.writelines(f"{name}\t{key}\n" for name, key in conflicts)


def git(*arguments):
    return subprocess.run(["git", *arguments], cwd=ROOT, capture_output=True).returncode == 0


def push(since, max_deletions, force, conflicts_path=None):
    if os.environ.get("GITHUB_ACTIONS") != "true" and not force:
        sys.exit("The Lokalise workflow pushes main. Pass --force to push this checkout's files.")
    if since and not git("merge-base", "--is-ancestor", since, "HEAD"):
        print(f"{since} isn't in this branch's history; pushing without a base.")
        since = None
    forms = plural_forms()
    lokalise = download()
    carried = read_conflicts(conflicts_path)
    pending = []
    new_keys, english_changed = {}, {}
    for table in TABLES:
        # Plurals merge variable by variable, as Lokalise keys them, so an edit to one leaves the others.
        english = by_variable(table, normalized(table, read("en", table), forms["en"]))
        new_keys[table] = set(english) - set(by_variable(table, lokalise["en", table][1]))
        base = by_variable(table, normalized(table, read("en", table, since), forms["en"])) if since else None
        english_changed[table] = {key for key, value in english.items() if base is not None and base.get(key) != value}
    # Plan every upload before making any, so a push without a base can stop before it changes anything.
    plans = []
    for language in TRANSLATIONS:
        for table in TABLES:
            repo = read(language, table)
            repo_values = by_variable(table, normalized(table, repo, forms[language]))
            lokalise_values = by_variable(table, normalized(table, lokalise[language, table][1], forms[language]))
            keys, conflicts = entries_to_upload(
                by_variable(table, normalized(table, read(language, table, since), forms[language])) if since else None,
                lokalise_values,
                repo_values,
                new_keys=new_keys[table],
                english_changed=english_changed[table],
            )
            # A conflict stays until the repo and Lokalise agree, so every pull that applies it says so.
            name = f"{language}/{table}"
            pending += [(name, key) for key in unresolved(carried.get(name, set()) | set(conflicts), keys, repo_values, lokalise_values)]
            plans.append((language, table, repo, keys, conflicts))
    require_base(since, [f"{language}/{table}: {key}" for language, table, _, _, conflicts in plans for key in conflicts])
    for table in TABLES:
        upload("en", table, (ROOT / RESOURCES / "en.lproj" / table).read_bytes(), replace_modified=True, tag_new_keys=True)
    for language, table, repo, keys, conflicts in plans:
        for key in sorted(conflicts):
            warn(f"{language}/{table}: kept Lokalise's translation of `{key}`, changed there and in the repo")
        for key in sorted(key for key, entry in repo.items() if incomplete_plural(entry)):
            warn(f'{language}/{table}: `{key}` has a plural without "other", which iOS falls back to')
        if keys:
            entries = upload_entries(table, keys, repo, lokalise[language, table][1])
            upload(language, table, serialize(table, entries), replace_modified=True)
    delete_removed_keys(max_deletions)
    if conflicts_path:
        write_conflicts(conflicts_path, pending)


def require_base(since, differences):
    """Stop a push without a base when translations differ: it can't tell whose edit is newer."""
    if since is None and differences:
        sys.exit(
            f"No base to merge from, and {len(differences)} translations differ between the repo and Lokalise, "
            f"such as {', '.join(differences[:5])}. Run the Lokalise workflow by hand with since set to the "
            "commit Lokalise was last synced with, or push with --since, so the newer edit wins."
        )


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


def pull(conflicts_path=None):
    forms_by_language = plural_forms()
    conflicts = read_conflicts(conflicts_path)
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
            for key in replaced(conflicts.get(f"{language}/{table}", ()), table, current, text, forms_by_language[language]):
                warn(f"{language}/{table}: the pull replaces the repo's `{key}` with Lokalise's, which a push kept when both had changed")
            # LocalizationCatalogTests expects each language to have English's keys, except its fallbacks.
            before, after = set(parse(table, current.encode())), set(parse(table, text.encode()))
            for change, keys in (("drops", before - after), ("adds", after - before)):
                if keys:
                    warn(f"{language}/{table}: the pull {change} {', '.join(f'`{key}`' for key in sorted(keys))}")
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
    pull_parser = commands.add_parser("pull")
    for command in (push_parser, pull_parser):
        command.add_argument("--conflicts", help="conflicts kept for the pull to report; a push updates the file")
    arguments = parser.parse_args()
    if arguments.command == "push":
        push(arguments.since, arguments.max_deletions, arguments.force, arguments.conflicts)
    else:
        pull(arguments.conflicts)


if __name__ == "__main__":
    main()
