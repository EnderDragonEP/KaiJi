"""The app's name as its titles show it: "KaiJi 開吉" where Chinese is read, and "KaiJi" alone
everywhere else. Sentences say KaiJi everywhere. Kaiji.Mobile/lib/src/name.dart is the same."""

NAME = "KaiJi"
CHINESE_NAME = "KaiJi 開吉"
# Chinese, and the kinds of it that have a language code of their own
LANGUAGES = {"zh", "yue", "wuu", "hak", "nan", "gan", "hsn", "cmn", "lzh"}
REGIONS = {"CN", "TW", "HK", "MO", "SG"}        # where Chinese is an official language


def title(languages=(), region=""):
    """CHINESE_NAME when one of the languages ("zh-Hant-TW", "en_SG"...) is Chinese or belongs
    to a Chinese-speaking region, or when the region ("TW") is one; NAME otherwise."""
    for tag in languages:
        language, *rest = str(tag or "").replace("_", "-").split("-")
        if language.lower() in LANGUAGES or REGIONS.intersection(part.upper() for part in rest):
            return CHINESE_NAME
    return CHINESE_NAME if str(region or "").upper() in REGIONS else NAME


def device():
    """(languages, region) as Windows has them for this user: the display languages, the languages
    added in Settings (one added for its keyboard counts: its user reads it) and the regional
    format's, those that say most about what the user reads first; and the country or region."""
    display, added, region_format, region = [], [], [], ""
    try:
        import ctypes
        kernel = ctypes.windll.kernel32
        text = ctypes.create_unicode_buffer(85)                 # the longest a locale's name gets
        if kernel.GetUserDefaultLocaleName(text, len(text)):
            region_format.append(text.value)
        count, size = ctypes.c_ulong(), ctypes.c_ulong()
        ask = 8, ctypes.byref(count)                            # 8: their names, not their numbers
        if kernel.GetUserPreferredUILanguages(*ask, None, ctypes.byref(size)):
            names = ctypes.create_unicode_buffer(size.value)
            if kernel.GetUserPreferredUILanguages(*ask, names, ctypes.byref(size)):
                display += [name for name in names[:size.value].split("\0") if name]
        if kernel.GetUserDefaultGeoName(text, len(text)):       # Windows 10 1709 and later
            region = text.value
    except (AttributeError, OSError):                           # not Windows, or an older one
        pass
    try:
        import winreg
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Control Panel\International\User Profile") as key:
            listed = winreg.QueryValueEx(key, "Languages")[0]
        added += listed if isinstance(listed, list) else [listed]
    except (ImportError, OSError):
        pass
    return display + added + region_format, region
