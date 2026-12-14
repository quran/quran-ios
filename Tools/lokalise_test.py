#!/usr/bin/env python3
import unittest

import lokalise


class LokaliseTests(unittest.TestCase):
    def test_strings_round_trip_through_plutil(self):
        entries = {
            "plain": "Close",
            "quote": 'Say "hi"',
            "backslash": r"C:\path",
            "lines": "One\nTwo\tTab",
            "placeholders": "[%d] %1$@ 100%%",
            "unicode": "القرآن 第%1$d节",
        }
        self.assertEqual(lokalise.parse("Localizable.strings", lokalise.serialize("Localizable.strings", entries)), entries)

    def test_stringsdict_round_trip(self):
        entries = {"count": {"NSStringLocalizedFormatKey": "%#@n@", "n": {"one": "%li ayah", "other": "%li ayat"}}}
        self.assertEqual(lokalise.parse("Localizable.stringsdict", lokalise.serialize("Localizable.stringsdict", entries)), entries)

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
            lokalise.normalized("Localizable.stringsdict", repo, forms),
            lokalise.normalized("Localizable.stringsdict", exported, forms),
        )

    def test_differing_keys_lists_added_removed_and_changed(self):
        self.assertEqual(lokalise.differing_keys({"a": "1", "b": "2", "c": "3"}, {"a": "1", "b": "2!", "d": "4"}), ["b", "c", "d"])

    def test_keys_to_delete_spares_other_files(self):
        def key(name, filename):
            return {"key_name": {"ios": name}, "filenames": {"ios": filename}}

        keys = [
            key("kept", "%LANG_ISO%.lproj/Localizable.strings"),
            key("dropped", "%LANG_ISO%.lproj/Localizable.strings"),
            key("count::n", "%LANG_ISO%.lproj/Localizable.stringsdict"),
            key("CFBundleDisplayName", "%LANG_ISO%.lproj/InfoPlist.strings"),
        ]
        expected = {"Localizable.strings": {"kept"}, "Localizable.stringsdict": set()}
        self.assertEqual(
            [k["key_name"]["ios"] for k in lokalise.keys_to_delete(keys, expected)],
            ["dropped", "count::n"],
        )

    def test_stringsdict_key_names_include_each_plural_variable(self):
        entries = {
            "sync.held": {
                "NSStringLocalizedFormatKey": "%1$#@held@, and %2$#@waiting@",
                "held": {"other": "%li held"},
                "waiting": {"other": "%li waiting"},
            }
        }
        self.assertEqual(
            lokalise.lokalise_key_names("Localizable.stringsdict", entries),
            {"sync.held", "sync.held::held", "sync.held::waiting"},
        )


if __name__ == "__main__":
    unittest.main()
