"""Tests for the app's language: python -m unittest discover tests"""
import datetime as dt
import os
import sys
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from kaiji_app import lang, ledger, money, store  # noqa: E402
from kaiji_app.estimate import span_text  # noqa: E402
from kaiji_app.store import Rule  # noqa: E402

D = dt.date
# a language and the region its numbers are written in
EVERY = [("en", "US"), ("de", "DE"), ("de", "CH"), ("de", "AT"), ("es", "ES"), ("es", "MX"),
         ("es", "AR"), ("fr", "FR"), ("zh-TW", "TW"), ("zh-CN", "CN"), ("ja", "JP"), ("ko", "KR")]
SPACES = str.maketrans("\u00a0\u202f", "  ")


class LanguageTests(unittest.TestCase):
    def setUp(self):
        self.addCleanup(money.configure, "$", 2)
        self.addCleanup(lang.use, "en", "US")

    def test_the_first_language_there_is(self):
        for tags, code in [(["de-AT"], "de"), (["pt-BR", "es_419"], "es"), (["it-IT", "nl"], "en"),
                           ([], "en"), ([None, "FR"], "fr"), (["ja"], "ja"), (["ko-KR"], "ko"),
                           (["en-US", "zh-Hant-TW"], "en"), (["zh-Hant-TW", "en-US"], "zh-TW")]:
            self.assertEqual(lang.match(tags), code, tags)

    def test_traditional_or_simplified(self):
        for tag in ["zh-TW", "zh-HK", "zh_MO", "zh-Hant", "zh-Hant-CN", "yue", "yue-HK", "nan-TW"]:
            self.assertEqual(lang.match([tag]), "zh-TW", tag)
        for tag in ["zh", "zh-CN", "zh_SG", "zh-Hans", "zh-Hans-HK", "yue-Hans-CN", "yue-CN", "cmn"]:
            self.assertEqual(lang.match([tag]), "zh-CN", tag)

    def test_a_language_that_is_asked_for_or_windows_own(self):
        with mock.patch.object(lang.name, "device", lambda: (["fr-CA"], "CA")):
            lang.use("")
            self.assertEqual(lang.code(), "fr")
            lang.use("ko")
            self.assertEqual(lang.code(), "ko")
            lang.use("xx")                        # a setting from another version
            self.assertEqual(lang.code(), "fr")

    def test_values_go_where_the_translation_wants_them(self):
        with mock.patch.object(lang, "_texts", {"{a} of {b}##which": "{b}/{a}", "{n} days": {
                "one": "ein Tag", "other": "{n} Tage"}, "{n} weeks": "{n}週"}):
            self.assertEqual(lang.tr("{a} of {b}##which", a=1, b=2), "2/1")
            self.assertEqual(lang.tr("Not there {a}##a note", a="{b}"), "Not there {b}")
            self.assertEqual([lang.trn(n, "{n} day", "{n} days") for n in (0, 1, 2, 1234)],
                             ["0 Tage", "ein Tag", "2 Tage", "1,234 Tage"])
            self.assertEqual([lang.trn(n, "{n} week", "{n} weeks") for n in (1, 2)], ["1週", "2週"])
        self.assertEqual([lang.trn(n, "One##x", "{n} of them##x") for n in (0, 1, 2)],
                         ["0 of them", "One", "2 of them"])

    def test_french_counts_none_as_one(self):
        lang.use("fr", "FR")
        with mock.patch.object(lang, "_texts", {"{n} days": {"one": "{n} jour", "other": "{n} jours"}}):
            self.assertEqual([lang.trn(n, "{n} day", "{n} days") for n in (0, 1, 2)],
                             ["0 jour", "1 jour", "2 jours"])

    def test_amounts(self):
        said = {}
        for code, region in EVERY:
            lang.use(code, region)
            money.configure("€", 2)
            said[code, region] = [text.translate(SPACES) for text in (
                money.fmt(-123456789), money.edit_text(123450), money.compact(20_000_000),
                money.compact(-1_234_500, symbol=True), money.compact(500_000))]
        self.assertEqual(said["en", "US"], ["−€1,234,567.89", "1,234.50", "200K", "−€12.3K", "5K"])
        self.assertEqual(said["de", "DE"], ["−1.234.567,89 €", "1.234,50", "200 Tsd.", "−12,3 Tsd. €", "5 Tsd."])
        self.assertEqual(said["de", "CH"], ["−€ 1’234’567.89", "1’234.50", "200 Tsd.", "−€ 12.3 Tsd.", "5 Tsd."])
        self.assertEqual(said["de", "AT"], ["−€ 1.234.567,89", "1.234,50", "200 Tsd.", "−€ 12,3 Tsd.", "5 Tsd."])
        self.assertEqual(said["es", "ES"], ["−1.234.567,89 €", "1.234,50", "200 mil", "−12,3 mil €", "5 mil"])
        self.assertEqual(said["es", "MX"], ["−€1,234,567.89", "1,234.50", "200 mil", "−€12.3 mil", "5 mil"])
        self.assertEqual(said["es", "AR"], ["−€ 1.234.567,89", "1.234,50", "200 mil", "−€ 12,3 mil", "5 mil"])
        self.assertEqual(said["fr", "FR"], ["−1 234 567,89 €", "1 234,50", "200 k", "−12,3 k €", "5 k"])
        self.assertEqual(said["zh-TW", "TW"], ["−€1,234,567.89", "1,234.50", "20萬", "−€1.23萬", "5,000"])
        self.assertEqual(said["zh-CN", "CN"], ["−€1,234,567.89", "1,234.50", "20万", "−€1.23万", "5,000"])
        self.assertEqual(said["ja", "JP"], ["−€1,234,567.89", "1,234.50", "20万", "−€1.23万", "5,000"])
        self.assertEqual(said["ko", "KR"], ["−€1,234,567.89", "1,234.50", "20만", "−€1.23만", "5,000"])

    def test_what_a_box_shows_is_read_back_as_the_same_amount(self):
        cents = [1, 5, 10, 99, 100, 1250, 12345, 100000, 123400, 1234567, 99999999, 123456789, 99999999999]
        for code, region in EVERY:
            lang.use(code, region)
            for symbol, decimals in (("NT$", 0), ("€", 2), ("Fr.", 2)):
                money.configure(symbol, decimals)
                for c in cents + [-c for c in cents]:
                    with self.subTest(code=code, region=region, cents=c):
                        self.assertEqual(money.parse(money.edit_text(c), allow_negative=True), c)
                        if decimals:
                            self.assertEqual(money.parse(money.fmt(c), allow_negative=True), c)

    def test_a_decimal_comma(self):
        lang.use("de", "DE")
        money.configure("€", 2)
        for text, cents in [("12,50", 1250), ("12.50", 1250), ("1.234", 123400), ("1.234,5", 123450),
                            ("1234,56", 123456), ("1,234.50", 123450), ("1.234.567", 123456700),
                            ("1,234,567", 123456700), ("0,5", 50), ("0.125", 13), ("1,5k", 150000),
                            ("1.5k", 150000), ("120,50+35", 15550), ("3*1.200", 360000),
                            ("(1.000+2,5)*2", 200500), ("1.234 €", 123400), ("1 234,56", 123456),
                            ("3萬", 3000000), ("−", None), ("1.234.5", None), ("1,2,3", None),
                            ("12,50,", None), (",", None), ("1..2", None)]:
            with self.subTest(text):
                if cents is None:
                    self.assertRaises(ValueError, money.parse, text)
                else:
                    self.assertEqual(money.parse(text), cents)
        lang.use("en", "US")                         # where the comma only separates
        self.assertEqual([money.parse(t) for t in ("1,234.5", "1,00,000", "12,50")], [123450, 10000000, 125000])

    def test_units_of_every_language_can_be_typed(self):
        for text, cents in [("3萬", 3000000), ("3万", 3000000), ("3만", 3000000), ("2천", 200000),
                            ("2千", 200000), ("1.5億", 15000000000), ("0.1억", 1000000000), ("500円", 50000),
                            ("3,000원", 300000)]:
            self.assertEqual(money.parse(text), cents, text)

    def test_english_dates(self):
        day = D(2026, 10, 5)
        self.assertEqual([ledger.fmt_date(day), ledger.fmt_short(day), ledger.fmt_day(day), ledger.fmt_long(day),
                          ledger.fmt_month(2026, 10), ledger.picker_format()],
                         ["2026/10/05", "Oct 5", "Mon, Oct 5", "Monday, 2026/10/05", "October 2026", "yyyy/MM/dd"])
        self.assertEqual([ledger.ordinal(n) for n in (1, 2, 3, 4, 11, 12, 13, 21, 22, 23, 31)],
                         ["1st", "2nd", "3rd", "4th", "11th", "12th", "13th", "21st", "22nd", "23rd", "31st"])

    def test_dates_in_other_languages(self):
        day, said = D(2026, 10, 5), {}
        for code in lang.LANGUAGES:
            lang.use(code, "")
            said[code] = [ledger.fmt_date(day), ledger.fmt_month(2026, 10)]
            with self.subTest(code):                 # what a date picker is told to write is the same
                form = ledger.picker_format().replace("yyyy", "2026").replace("MM", "10").replace("dd", "05")
                self.assertEqual(form, ledger.fmt_date(day))
        self.assertEqual(said["de"], ["05.10.2026", "Oktober 2026"])
        self.assertEqual(said["fr"], ["05/10/2026", "Octobre 2026"])        # a heading: with a capital
        self.assertEqual(said["es"], ["05/10/2026", "Octubre de 2026"])
        self.assertEqual(said["zh-TW"], ["2026/10/05", "2026年10月"])
        self.assertEqual(said["ja"], ["2026/10/05", "2026年10月"])

    def test_a_length_of_time_after_in(self):
        lang.use("de", "DE")
        a, b = D(2026, 10, 30), D(2028, 6, 30)
        self.assertEqual(span_text(a, b), "1 Jahr und 8 Monate")
        self.assertEqual(span_text(a, b, after_in=True), "1 Jahr und 8 Monaten")

    def test_a_repeating_entry_in_every_language(self):
        rule = Rule(1, "expense", 100, None, "", "month", 1, D(2026, 10, 5))
        for code in lang.LANGUAGES:
            lang.use(code, "")
            for freq in ("day", "week", "month", "year"):
                for every in (1, 2):
                    rule.freq, rule.every = freq, every
                    text = ledger.describe_rule(rule)
                    with self.subTest(code=code, text=text):
                        self.assertNotIn("{", text)
                        self.assertEqual("2" in text.replace("2026", ""), every == 2)

    def test_built_in_categories_are_translated_until_they_are_renamed(self):
        lang.use("zh-TW", "TW")
        food = store.category_name("expense", "Food")
        self.assertNotEqual(food, "Food")
        self.assertEqual(store.category_name("expense", "Groceries"), "Groceries")   # the user's own
        self.assertEqual(store.category_name("income", "Food"), "Food")              # not a built-in one
        lang.use("en", "US")
        self.assertEqual(store.category_name("expense", "Food"), "Food")
        self.assertEqual({(k, n) for k, n, _ in store.DEFAULT_CATEGORIES} & {("income", "Salary")},
                         {("income", "Salary")})                                    # as it is saved

    def test_a_text_can_be_known_again_from_any_language(self):
        said = lang.everywhere(store.SALARY)
        self.assertIn("Salary", said)
        for code in lang.LANGUAGES:
            lang.use(code, "")
            self.assertIn(lang.tr(store.SALARY), said)


if __name__ == "__main__":
    unittest.main()
