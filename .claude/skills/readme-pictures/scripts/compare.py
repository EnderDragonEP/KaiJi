"""Compares newly taken pictures with older ones, and says which really changed.

    python .claude/skills/readme-pictures/scripts/compare.py NEW                 # with .asset
    python .claude/skills/readme-pictures/scripts/compare.py NEW --with OLD      # with another folder
    python .claude/skills/readme-pictures/scripts/compare.py NEW --with OLD --copy
    python .claude/skills/readme-pictures/scripts/compare.py NEW --language zh-TW ...  # .asset/zh-TW

NEW and OLD are folders of pictures with the same names. A picture is "the same" when no pixel
differs, "noise" when none differs by more than a few steps of 255, and "changed" otherwise,
with where. --copy copies the changed and the new ones from NEW into .asset/, whatever they were
compared with, and only those: a picture that is the same would make a commit of pictures that
look alike.

Needs PySide6, as Kaiji for Windows does.
"""
import argparse
import os
import shutil
import sys

from PySide6.QtGui import QImage

ASSET = os.path.join(os.path.abspath(os.path.join(os.path.dirname(__file__), *[".."] * 4)), ".asset")
NOISE = 3  # steps of 255


def pixels(file):
    image = QImage(file)
    if image.isNull():
        sys.exit(f"{file} is not a picture.")
    return image.convertToFormat(QImage.Format_ARGB32)


def difference(old, new):
    """((left, top, right, bottom) of the pixels that differ, by how much at most), or None when
    none does. The two are of one size."""
    width, height, line = old.width(), old.height(), old.bytesPerLine()
    a, b = bytes(old.constBits()), bytes(new.constBits())
    left, top, right, bottom, most = width, None, 0, 0, 0
    for y in range(height):
        row_a, row_b = a[y * line:y * line + width * 4], b[y * line:y * line + width * 4]
        if row_a == row_b:
            continue
        top = y if top is None else top
        bottom = y + 1
        for x in range(width):
            one, other = row_a[x * 4:x * 4 + 4], row_b[x * 4:x * 4 + 4]
            if one != other:
                left, right = min(left, x), max(right, x + 1)
                most = max(most, *(abs(p - q) for p, q in zip(one, other)))
    return None if top is None else ((left, top, right, bottom), most)


def main():
    parser = argparse.ArgumentParser(description="Compare newly taken pictures with older ones.")
    parser.add_argument("new", help="the folder the new pictures were saved in")
    parser.add_argument("--with", dest="old", help="the folder to compare them with (default .asset)")
    parser.add_argument("--copy", action="store_true", help="copy the changed and the new pictures into .asset")
    parser.add_argument("--language", default="", help="the README's language: its pictures are in .asset/LANGUAGE")
    args = parser.parse_args()
    kept = os.path.join(ASSET, args.language)
    if args.copy:
        os.makedirs(kept, exist_ok=True)
    args.old = args.old or kept

    for folder in (args.new, args.old):
        if not os.path.isdir(folder):
            sys.exit(f"{folder} is not a folder.")
    names = sorted(n for n in os.listdir(args.new) if n.lower().endswith(".png"))
    if not names:
        sys.exit(f"No pictures in {args.new}.")
    changed = []
    for name in names:
        new_file, old_file = os.path.join(args.new, name), os.path.join(args.old, name)
        if not os.path.exists(old_file):
            print(f"{name}: new")
            changed.append(name)
            continue
        old, new = pixels(old_file), pixels(new_file)
        if old.size() != new.size():
            print(f"{name}: changed, {old.width()} x {old.height()} -> {new.width()} x {new.height()}")
            changed.append(name)
            continue
        found = difference(old, new)
        if found is None:
            print(f"{name}: same")
        elif found[1] <= NOISE:
            print(f"{name}: noise (by {found[1]} at most, in {found[0]})")
        else:
            print(f"{name}: changed, in {found[0]} (left, top, right, bottom), by {found[1]} at most")
            changed.append(name)
    if args.copy:
        for name in changed:
            shutil.copy2(os.path.join(args.new, name), os.path.join(kept, name))
            print(f"Copied {name} into {kept}")


if __name__ == "__main__":
    main()
