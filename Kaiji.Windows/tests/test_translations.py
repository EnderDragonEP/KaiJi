"""Every text is translated, and the phone has the same translations: python -m unittest discover
tests. What fails here is told in full by tools/translations.py."""
import os
import sys
import unittest

WINDOWS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [WINDOWS, os.path.join(WINDOWS, "tools")]

import translations  # noqa: E402
from kaiji_app import fluent, lang  # noqa: E402


class TranslationTests(unittest.TestCase):
    def test_nothing_is_missing_or_does_not_fit(self):
        problems = translations.check()
        self.assertEqual(problems[:20], [], f"{len(problems)} in all")

    def test_the_tool_knows_the_apps_languages(self):
        self.assertEqual({"en", *translations.LANGUAGES}, set(lang.LANGUAGES))
        self.assertEqual(set(lang.NUMBERS), set(lang.LANGUAGES))

    def test_the_library_says_what_we_have_a_text_for(self):
        found, _ = translations.texts()
        for ours in fluent.LIBRARY_TEXTS.values():
            self.assertIn(ours, found)

    def test_what_does_not_fit_is_found(self):
        found = {"{n} days": translations.Text("{n} day"), "To {a}": translations.Text()}
        fits = {"{n} days": {"one": "ein Tag", "other": "{n} Tage"}, "To {a}": "Bis {a}"}
        self.assertEqual(translations.problems_of("de", found, fits), [])
        self.assertEqual(translations.problems_of("ja", found, {"{n} days": "{n}日", "To {a}": "{a}まで"}), [])
        self.assertEqual(translations.problems_of("ja", found, {**fits, "To {a}": "{a}まで"}), [])
        for language, wrong in [("de", {**fits, "To {a}": "Bis"}), ("de", {**fits, "To {a}": "Bis {b}"}),
                                ("de", {**fits, "To {a}": " Bis {a}"}), ("de", {**fits, "To {a}": ""}),
                                ("de", {**fits, "Old": "Alt"}), ("de", {"To {a}": "Bis {a}"}),
                                ("de", {**fits, "{n} days": "{n} Tage"}), ("ja", {**fits, "To {a}": {"one": "{a}", "other": "{a}"}}),
                                ("de", {**fits, "{n} days": {"one": "{n} Tag", "other": "Tage"}})]:
            self.assertEqual(len(translations.problems_of(language, found, wrong)), 1, wrong)


if __name__ == "__main__":
    unittest.main()
