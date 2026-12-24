"""Paths and app settings. Settings are about this PC - how the app looks, and where it syncs
(config.json; the password is in Windows Credential Manager, see credentials.py); everything
about your money - entries, the plan, the currency - is in the database, so a backup has all of
it."""
import dataclasses
import json
import os

APP_NAME = "Kaiji"                    # the data folder and the taskbar button's id; the name that
                                      # is shown is lang.app_title()
APP_VERSION = "1.2.0"
REPO = "EnderDragonEP/KaiJi"          # on GitHub: where updates.py looks for new versions
REPO_URL = f"https://github.com/{REPO}"
# GPL-3.0 for the app, plus the bundled components and their licenses
LICENSES_URL = f"{REPO_URL}/blob/main/THIRD_PARTY_NOTICES.md"
APP_DIR = os.path.join(os.environ.get("APPDATA") or os.path.expanduser("~"), APP_NAME)
CONFIG_PATH = os.path.join(APP_DIR, "config.json")
DB_PATH = os.path.join(APP_DIR, "kaiji.db")
BACKUP_DIR = os.path.join(APP_DIR, "backups")
LOCK_PATH = os.path.join(APP_DIR, "kaiji.lock")


@dataclasses.dataclass
class Settings:
    week_start: int = 0               # first calendar column: 0 = Monday, 6 = Sunday
    language: str = ""                # one of lang.LANGUAGES, or "" for the language of Windows
    theme: str = "system"             # "system", "light" or "dark"
    accent_color: str = ""            # "#rrggbb", or "" for the Windows accent color
    welcomed: bool = False            # the first-run setup was shown
    check_updates: bool = True        # ask GitHub for a newer version when Kaiji starts
    sync: bool = False                # sync through PostgreSQL (sync.py)
    sync_host: str = ""
    sync_port: int = 5432
    sync_database: str = "kaiji"
    sync_user: str = "kaiji"
    sync_tls: bool = True             # an encrypted connection

    @classmethod
    def load(cls):
        try:
            with open(CONFIG_PATH, encoding="utf-8") as f:
                data = json.load(f)
        except (FileNotFoundError, ValueError):
            return cls()
        names = {f.name for f in dataclasses.fields(cls)}
        return cls(**{k: v for k, v in data.items() if k in names})

    def save(self):
        os.makedirs(APP_DIR, exist_ok=True)
        tmp = CONFIG_PATH + ".tmp"
        with open(tmp, "w", encoding="utf-8") as f:
            json.dump(dataclasses.asdict(self), f, ensure_ascii=False, indent=2)
        os.replace(tmp, CONFIG_PATH)
