"""The app's language. Every text a user reads goes through tr(), or trn() when it counts
something, with the English text as its key; translations/<language>.json has it in the others.
How a language writes numbers is here too, and how it writes dates is in ledger.py.
Kaiji.Mobile/lib/src/lang.dart is the same, with the same texts.

    tr("Balance now")
    tr("Your balance is {amount} today.", amount=money.fmt(cents))
    trn(count, "{n} entry", "{n} entries")
    tr("Over##ring")            a text that needs to be told apart, or explained: the part from
                                ## on is for the translator, and isn't shown

Sentences are whole: one put together from pieces can't be put in another language's order.
tools/translations.py checks that no text is missing."""
import dataclasses
import functools
import json
import os
import re

from . import name

FOLDER = os.path.join(os.path.dirname(os.path.abspath(__file__)), "translations")
NBSP, THIN = "\u00a0", "\u202f"          # spaces a line doesn't break at; THIN is narrow
# in the order the settings list them, each by its own name
LANGUAGES = {"en": "English", "de": "Deutsch", "es": "Español", "fr": "Français",
             "zh-TW": "繁體中文", "zh-CN": "简体中文", "ja": "日本語", "ko": "한국어"}
# The kinds of Chinese that are mostly written in traditional characters when nothing says which
_TRADITIONAL = {"yue", "hak", "nan", "lzh"}


@dataclasses.dataclass(frozen=True)
class Numbers:
    """How amounts are written: NT$1,234.56, or 1.234,56 € with a comma, after and a gap."""
    group: str = ","
    point: str = "."
    after: bool = False                  # the currency symbol comes after the amount
    gap: str = ""                        # between the symbol and the amount
    # what large amounts are counted in on a chart's axis: (how many, what it's called)
    units: tuple = ((1e9, "B"), (1e6, "M"), (1e3, "K"))


_GERMAN = ((1e9, NBSP + "Mrd."), (1e6, NBSP + "Mio."), (1e3, NBSP + "Tsd."))
_SPANISH = ((1e6, NBSP + "M"), (1e3, NBSP + "mil"))
NUMBERS = {
    "en": Numbers(),
    "de": Numbers(".", ",", True, NBSP, _GERMAN),
    "es": Numbers(".", ",", True, NBSP, _SPANISH),
    "fr": Numbers(THIN, ",", True, NBSP, ((1e9, NBSP + "Md"), (1e6, NBSP + "M"), (1e3, NBSP + "k"))),
    "zh-TW": Numbers(units=((1e8, "億"), (1e4, "萬"))),
    "zh-CN": Numbers(units=((1e8, "亿"), (1e4, "万"))),
    "ja": Numbers(units=((1e8, "億"), (1e4, "万"))),
    "ko": Numbers(units=((1e8, "억"), (1e4, "만"))),
}
# where a language is written with other numbers than those above
_REGIONS = {
    **{("de", region): Numbers("’", ".", False, NBSP, _GERMAN) for region in ("CH", "LI")},
    ("de", "AT"): Numbers(".", ",", False, NBSP, _GERMAN),
    **{("es", region): Numbers(units=_SPANISH)
       for region in ("419", "DO", "GT", "HN", "MX", "NI", "PA", "PE", "PR", "SV", "US")},
    **{("es", region): Numbers(".", ",", False, NBSP, _SPANISH)
       for region in ("AR", "BO", "CL", "CO", "CR", "EC", "PY", "UY", "VE")},
}

_code, _numbers, _texts = "en", NUMBERS["en"], {}


def match(tags):
    """The first of these languages ("zh-Hant-TW", "de_AT"...) that KaiJi has; "en" if none."""
    for tag in tags:
        language, *rest = str(tag or "").replace("_", "-").split("-")
        language, rest = language.lower(), {part.upper() for part in rest}
        if language in name.LANGUAGES:
            traditional = "HANT" in rest or ("HANS" not in rest and (
                rest & {"TW", "HK", "MO"} or language in _TRADITIONAL and not rest & {"CN", "SG"}))
            return "zh-TW" if traditional else "zh-CN"
        if language in LANGUAGES:
            return language
    return "en"


def use(code="", region=None):
    """Speak this language from now on: one of LANGUAGES, or "" for the one Windows is in. region
    ("MX"): where its numbers are written, Windows' own when it isn't given."""
    global _code, _numbers, _texts
    tags, here = name.device()
    code = code if code in LANGUAGES else match(tags)
    region = here if region is None else region
    _code, _numbers = code, _REGIONS.get((code, str(region or "").upper()), NUMBERS[code])
    _texts = texts(code)


@functools.lru_cache(maxsize=None)
def texts(code):
    """{English text: its translation}: a string, or for a text that counts {"one": ..., "other":
    ...}: always in the languages with a singular, and in the others where one is said in a way
    of its own (每月, not 每 1 個月)."""
    if code == "en":
        return {}
    try:
        with open(os.path.join(FOLDER, f"{code}.json"), encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):            # left out of a build, say: in English, but it starts
        return {}


def code():
    return _code


def numbers():
    return _numbers


def app_title():
    """The app's name for its titles (name.py): KaiJi 開吉 in Chinese, whatever the device says."""
    return name.CHINESE_NAME if _code.startswith("zh") else name.title(*name.device())


def _fill(text, values):
    return re.sub(r"\{(\w+)\}", lambda m: str(values.get(m[1], m[0])), text)


def mark(text):
    """A text that is shown later, by tr() of what this returns: a constant, say."""
    return text


def tr(text, **values):
    """The text in the app's language, with {name} replaced by the value of that name."""
    return _fill(_texts.get(text) or text.partition("##")[0], values)


def trn(n, one, other, **values):
    """The text for n of something, in the app's language; {n} is n with its separators."""
    found = _texts.get(other)
    if isinstance(found, dict):
        found = found["one" if n == 1 or (n == 0 and _code == "fr") else "other"]
    return _fill(found or (one if n == 1 else other).partition("##")[0], {"n": number(n), **values})


def sentences(*texts):
    """Whole sentences one after the other; Chinese and Japanese have no space between them."""
    return ("" if _code in ("zh-TW", "zh-CN", "ja") else " ").join(text for text in texts if text)


def everywhere(text):
    """The text in every language: to know one again that was saved in another."""
    return {text.partition("##")[0]} | {texts(c)[text] for c in LANGUAGES if text in texts(c)}


def localize(digits):
    """'1,234.56', as Python writes it, with this language's separators."""
    return digits.translate({ord(","): _numbers.group, ord("."): _numbers.point})


def number(n):
    """A whole number: 1,234."""
    return localize(f"{n:,d}")


def example():
    """A short way to type an amount: 1.5k, or 1.5萬 where that is what large amounts are counted in."""
    unit = _numbers.units[-1][1]
    return localize("1.5") + (unit if unit in ("萬", "万", "만") else "k")


def percent(fraction):
    """83%, or 83 % where it's written with a space."""
    return tr("{n}%", n=localize(f"{fraction * 100:.0f}"))
