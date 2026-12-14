#!/usr/bin/env python3
"""Syncs Core/Localization's Localizable tables with the Quran iOS project on Lokalise.

    Tools/lokalise.py push [--since REV]  upload English and translation changes, and delete keys English dropped
    Tools/lokalise.py pull                download every supported language into the repo

The repo owns English: a push replaces Lokalise's English. Translations merge per entry: a push
uploads a translation the repo changed since REV only while Lokalise still has REV's value, so a
reviewer's edit on Lokalise wins. Without REV, a push only adds translations Lokalise lacks.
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
    """Lokalise's tables, parsed, by (language, table)."""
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


def entries_to_upload(base, lokalise, repo):
    """The repo's entries Lokalise should take, and the keys both changed since base.

    With no base, only entries Lokalise lacks. With one, entries the repo changed since base while
    Lokalise still has base's value; so a translation a reviewer cleared stays cleared.
    """
    if base is None:
        return {key: value for key, value in repo.items() if key not in lokalise}, []
    upload, conflicts = {}, []
    for key, value in repo.items():
        if value == base.get(key) or value == lokalise.get(key):
            continue
        if lokalise.get(key) == base.get(key):
            upload[key] = value
        else:
            conflicts.append(key)
    return upload, conflicts


def lokalise_key_names(table, entries):
    if table.endswith(".strings"):
        return set(entries)
    # Lokalise splits each stringsdict entry into its format key and a "key::variable" key per plural.
    return set(entries) | {
        f"{key}::{variable}" for key, entry in entries.items() for variable, rule in entry.items() if isinstance(rule, dict)
    }


# MARK: - Commands


def push(since, max_deletions):
    if since and subprocess.run(["git", "cat-file", "-e", f"{since}^{{commit}}"], cwd=ROOT).returncode != 0:
        sys.exit(f"Unknown revision {since}.")
    lokalise = download()
    for table in TABLES:
        upload("en", table, (ROOT / RESOURCES / "en.lproj" / table).read_bytes(), replace_modified=True, tag_new_keys=True)
    for language in TRANSLATIONS:
        for table in TABLES:
            base = read(language, table, since) if since else None
            entries, conflicts = entries_to_upload(base, lokalise[language, table][1], read(language, table))
            if conflicts:
                print(f"{language}/{table}: kept Lokalise's translation, also changed there, of {', '.join(sorted(conflicts))}")
            if entries:
                upload(language, table, serialize(table, entries), replace_modified=True)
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
    lokalise = download()
    # Lokalise behind the repo would drop the repo's newest strings.
    for table in TABLES:
        if lokalise["en", table][1] != read("en", table):
            sys.exit(f"Lokalise's English {table} differs from the repo's; run `make lokalise-push` first.")
    for (language, table), (data, _) in lokalise.items():
        (ROOT / RESOURCES / f"{language}.lproj" / table).write_bytes(data)
    print(f"Pulled {len(TABLES)} tables for {len(LANGUAGES)} languages into {RESOURCES}.")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    push_parser = commands.add_parser("push")
    push_parser.add_argument("--since", help="the last revision pushed; translations the repo changed after it merge in")
    push_parser.add_argument("--max-deletions", type=int, default=20)
    commands.add_parser("pull")
    arguments = parser.parse_args()
    if arguments.command == "push":
        push(arguments.since, arguments.max_deletions)
    else:
        pull()


if __name__ == "__main__":
    main()
