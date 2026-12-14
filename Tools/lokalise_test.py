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
        self.assertEqual(
            lokalise.entries_to_upload(base, lokalise_values, repo),
            ({"changed": "B2", "added": "E"}, ["both"]),
        )

    def test_upload_without_base_only_adds_what_lokalise_lacks(self):
        self.assertEqual(
            lokalise.entries_to_upload(None, {"kept": "Lokalise"}, {"kept": "Repo", "added": "New"}),
            ({"added": "New"}, []),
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
