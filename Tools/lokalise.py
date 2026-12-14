#!/usr/bin/env python3
"""Syncs Core/Localization's Localizable tables with the Quran iOS project on Lokalise.

    Tools/lokalise.py push [--since REV]  upload English and new translations, and delete keys English dropped
    Tools/lokalise.py pull                download every supported language into the repo

The repo owns English: a push replaces Lokalise's English. Lokalise owns a translation once it has
one: a push only fills empty translations, unless the translation changed in the repo since REV.
Reads the API token from LOKALISE_API_TOKEN. Needs macOS for plutil.
"""

import argparse
import base64
import io
import json
import os
import plistlib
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
            if error.code == 429 and attempt < 5:
                time.sleep(2**attempt)
                continue
            sys.exit(f"{method} {path.split('?')[0]}: HTTP {error.code}: {error.read().decode(errors='replace')}")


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
    path = RESOURCES / f"{language}.lproj" / table
    if revision is None:
        return parse(table, (ROOT / path).read_bytes())
    shown = subprocess.run(["git", "show", f"{revision}:{path}"], cwd=ROOT, capture_output=True)
    return parse(table, shown.stdout if shown.returncode == 0 else b"")


def serialize(table, entries):
    if table.endswith(".stringsdict"):
        return plistlib.dumps(entries)

    def quoted(text):
        escaped = text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t")
        return f'"{escaped}"'

    return "".join(f"{quoted(key)} = {quoted(value)};\n" for key, value in entries.items()).encode()


def changed_entries(old, new):
    return {key: value for key, value in new.items() if old.get(key) != value}


def lokalise_key_names(table, entries):
    if table.endswith(".strings"):
        return set(entries)
    # Lokalise splits each stringsdict entry into its format key and a "key::variable" key per plural.
    return set(entries) | {
        f"{key}::{variable}" for key, entry in entries.items() for variable, rule in entry.items() if isinstance(rule, dict)
    }


# MARK: - Commands


def push(since, max_deletions):
    # An unknown revision would make every translation look changed and overwrite Lokalise's.
    if since and subprocess.run(["git", "cat-file", "-e", f"{since}^{{commit}}"], cwd=ROOT).returncode != 0:
        sys.exit(f"Unknown revision {since}.")
    for table in TABLES:
        upload("en", table, (ROOT / RESOURCES / "en.lproj" / table).read_bytes(), replace_modified=True, tag_new_keys=True)
    for language in LANGUAGES:
        if language == "en":
            continue
        for table in TABLES:
            current = read(language, table)
            upload(language, table, serialize(table, current), replace_modified=False)
            if since:
                changed = changed_entries(read(language, table, since), current)
                if changed:
                    upload(language, table, serialize(table, changed), replace_modified=True)
    delete_removed_keys(max_deletions)


def delete_removed_keys(max_deletions):
    expected = {table: lokalise_key_names(table, read("en", table)) for table in TABLES}
    keys = request("GET", "/keys?filter_platforms=ios&limit=5000")["keys"]
    if len(keys) >= 5000:
        sys.exit("The project has 5000 keys or more; page through them before deleting any.")
    removed = []
    for key in keys:
        table = next((t for t in TABLES if key["filenames"].get("ios") == lokalise_filename(t)), None)
        if table and key["key_name"]["ios"] not in expected[table]:
            removed.append(key)
    if not removed:
        return
    names = ", ".join(sorted(key["key_name"]["ios"] for key in removed))
    if len(removed) > max_deletions:
        sys.exit(f"Refusing to delete {len(removed)} keys (limit {max_deletions}): {names}")
    request("DELETE", "/keys", {"keys": [key["key_id"] for key in removed]})
    print(f"Deleted {len(removed)} keys English no longer has: {names}")


def pull():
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
    for language in LANGUAGES:
        for table in TABLES:
            data = bundle.read(f"{language}.lproj/{table}")
            parse(table, data)  # Fails on a file Lokalise exported broken, before anything is written.
            (ROOT / RESOURCES / f"{language}.lproj" / table).write_bytes(data)
    print(f"Pulled {len(TABLES)} tables for {len(LANGUAGES)} languages into {RESOURCES}.")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    push_parser = commands.add_parser("push")
    push_parser.add_argument("--since", help="also replace translations that changed in the repo since this revision")
    push_parser.add_argument("--max-deletions", type=int, default=20)
    commands.add_parser("pull")
    arguments = parser.parse_args()
    if arguments.command == "push":
        push(arguments.since, arguments.max_deletions)
    else:
        pull()


if __name__ == "__main__":
    main()
