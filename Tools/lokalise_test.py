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

    def test_changed_entries_keeps_added_and_changed_keys(self):
        old = {"same": "A", "changed": "B", "removed": "C"}
        new = {"same": "A", "changed": "B2", "added": "D"}
        self.assertEqual(lokalise.changed_entries(old, new), {"changed": "B2", "added": "D"})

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
