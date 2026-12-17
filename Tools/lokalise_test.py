#!/usr/bin/env python3
import contextlib
import io
import os
import tempfile
import unittest

import lokalise
import lokalise_files


class LokaliseTests(unittest.TestCase):
    def test_strings_round_trip_through_plutil(self):
        entries = {
            "quote": 'Say "hi"',
            "backslash": r"C:\path",
            "lines": "One\nTwo\tTab",
            "placeholders": "[%d] %1$@ 100%%",
            "unicode": "القرآن 第%1$d节",
        }
        self.assertEqual(lokalise_files.parse("Localizable.strings", lokalise_files.serialize("Localizable.strings", entries)), entries)

    def test_upload_takes_repo_changes_lokalise_did_not_make(self):
        base = {"same": "A", "changed": "B", "cleared": "C", "both": "D"}
        lokalise_values = {"same": "A", "changed": "B", "both": "D-reviewed"}
        repo = {"same": "A", "changed": "B2", "cleared": "C", "both": "D2", "added": "E"}
        self.assertEqual(lokalise.entries_to_upload(base, lokalise_values, repo), (["changed", "added"], ["both"]))

    def test_upload_takes_repo_translation_when_english_changed(self):
        uploads = lokalise.entries_to_upload({"key": "Old"}, {"key": "Reviewed"}, {"key": "New"}, english_changed={"key"})
        self.assertEqual(uploads, (["key"], []))

    def test_upload_takes_keys_new_to_lokalise_even_if_unchanged_since_base(self):
        uploads = lokalise.entries_to_upload({"readded": "A"}, {}, {"readded": "A"}, new_keys={"readded"})
        self.assertEqual(uploads, (["readded"], []))

    def test_upload_without_base_only_adds_what_lokalise_lacks(self):
        uploads = lokalise.entries_to_upload(None, {"kept": "Lokalise"}, {"kept": "Repo", "added": "New"})
        self.assertEqual(uploads, (["added"], ["kept"]))

    def test_normalized_stringsdict_matches_lokalise_export(self):
        repo = {
            "count": {
                "NSStringLocalizedFormatKey": "%#@n@",
                "n": {"NSStringFormatValueTypeKey": "d", "one": "%1$d ayah", "many": "%d Ayāt", "other": "%d ayat"},
            }
        }
        exported = {
            "count": {
                "NSStringLocalizedFormatKey": "%#@n@",
                "n": {"NSStringFormatValueTypeKey": "li", "one": "%1$d ayah", "other": "%li ayat"},
            }
        }
        forms = {"one", "other"}
        self.assertEqual(
            lokalise_files.normalized("Localizable.stringsdict", repo, forms),
            lokalise_files.normalized("Localizable.stringsdict", exported, forms),
        )

    def test_conflicts_stay_until_the_repo_and_lokalise_agree(self):
        repo = {"kept": "R", "agreed": "A", "uploaded": "U2", "old": "O"}
        lokalise_values = {"kept": "L", "agreed": "A", "uploaded": "U"}
        conflicts = {"kept", "agreed", "uploaded", "old", "deleted"}
        self.assertEqual(lokalise.unresolved(conflicts, ["uploaded"], repo, lokalise_values), ["kept", "old"])

        with tempfile.TemporaryDirectory() as directory:
            path = os.path.join(directory, "conflicts.tsv")
            self.assertEqual(lokalise.read_conflicts(path), {})
            lokalise.write_conflicts(path, [("fr/Localizable.strings", "close"), ("fr/Localizable.stringsdict", "count::ayahs")])
            self.assertEqual(
                lokalise.read_conflicts(path), {"fr/Localizable.strings": {"close"}, "fr/Localizable.stringsdict": {"count::ayahs"}}
            )

    def test_pull_names_the_conflicts_it_replaces(self):
        current = '"close" = "Fermer";\n"intro" = "Intro";\n'
        text = '"close" = "Fermer";\n"intro" = "Intro revue";\n'
        self.assertEqual(lokalise.replaced({"close", "intro", "gone"}, "Localizable.strings", current, text, set()), ["intro"])

    def test_merged_edits_strings_in_place(self):
        english = '/* Closes a sheet. */\n"close" = "Close";\n"gone" = "Gone";\n/* Shown once. */\n"intro" = "Intro";\n"new" = "New";\n"tail" = "Tail";\n'
        current = '"close" = "Fermer";\n// Removed with its string.\n"gone" = "Parti";\n"intro" = "Intro FR";\n"tail" = "Fin";\n"orphan" = "Kept";\n'
        lokalise_values = {"close": "Fermer", "intro": "Intro \"revue\"", "new": "Nouveau", "tail": "Fin", "orphan": "Ignored"}
        self.assertEqual(
            lokalise_files.merged("Localizable.strings", current, lokalise_values, english, set()),
            '"close" = "Fermer";\n"intro" = "Intro \\"revue\\"";\n"new" = "Nouveau";\n"tail" = "Fin";\n"orphan" = "Kept";\n',
        )

    def test_merged_adds_with_englishs_comment_in_englishs_place(self):
        english = '"a" = "A";\n/* Explains b. */\n"b" = "B";\n"c" = "C";\n'
        result = lokalise_files.merged("Localizable.strings", '"a" = "a";\n"c" = "c";\n', {"a": "a", "b": "b", "c": "c"}, english, set())
        self.assertEqual(result, '"a" = "a";\n/* Explains b. */\n"b" = "b";\n"c" = "c";\n')

    def test_merged_edits_stringsdict_entries_and_leaves_plurals_without_other(self):
        def plist(entries):
            body = "".join(lokalise_files.entry_text("Localizable.stringsdict", key, entry) for key, entry in entries.items())
            return '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0">\n  <dict>\n' + body + "  </dict>\n</plist>\n"

        def entry(other, one="%li a"):
            rule = {"NSStringFormatSpecTypeKey": "NSStringPluralRuleType", "NSStringFormatValueTypeKey": "li", "one": one}
            return {"NSStringLocalizedFormatKey": "%#@n@", "n": rule | ({"other": other} if other else {})}

        english = plist({"x": entry("%li xs"), "y": entry("%li ys")})
        current = plist({"x": entry("%li x-fr"), "y": entry("%li y-fr")})
        result = lokalise_files.merged("Localizable.stringsdict", current, {"x": entry("%li x-new"), "y": entry(None, "%li y-new")}, english, {"one", "other"})
        self.assertEqual(lokalise_files.parse("Localizable.stringsdict", result.encode()), {"x": entry("%li x-new"), "y": entry("%li y-fr")})

    def test_merged_puts_a_new_first_key_first(self):
        english = '"a" = "A";\n"b" = "B";\n'
        result = lokalise_files.merged("Localizable.strings", '/* Header */\n\n"b" = "b";\n', {"a": "a", "b": "b"}, english, set())
        self.assertEqual(result, '/* Header */\n\n"a" = "a";\n"b" = "b";\n')

    def test_merged_fills_an_empty_stringsdict(self):
        entry = {"NSStringLocalizedFormatKey": "%#@n@", "n": {"NSStringFormatSpecTypeKey": "NSStringPluralRuleType", "other": "%li x"}}
        english = lokalise_files.PLIST_HEADER + "  <dict>\n" + lokalise_files.entry_text("Localizable.stringsdict", "k", entry) + "  </dict>\n</plist>\n"
        result = lokalise_files.merged("Localizable.stringsdict", "", {"k": entry}, english, {"other"})
        self.assertEqual(lokalise_files.parse("Localizable.stringsdict", result.encode()), {"k": entry})

    def test_merged_stops_rather_than_lose_an_entry(self):
        with self.assertRaises(SystemExit):
            lokalise_files.merged("Localizable.strings", '"a" = "a"; "b" = "b";\n', {"a": "a2", "b": "b"}, '"a" = "A";\n"b" = "B";\n', set())

    def test_plural_missing_a_named_variable_is_incomplete(self):
        self.assertTrue(lokalise_files.incomplete_plural({"NSStringLocalizedFormatKey": "%#@n@"}))

    def test_push_leaves_out_variables_lokalise_lacks(self):
        entry = {"NSStringLocalizedFormatKey": "%1$#@a@ %2$#@b@", "a": {"other": "A"}, "b": {"other": "B"}}
        uploads = lokalise.upload_entries("Localizable.stringsdict", ["k::a"], {"k": entry}, {})
        self.assertEqual(uploads, {"k": {"NSStringLocalizedFormatKey": "%1$#@a@ %2$#@b@", "a": {"other": "A"}}})

    def test_push_uploads_one_plural_variable_with_lokalises_others(self):
        def entry(held, waiting):
            return {"NSStringLocalizedFormatKey": "%1$#@held@ %2$#@waiting@", "held": {"other": held}, "waiting": {"other": waiting}}

        table = "Localizable.stringsdict"
        base, lokalise_values, repo = {"k": entry("H", "W")}, {"k": entry("H", "W-reviewed")}, {"k": entry("H2", "W")}
        keys, conflicts = lokalise.entries_to_upload(
            lokalise.by_variable(table, base),
            lokalise.by_variable(table, lokalise_values),
            lokalise.by_variable(table, repo),
            english_changed={"k::held"},
        )
        self.assertEqual((keys, conflicts), (["k::held"], []))
        self.assertEqual(lokalise.upload_entries(table, keys, repo, lokalise_values), {"k": entry("H2", "W-reviewed")})

    def test_warn_keeps_warnings_for_the_workflow(self):
        with tempfile.TemporaryDirectory() as directory:
            path = os.path.join(directory, "warnings.txt")
            with mock_environment(LOKALISE_WARNINGS=path), contextlib.redirect_stdout(io.StringIO()) as output:
                lokalise.warn("fa: held")
                lokalise.warn("ku: title")
            self.assertEqual(output.getvalue(), "::warning::fa: held\n::warning::ku: title\n")
            with open(path, encoding="utf-8") as file:
                self.assertEqual(file.read(), "fa: held\nku: title\n")

    def test_push_without_a_base_stops_when_translations_differ(self):
        with self.assertRaises(SystemExit):
            lokalise.require_base(None, ["fa/Localizable.strings: held"])
        lokalise.require_base(None, [])
        lokalise.require_base("abc123", ["fa/Localizable.strings: held"])

    def test_keys_to_delete_spares_other_files_and_kept_plural_variables(self):
        def key(name, filename):
            return {"key_name": {"ios": name}, "filenames": {"ios": filename}}

        keys = [
            key("kept", "%LANG_ISO%.lproj/Localizable.strings"),
            key("dropped", "%LANG_ISO%.lproj/Localizable.strings"),
            key("count", "%LANG_ISO%.lproj/Localizable.stringsdict"),
            key("count::n", "%LANG_ISO%.lproj/Localizable.stringsdict"),
            key("count::gone", "%LANG_ISO%.lproj/Localizable.stringsdict"),
            key("CFBundleDisplayName", "%LANG_ISO%.lproj/InfoPlist.strings"),
        ]
        stringsdict = {"count": {"NSStringLocalizedFormatKey": "%#@n@", "n": {"other": "%li ayat"}}}
        expected = {
            "Localizable.strings": {"kept"},
            "Localizable.stringsdict": lokalise.lokalise_key_names("Localizable.stringsdict", stringsdict),
        }
        self.assertEqual(
            [k["key_name"]["ios"] for k in lokalise.keys_to_delete(keys, expected)],
            ["dropped", "count::gone"],
        )


@contextlib.contextmanager
def mock_environment(**values):
    saved = {key: os.environ.get(key) for key in values}
    os.environ.update(values)
    try:
        yield
    finally:
        for key, value in saved.items():
            if value is None:
                os.environ.pop(key, None)
            else:
                os.environ[key] = value


if __name__ == "__main__":
    unittest.main()
