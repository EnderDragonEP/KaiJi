# Third-party notices

Kaiji is licensed under the [GNU General Public License v3.0](LICENSE).
It is built on the open-source components below. The `dist\Kaiji` folder of Kaiji for Windows and the APK of Kaiji for Android contain the ones listed for them; running from source only needs them installed (see `Kaiji.Windows/requirements.txt` and `Kaiji.Mobile/pubspec.yaml`).

## Kaiji for Windows

### Main components (Windows)

| Component | Version | License | Source |
| --- | --- | --- | --- |
| [PySide6](https://pyside.org) and shiboken6 | 6.12.0 | LGPL-3.0 | <https://code.qt.io/cgit/pyside/pyside-setup.git/> |
| [Qt 6](https://www.qt.io/) (via PySide6) | 6.12.0 | LGPL-3.0 | <https://download.qt.io/official_releases/qt/> |
| [PySide6-Fluent-Widgets](https://github.com/zhiyiYo/PyQt-Fluent-Widgets) | 1.11.3 | GPL-3.0 | <https://github.com/zhiyiYo/PyQt-Fluent-Widgets/tree/PySide6> |
| [PySideSix-Frameless-Window](https://github.com/zhiyiYo/PyQt-Frameless-Window) | 0.8.2 | LGPL-3.0 | <https://github.com/zhiyiYo/PyQt-Frameless-Window/tree/PySide6> |
| [psycopg](https://www.psycopg.org/) and psycopg-binary | 3.3.6 | LGPL-3.0 | <https://github.com/psycopg/psycopg> |
| [libpq](https://www.postgresql.org/docs/current/libpq.html), PostgreSQL's client library (via psycopg-binary) | 18.4 | PostgreSQL License | <https://www.postgresql.org/ftp/source/> |
| [OpenSSL](https://www.openssl.org/) (via psycopg-binary, and Python's own) | 3.6.4 and 3.0.15 | Apache-2.0 | <https://github.com/openssl/openssl> |
| [Python](https://www.python.org/) | 3.12 | PSF License Agreement | <https://www.python.org/downloads/source/> |
| [PyInstaller](https://pyinstaller.org/) bootloader | 6.22.3 | GPL-2.0-or-later with Bootloader Exception | <https://github.com/pyinstaller/pyinstaller> |

### Supporting packages (Windows)

| Package | Version | License | Source |
| --- | --- | --- | --- |
| darkdetect | 0.8.0 | BSD-3-Clause | <https://github.com/albertosottile/darkdetect> |
| pywin32 | 310 | PSF-2.0 / BSD-3-Clause style | <https://github.com/mhammond/pywin32> |
| typing_extensions | 4.15.0 | PSF-2.0 | <https://github.com/python/typing_extensions> |
| tzdata | 2025.1 | Apache-2.0 | <https://github.com/python/tzdata> |

The versions are the ones used to build the exe. The widget library's optional blur effect would also bring in NumPy, SciPy and Pillow; Kaiji doesn't use it, so the exe leaves them out.

## Kaiji for Android

### Main components (Android)

| Component | Version | License | Source |
| --- | --- | --- | --- |
| [Flutter](https://flutter.dev/), framework and engine (the engine with its own third-party libraries, such as Skia and ICU) | 3.47.9 | BSD-3-Clause; the engine's libraries under their own licenses | <https://github.com/flutter/flutter> |
| [Dart](https://dart.dev/) runtime | 3.13.7 | BSD-3-Clause | <https://github.com/dart-lang/sdk> |
| [postgres](https://pub.dev/packages/postgres) | 3.5.20 | BSD-3-Clause | <https://github.com/isoos/postgresql-dart> |
| [sqflite](https://pub.dev/packages/sqflite) and sqflite_common | 2.4.5, 2.5.14 | BSD-2-Clause | <https://github.com/tekartik/sqflite> |
| [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage) | 11.2.0 | BSD-3-Clause | <https://github.com/mogol/flutter_secure_storage> |
| [shared_preferences](https://pub.dev/packages/shared_preferences) | 2.5.6 | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/shared_preferences> |
| [path_provider](https://pub.dev/packages/path_provider) | 2.1.6 | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/path_provider> |
| [url_launcher](https://pub.dev/packages/url_launcher) | 6.3.3 | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/url_launcher> |
| [share_plus](https://pub.dev/packages/share_plus) | 13.3.1 | BSD-3-Clause | <https://github.com/fluttercommunity/plus_plugins> |
| [file_picker](https://pub.dev/packages/file_picker) | 13.3.0 | MIT | <https://github.com/vicajilau/flutter_file_picker> |
| [dynamic_color](https://pub.dev/packages/dynamic_color) | 2.1.0 | Apache-2.0 | <https://github.com/material-foundation/flutter-packages/tree/main/packages/dynamic_color> |
| [path](https://pub.dev/packages/path) | 1.9.1 | BSD-3-Clause | <https://github.com/dart-lang/core/tree/main/pkgs/path> |
| [Material Icons](https://fonts.google.com/icons) font (only the icons Kaiji uses) | – | Apache-2.0 | <https://github.com/google/material-design-icons> |

### Supporting packages (Android)

The packages above use these. Each is on [pub.dev](https://pub.dev), with a link to its source there.

| License | Packages |
| --- | --- |
| BSD-3-Clause | args 2.7.0, async 2.13.1, buffer 1.2.3, characters 1.4.1, charcode 1.4.0, collection 1.19.1, cross_file 0.3.5+5, crypto 3.0.8, cupertino_ui 1.1.4, ffi 2.2.0, file 7.0.1, fixnum 1.1.1, flutter_secure_storage_platform_interface 2.1.1, intl 0.20.3, jni 1.1.0, jni_flutter 1.0.4+1, jni_util 1.0.0, material_ui 1.8.0, meta 1.18.3, mime 2.1.0, package_config 3.0.0, path_provider_android 2.3.1, path_provider_platform_interface 2.1.3, platform 3.2.0, plugin_platform_interface 2.1.8, pool 1.5.3, share_plus_platform_interface 7.2.0, shared_preferences_android 2.5.4, shared_preferences_platform_interface 2.4.2, stack_trace 1.12.2, stream_channel 2.1.4, url_launcher_android 6.3.33, url_launcher_platform_interface 2.3.2, vector_math 2.4.0 |
| BSD-2-Clause | sqflite_android 2.4.5, sqflite_platform_interface 2.4.3 |
| MIT | android_file_picker 2.1.2, file_picker_platform_interface 4.2.0, synchronized 3.5.0, uuid 4.6.0 |
| Apache-2.0 | clock 1.1.3, material_color_utilities 0.13.0 |

The versions are the ones used to build the APK. The packages' parts for other platforms (iOS, macOS, Linux, Windows and the web) aren't in it. The APK also carries the full license text of Flutter, its engine's libraries and every package above: Flutter puts them into each app it builds.

## Not included: PostgreSQL

Sync talks to a PostgreSQL server that you run yourself. The server isn't part of Kaiji; only the client side is (libpq in Kaiji for Windows, the postgres package in Kaiji for Android).

## GPL-3.0 components

PySide6-Fluent-Widgets is Copyright (c) zhiyiYo. It is used under the GNU General Public License v3.0, the same license as Kaiji; its full text is in [LICENSE](LICENSE).

## Qt, PySide6, PySideSix-Frameless-Window and psycopg (LGPL-3.0)

The exe contains the Qt 6 libraries, Copyright (c) The Qt Company Ltd. and other contributors, and PySide6 and shiboken6, Copyright (c) The Qt Company Ltd. PySideSix-Frameless-Window is Copyright (c) zhiyiYo, and psycopg is Copyright (C) 2020 The Psycopg Team. They are used under the
[GNU Lesser General Public License v3.0](https://www.gnu.org/licenses/lgpl-3.0.html).
Qt's source code is available from <https://download.qt.io/official_releases/qt/>, PySide6's from <https://code.qt.io/cgit/pyside/pyside-setup.git/> and psycopg's from <https://github.com/psycopg/psycopg>.
Because Kaiji's complete source code and build script are public, you can rebuild the exe with modified versions of these libraries.

## libpq (PostgreSQL License)

The exe contains libpq, PostgreSQL's client library, as included in psycopg-binary, used under the [PostgreSQL License](https://www.postgresql.org/about/licence/).

Portions Copyright (c) 1996-2025, PostgreSQL Global Development Group. Portions Copyright (c) 1994, Regents of the University of California.

## Python (PSF License Agreement)

The exe contains the Python runtime and parts of its standard library, used under the
[PSF License Agreement](https://docs.python.org/3.12/license.html). The runtime includes other libraries under their own licenses, listed on that page; among them OpenSSL (Apache-2.0), SQLite (public domain), libffi (MIT), Expat (MIT), bzip2, liblzma and mpdecimal.

Copyright (c) 2001, 2002, 2003, 2004, 2005, 2006, 2007, 2008, 2009, 2010, 2011, 2012, 2013, 2014, 2015, 2016, 2017, 2018, 2019, 2020, 2021, 2022, 2023 Python Software Foundation; All Rights Reserved.

## PyInstaller bootloader

The exe starts through PyInstaller's bootloader, licensed under the GNU General Public License v2.0 or later with this exception:

> In addition to the permissions in the GNU General Public License, the authors give you unlimited permission to link or embed compiled bootloader and related files into combinations with other programs, and to distribute those combinations without any restriction coming from the use of those files. (The General Public License restrictions do apply in other respects; for example, they cover modification of the files, and distribution when not linked into a combined executable.)

## Microsoft Visual C++ runtime

The exe contains Microsoft's Visual C++ runtime files that Python and Qt need (such as `vcruntime140.dll`, `msvcp140.dll` and `ucrtbase.dll`), redistributed as Microsoft allows for programs built with Visual C++.
