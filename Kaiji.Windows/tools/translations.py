"""The texts of both apps and their translations: checks them, and makes the phone's file.

    python Kaiji.Windows/tools/translations.py            what is missing or doesn't fit
    python Kaiji.Windows/tools/translations.py --write    also puts translations/<language>.json in
                                                          the order the texts come in the apps, and
                                                          writes the phone's translations.g.dart
    python Kaiji.Windows/tools/translations.py --texts    every text as JSON, with where it's used

The translations are in Kaiji.Windows/kaiji_app/translations/<language>.json, by their English
texts: change them there, then run this with --write. A text that counts something has {"one":
..., "other": ...} in German, Spanish and French. The languages that don't tell the two apart have
one text for it, or two as well where one is said in a way of its own (每月, not 每 1 個月). The texts themselves are found in the code: what tr(), trn() and mark() are given,
in the PC's Python and in the phone's Dart. tests/test_translations.py runs the same check.
"""
import argparse
import ast
import glob
import json
import os
import re
import sys

WINDOWS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PC = os.path.join(WINDOWS, "kaiji_app")
PHONE = os.path.join(os.path.dirname(WINDOWS), "Kaiji.Mobile", "lib")
FOLDER = os.path.join(PC, "translations")
DART = os.path.join(PHONE, "src", "translations.g.dart")
COUNTING = ("de", "es", "fr")                    # languages with a singular: they need both forms
LANGUAGES = ("de", "es", "fr", "zh-TW", "zh-CN", "ja", "ko")
OPTIONAL = {"th"}                                # {placeholders} a translation may leave out
_HOLE = re.compile(r"\{(\w+)\}")


class Text:
    """An English text: how it is said for one, if it counts, and where it is used."""

    def __init__(self, one=None):
        self.one, self.used = one, []


def _add(found, problems, where, args):
    """args: the texts a call was given; None for one that isn't written out there."""
    if not args or args[-1] is None:
        return                                   # tr(a constant): mark() has its text
    text, one = args[-1], args[0] if len(args) > 1 else None
    known = found.setdefault(text, Text(one))
    if known.one != one:
        problems.append(f"{where}: “{text}” is used with and without counting, or with two singulars")
    known.used.append(where)


def _python(found, problems):
    for path in sorted(glob.glob(os.path.join(PC, "*.py"))):
        if os.path.basename(path) == "lang.py":
            continue
        with open(path, encoding="utf-8") as f:
            tree = ast.parse(f.read())
        calls = [n for n in ast.walk(tree) if isinstance(n, ast.Call)]
        for call in sorted(calls, key=lambda n: (n.lineno, n.col_offset)):
            name = getattr(call.func, "id", getattr(call.func, "attr", ""))
            if name not in ("tr", "trn", "mark"):
                continue
            where = f"{os.path.basename(path)}:{call.lineno}"
            args = [a.value if isinstance(a, ast.Constant) and isinstance(a.value, str) else None
                    for a in call.args]
            if name == "trn":
                if len(args) != 3 or None in args[1:]:
                    problems.append(f"{where}: trn() needs a number and two texts written out")
                    continue
                args = args[1:]
            elif any(isinstance(a, ast.JoinedStr) for a in call.args) and "##category" not in ast.unparse(call):
                problems.append(f"{where}: {name}() of an f-string: give it {{names}} and values instead")
            _add(found, problems, where, args)
    found["{n}%"] = found.get("{n}%") or Text()
    found["{n}%"].used.append("lang.py")


_STRING = re.compile(r"""(r?)('(?:\\.|[^'\\\n])*'|"(?:\\.|[^"\\\n])*")\s*""")
_ESCAPES = {"n": "\n", "t": "\t", "\\": "\\", "'": "'", '"': '"', "$": "$"}


def _dart_text(source, at):
    """(the text written at `at`, where it ends): string literals next to each other are one. The
    text is None when something else is there, or when a literal has a $value in it."""
    text, match = "", _STRING.match(source, at)
    if not match:
        return None, at
    plain = True
    while match:
        body = match[2][1:-1]
        if not match[1]:
            plain = plain and not re.search(r"(?<!\\)\$", body)
            body = re.sub(r"\\u\{?([0-9A-Fa-f]+)\}?|\\(.)",
                          lambda m: chr(int(m[1], 16)) if m[1] else _ESCAPES.get(m[2], m[2]), body)
        text, at = text + body, match.end()
        match = _STRING.match(source, at)
    return text if plain else None, at


def _dart(found, problems):
    paths = glob.glob(os.path.join(PHONE, "**", "*.dart"), recursive=True)
    for path in sorted(paths):
        if os.path.basename(path) in ("lang.dart", "translations.g.dart"):
            continue
        with open(path, encoding="utf-8") as f:
            source = f.read()
        # comments out, their lines kept, so that an example in one isn't taken for a text
        source = re.sub(r"(?m)(^\s*|\s)//.*$", r"\1", source)
        for call in re.finditer(r"(?<![\w$])(tr|trn)\(\s*", source):
            where = f"{os.path.basename(path)}:{source.count(chr(10), 0, call.start()) + 1}"
            at, args = call.end(), []
            if call[1] == "trn":
                depth = 0                        # over the number, to the comma after it
                while source[at] != "," or depth:
                    depth += {"(": 1, "[": 1, "{": 1, ")": -1, "]": -1, "}": -1}.get(source[at], 0)
                    at += 1
            for _ in range(2 if call[1] == "trn" else 1):
                at = re.compile(r"[\s,]*").match(source, at).end()
                text, at = _dart_text(source, at)
                args.append(text)
            if None in args and call[1] == "trn":
                problems.append(f"{where}: trn() needs two texts written out")
                continue
            if args == [None] and source[call.end()] in "'\"" and "##" not in source[call.end():at]:
                problems.append(f"{where}: tr() of a text with a $value: give it {{names}} and values instead")
            _add(found, problems, where, args)


