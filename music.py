"""Install the official stable Linux build without running Debian maintainer scripts."""
import base64
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess as sp
import tempfile

BASE = "https://desktop.app.music.yandex.net/stable/"
APP = Path(".local/opt/yandex-music")
ICON = Path(".local/share/icons/hicolor/256x256/apps/yandexmusic.png")


def release(manifest):
    # Only the top-level Electron updater keys. Never execute manifest data.
    path = re.search(r"^path: (Yandex_Music_amd64_[0-9]+\.[0-9]+\.[0-9]+\.deb)$", manifest, re.M)
    digest = re.search(r"^sha512: (?:>-?\n +)?([A-Za-z0-9+/]{86}==)$", manifest, re.M)
    if not path or not digest:
        raise ValueError("Неизвестный формат latest-linux.yml")
    return path[1], base64.b64decode(digest[1], validate=True)


def download(name, dest):
    sp.run(["curl", "--proto", "=https", "--fail", "--location", "--silent",
            "--show-error", "--connect-timeout", "15", "--max-time", "300",
            "--retry", "3", "--output", dest, BASE + name], check=True)


def verify(path, expected):
    with path.open("rb") as stream:
        if hashlib.file_digest(stream, "sha512").digest() != expected:
            raise ValueError("Не совпала SHA-512 Яндекс Музыки")


def executable(home):
    for path in (home / APP / "yandexmusic", Path("/usr/bin/yandexmusic"), Path("/usr/bin/yandex-music")):
        if path.is_file() and os.access(path, os.X_OK):
            return path


def install(home):
    if existing := executable(home):
        return existing
    dest = home / APP
    if dest.exists() or dest.is_symlink() or not dest.parent.resolve().is_relative_to(home.resolve()):
        raise ValueError(f"Проверьте каталог {dest}. Существующие файлы сохранены.")
    dest.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=dest.parent) as tmp:
        tmp = Path(tmp)
        manifest = tmp / "latest-linux.yml"
        download(manifest.name, manifest)
        name, digest = release(manifest.read_text())
        print("Яндекс Музыка ·", name, flush=True)
        deb = tmp / name
        download(name, deb)
        verify(deb, digest)
        with (tmp / "payload").open("wb") as stream:
            sp.run(["bsdtar", "-xOf", deb, "data.tar.*"], stdout=stream, check=True)
        sp.run(["bsdtar", "--no-same-owner", "--no-same-permissions", "-xf", tmp / "payload",
                "-C", tmp, "./opt/Яндекс Музыка", "./usr/share/icons/hicolor/256x256/apps/yandexmusic.png"],
               check=True)
        app = tmp / "opt/Яндекс Музыка"
        binary = app / "yandexmusic"
        if not binary.is_file() or binary.is_symlink() or not os.access(binary, os.X_OK):
            raise ValueError("В пакете не найден исполняемый файл yandexmusic")
        icon = home / ICON
        if not icon.exists() and not icon.is_symlink() and icon.parent.resolve().is_relative_to(home.resolve()):
            icon.parent.mkdir(parents=True, exist_ok=True)
            with icon.open("xb") as out, (tmp / "usr/share/icons/hicolor/256x256/apps/yandexmusic.png").open("rb") as src:
                shutil.copyfileobj(src, out)
        app.rename(dest)
    return dest / "yandexmusic"
