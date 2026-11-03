"""Is there a newer Kaiji? Asks GitHub for the repository's latest release (drafts and
pre-releases don't count). The phone's updates.dart asks the same."""
import json
import re
import urllib.error
import urllib.request

from .config import APP_VERSION, REPO

LATEST = f"https://api.github.com/repos/{REPO}/releases/latest"
RELEASES = f"https://github.com/{REPO}/releases"


def version_key(text):
    """(1, 2, 0) for "v1.2.0", "1.2" or "1.2.0+3"."""
    numbers = [int(n) for n in re.findall(r"\d+", text.split("+")[0].split("-")[0])[:3]]
    return tuple(numbers + [0] * (3 - len(numbers)))


def newer(found, current=APP_VERSION):
    return version_key(found) > version_key(current)


def latest(timeout=10):
    """(version, its release page) of the newest release, or None if there isn't one yet.
    OSError when GitHub can't be reached."""
    request = urllib.request.Request(LATEST, headers={
        "Accept": "application/vnd.github+json", "User-Agent": f"Kaiji/{APP_VERSION}"})
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            data = json.load(response)
    except urllib.error.HTTPError as e:
        if e.code == 404:                  # no release yet (or the repository isn't public)
            return None
        raise
    return data["tag_name"].lstrip("vV"), data.get("html_url") or RELEASES