def texts():
    """({English text: Text}, problems), in the order they come in the code, the PC's first."""
    found, problems = {}, []
    _python(found, problems)
    _dart(found, problems)
    return found, problems


def load(language):
    path = os.path.join(FOLDER, f"{language}.json")
    if not os.path.exists(path):
        return {}
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def problems_of(language, found, have):
    """What is missing or doesn't fit in one language's translations."""
    out = [f"{language}: not translated: “{text}”" for text in found if text not in have]
    out += [f"{language}: no longer used: “{text}”" for text in have if text not in found]
    for text, said in have.items():
        if text not in found:
            continue
        counts, two = found[text].one is not None, isinstance(said, dict)
        forms = said if two else {"other": said}
        if (two and (not counts or set(said) != {"one", "other"})) or (counts and language in COUNTING and not two):
            out.append(f"{language}: “{text}” should be " + ("{one, other}" if counts else "one text"))
            continue
        holes = set(_HOLE.findall(text)) | set(_HOLE.findall(found[text].one or ""))
        for form, words in forms.items():
            if not isinstance(words, str) or not words.strip() or words != words.strip() or "##" in words:
                out.append(f"{language}: “{text}” ({form}) is empty, has a space around it, or a ##")
                continue
            has = set(_HOLE.findall(words))
            may_miss = OPTIONAL | ({"n"} if form == "one" else set())
            if has - holes or holes - has - may_miss:
                out.append(f"{language}: “{text}” ({form}) has {sorted(has)}, not {sorted(holes)}")
    return out


def _quoted(text):
    text = text.replace("\\", "\\\\").replace("$", "\\$").replace("\n", "\\n")
    text = "".join(f"\\u{ord(c):04x}" if c in "\u00a0\u202f" else c for c in text)
    return "'" + text.replace("'", "\\'") + "'" if "'" not in text or '"' in text else f'"{text}"'


def dart(found):
    """What translations.g.dart should say."""
    lines = ["// Made by Kaiji.Windows/tools/translations.py --write from the PC app's",
             "// translations/<language>.json: change those instead.",
             "// ignore_for_file: lines_longer_than_80_chars, prefer_single_quotes", "",
             "/// {language: {English text: its translation, or its {one, other}}}, for lang.dart.",
             "const translations = <String, Map<String, Object>>{"]
    for language in LANGUAGES:
        have = load(language)
        lines.append(f"  '{language}': {{")
        for text in found:
            if text in have and any("dart" in where for where in found[text].used + _by_name(text)):
                said = have[text]
                value = (f"{{'one': {_quoted(said['one'])}, 'other': {_quoted(said['other'])}}}"
                         if isinstance(said, dict) else _quoted(said))
                lines.append(f"    {_quoted(text)}: {value},")
        lines.append("  },")
    return "\n".join(lines) + "\n};\n"


def _by_name(text):
    """The phone builds these texts from a name (dates.dart, store.dart, lang.dart)."""
    return ["dart"] if text.endswith(("##short", "##category")) or text in _NAMES else []


_NAMES = {"{n}%", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday",
          "January", "February", "March", "April", "May", "June", "July", "August", "September",
          "October", "November", "December"}


def read(path):
    if not os.path.exists(path):
        return ""
    with open(path, encoding="utf-8") as f:              # line endings as they are read: any
        return f.read()


def check():
    """Everything that is wrong, as lines of text."""
    found, problems = texts()
    for language in LANGUAGES:
        problems += problems_of(language, found, load(language))
    if read(DART) != dart(found):
        problems.append("the phone's translations.g.dart is out of date: run tools/translations.py --write")
    return problems


def write():
    found, _ = texts()
    for language in LANGUAGES:
        have = load(language)
        if have:
            ordered = {text: have[text] for text in found if text in have}
            ordered |= {text: said for text, said in have.items() if text not in found}
            with open(os.path.join(FOLDER, f"{language}.json"), "w", encoding="utf-8") as f:
                json.dump(ordered, f, ensure_ascii=False, indent=1)
                f.write("\n")
    with open(DART, "w", encoding="utf-8") as f:
        f.write(dart(found))


def main():
    parser = argparse.ArgumentParser(description="Check the translations, and make the phone's file.")
    parser.add_argument("--write", action="store_true", help="put them in order and write translations.g.dart")
    parser.add_argument("--texts", action="store_true", help="print every text as JSON")
    args = parser.parse_args()
    sys.stdout.reconfigure(encoding="utf-8")
    if args.texts:
        found, _ = texts()
        print(json.dumps([{"text": text, **({"one": t.one} if t.one else {}), "used": t.used}
                          for text, t in found.items()], ensure_ascii=False, indent=1))
        return 0
    if args.write:
        write()
    problems = check()
    print("\n".join(problems) or f"All {len(texts()[0])} texts are there in {len(LANGUAGES)} languages.")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
