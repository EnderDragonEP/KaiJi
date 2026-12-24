"""Tests for the app's name: python -m unittest discover tests"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from kaiji_app import lang, name  # noqa: E402


class NameTests(unittest.TestCase):
    def test_english_alone_where_chinese_is_not_read(self):
        for languages, region in [((), ""), (["en-US"], "US"), (["fr-FR", "es-419", "pt_BR"], "FR"),
                                  (["ja-JP"], "JP"), (["ko-KR"], ""), (["en-GB"], "001"),
                                  (["de-DE_phoneb"], "DE"), ([None, ""], None)]:
            self.assertEqual(name.title(languages, region), "KaiJi", (languages, region))

    def test_chinese_too_for_a_chinese_language(self):
        for tag in ["zh", "zh-TW", "zh_CN", "zh-Hant-TW", "zh-Hans", "ZH-hk", "zh-TW_pronun", "zh-Hant-US",
                    "yue-Hant-HK", "yue", "nan-TW"]:
            self.assertEqual(name.title([tag]), "KaiJi 開吉", tag)

    def test_any_of_the_languages_is_enough(self):
        # English on the screen, Chinese added for its keyboard
        self.assertEqual(name.title(["en-US", "en", "zh-Hant-TW"], "US"), "KaiJi 開吉")

    def test_chinese_too_in_a_chinese_speaking_region(self):
        for tag in ["en-HK", "en_SG", "en-Latn-TW", "pt-MO", "en-CN"]:
            self.assertEqual(name.title([tag]), "KaiJi 開吉", tag)
        for region in ["TW", "tw", "CN", "HK", "MO", "SG"]:
            self.assertEqual(name.title(["en-US"], region), "KaiJi 開吉", region)

    def test_a_language_is_not_taken_for_a_region(self):
        # Twi, Sango and Moldavian are written tw, sg and mo
        for tag in ["tw-GH", "sg-CF", "mo-MD", "za", "hsb-DE"]:
            self.assertEqual(name.title([tag]), "KaiJi", tag)

    def test_this_pc_can_be_asked(self):
        languages, region = name.device()
        self.assertTrue(all(isinstance(tag, str) for tag in languages))
        self.assertIsInstance(region, str)
        lang.use("en")
        self.assertEqual(lang.app_title(), name.title(languages, region))
        lang.use("zh-TW")                             # asked for in Settings, on any PC
        self.addCleanup(lang.use, "en")
        self.assertEqual(lang.app_title(), "KaiJi 開吉")
        if sys.platform == "win32":
            self.assertTrue(languages)                # Windows always has a regional format


if __name__ == "__main__":
    unittest.main()
