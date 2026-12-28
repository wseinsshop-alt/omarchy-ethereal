"""Install the Ethereal desktop on a fresh Omarchy session."""
import argparse
import music
import sys
import json
import os
import re
import shutil
import subprocess as sp
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent
HOME = Path.home()
APPS = Path(".local/share/applications")
STATE = Path(".local/state/omarchy")
UNITS = ("desktop-idle.service", "hide-steam-games.path", "hide-steam-games.service")
SYSTEM_APPS = Path("/usr/share/applications")
LOCAL_INSTALLS = {"discord": ".local/opt/discord/discord", "cmatrix": ".local/bin/cmatrix"}
THEME = Path("/usr/share/omarchy/themes/ethereal/backgrounds/2-meadow.webp")


def lines(name):
    return (ROOT / "packages" / name).read_text().splitlines()


def run(*cmd):
    print("+", *cmd, flush=True)
    sp.run(cmd, check=True)


def installed():
    return set(sp.check_output(["pacman", "-Qq"], text=True).splitlines())


def local_installs(home):
    return {name: home / rel for name, rel in LOCAL_INSTALLS.items()
            if (home / rel).is_file() and os.access(home / rel, os.X_OK)}


def has_launcher(home, name):
    return any((base / (name + ".desktop")).is_file() for base in (home / APPS, SYSTEM_APPS))


def launchers(home):
    for name in lines("removed-launchers"):
        rel = APPS / name
        f = home / rel
        if f.is_file() and not f.is_symlink() and re.search(
            r"^Exec=(?:/usr/bin/)?omarchy-(?:launch-webapp|webapp-handler-|games-vibes-launch|launch-terminal-herdr)",
            f.read_text(errors="ignore"), re.M
        ):
            yield rel


def validate_home(home):
    if not re.fullmatch(r"/[A-Za-z0-9._/-]+", str(home)):
        raise SystemExit("Для этого профиля нужен простой путь HOME без пробелов.")


def stage(dest, home, removing=False):
    validate_home(home)
    source = ROOT / "home"
    for src in source.rglob("*"):
        if not src.is_file():
            continue
        out = dest / src.relative_to(source)
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_bytes(src.read_bytes().replace(b"@@HOME@@", os.fsencode(home)))
        shutil.copymode(src, out)
        if out.parent == dest / ".local/bin":
            out.chmod(0o755)
    binary = dest / ".local/bin"
    run("cc", "-O2", ROOT / "src/vitals.c", "-o", binary / "arch-vitals-sample", "-ldl")
    run("cc", "-O2", ROOT / "src/spectrum.c", "-o", binary / "arch-melody-spectrum",
        "-lpulse-simple", "-lpulse", "-lfftw3f", "-lm")
    discord = local_installs(home).get("discord")
    if discord:
        shortcut = dest / APPS / "discord.desktop"
        shortcut.write_text(shortcut.read_text().replace("/usr/bin/discord ", f"{discord} ")
                            + f"Path={discord.parent}\n")
    launcher = dest / APPS / "yandexmusic.desktop"
    player = music.executable(home)
    if player:
        launcher.write_text(launcher.read_text().replace("Exec=yandex-music ", f'Exec="{player}" '))
    else:
        launcher.unlink()
    config = dest / ".config/omarchy/shell.json"
    shell = json.loads(config.read_text())
    # Keep the saved order but omit integrations unavailable on this machine.
    optional = {"omacalc", "omawrite", "cliamp", "Game Vibes"}
    removed = set(lines("remove")) | {Path(x).stem for x in lines("removed-launchers")} if removing else set()
    shell["dock"]["pinned"] = [
        app for app in shell["dock"]["pinned"]
        if (app != "yandexmusic" or player)
        and (app not in optional or (app not in removed and has_launcher(home, app)))
    ]
    if not (home / ".config/omarchy/plugins/superwhisper-panel/manifest.json").is_file():
        layout = shell["bar"]["layout"]
        layout["tray"] = [item for item in layout["tray"] if item.get("id") != "superwhisper.panel"]
    if not has_launcher(home, "superwhisper-url"):
        mime = dest / ".config/mimeapps.list"
        mime.write_text(mime.read_text().replace("x-scheme-handler/superwhisper=superwhisper-url.desktop\n", ""))
        (dest / ".config/omarchy/defaults/dictation").unlink()
    config.write_text(json.dumps(shell, indent=2) + "\n")
    steam = SYSTEM_APPS / "steam.desktop"
    if steam.is_file():
        (dest / APPS / "steam.desktop").write_text(
            steam.read_text().replace("Exec=/usr/bin/steam ", "Exec=/usr/bin/steam -cef-disable-gpu "))
    # Use the local display identity only when it supports this exact mode.
    if shutil.which("hyprctl") and os.getenv("HYPRLAND_INSTANCE_SIGNATURE"):
        try:
            monitors = json.loads(sp.check_output(["hyprctl", "monitors", "-j"], timeout=5))
        except (OSError, sp.SubprocessError, ValueError):
            print("Не удалось определить монитор. Сохраняю текущий режим.")
            monitors = []
        if len(monitors) == 1 and "2560x1440@180.06Hz" in monitors[0].get("availableModes", []):
            path = dest / STATE / "monitors/settings"
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text("2560x1440@180.06\t\t1\t\t" + monitors[0]["description"] + "\n")


def backup_path(home):
    base = home / ".local/state/ethereal-backups"
    base.mkdir(parents=True, exist_ok=True)
    return Path(tempfile.mkdtemp(dir=base, prefix="before-"))


def deploy(dest, home, backup):
    # Replace individual files only. Keep other files in each directory intact.
    files = [p.relative_to(dest) for p in dest.rglob("*") if p.is_file()]
    saved = []
    for rel in files:
        target = home / rel
        if not target.parent.resolve().is_relative_to(home.resolve()):
            raise RuntimeError(f"Внешняя ссылка в пути {rel}")
        if target.is_dir():
            raise RuntimeError(f"Вместо файла найдена папка {rel}")
        if target.exists() or target.is_symlink():
            old = backup / rel
            old.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(target, old, follow_symlinks=False)
        else:
            saved.append(str(rel))
    (backup / "new-files.txt").write_text("\n".join(saved) + "\n")
    for rel in files:
        target = home / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile(dir=target.parent, delete=False) as tmp:
            tmp.write((dest / rel).read_bytes())
        shutil.copymode(dest / rel, tmp.name)
        os.replace(tmp.name, target)


def cleanup(home, backup, quick=False):
    packages = sorted(installed().intersection(lines("remove")))
    shortcuts = list(launchers(home))
    if not packages and not shortcuts:
        print("Лишних приложений и ярлыков из списка нет.")
        return
    print("К удалению:", *packages)
    print("Перенос в резервную копию:", *(x.name for x in shortcuts))
    if not quick and input("Продолжить очистку? [y/N] ").strip().lower() not in ("y", "yes", "д", "да"):
        print("Очистка пропущена.")
        return
    if packages:
        if "google-chrome" in packages and "firefox" not in installed():
            packages.remove("google-chrome")
            print("Chrome оставлен до установки Firefox.")
    if packages:
        (backup / "removed-packages.txt").write_text("\n".join(packages) + "\n")
        run("sudo", "pacman", "-R", *(["--noconfirm"] if quick else []), "--", *packages)
        if quick and installed().intersection(packages):
            raise SystemExit("Некоторые приложения остались. Автоперезагрузка отменена.")
    for rel in shortcuts:
        (backup / rel).parent.mkdir(parents=True, exist_ok=True)
        shutil.move(home / rel, backup / rel)


def steam_graphics():
    # Resolve Vulkan for the target computer BEFORE pacman chooses a provider.
    # Omarchy knows about Intel, AMD, NVIDIA (including 580xx) and hybrid GPUs.
    run("omarchy-install-gaming-gpu-lib32")
    try:
        run("pacman", "-T", "vulkan-driver", "lib32-vulkan-driver")
    except sp.CalledProcessError:
        raise SystemExit("Нет подходящей пары библиотек Vulkan для Steam. Установка остановлена до очистки.")


def main():
    parser = argparse.ArgumentParser(description="Omarchy Ethereal")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--quick", action="store_true", help="Установка, очистка и перезагрузка")
    mode.add_argument("--apply", action="store_true", help="Установить профиль")
    mode.add_argument("--clean-only", action="store_true", help="Только очистка")
    mode.add_argument("--check", action="store_true", help="Проверить сборку во временной папке")
    parser.add_argument("--clean", action="store_true", help="Предложить очистку после установки")
    parser.add_argument("--no-aur", action="store_true", help="Пропустить AUR")
    parser.add_argument("--no-music", action="store_true", help="Не загружать Яндекс Музыку")
    parser.add_argument("--music-only", action="store_true", help="Установить только Яндекс Музыку и ярлык")
    args = parser.parse_args()
    validate_home(HOME)
    if args.music_only:
        if args.quick or args.apply or args.clean or args.clean_only or args.check or args.no_music:
            parser.error("--music-only используется отдельно")
        if os.geteuid() == 0 or os.uname().machine != "x86_64":
            raise SystemExit("Запустите от обычного пользователя на x86_64.")
        player = music.install(HOME)
        with tempfile.TemporaryDirectory() as tmp:
            rel = APPS / "yandexmusic.desktop"
            target = Path(tmp) / rel
            target.parent.mkdir(parents=True)
            target.write_text((ROOT / "home" / rel).read_text().replace("Exec=yandex-music ", f'Exec="{player}" '))
            deploy(Path(tmp), HOME, backup_path(HOME))
        print("Яндекс Музыка готова:", player)
        return
    if args.quick:
        args.apply = args.clean = True
    if args.clean and not args.apply:
        parser.error("--clean применяется с --apply. Для отдельной очистки есть --clean-only.")
    if args.check:
        with tempfile.TemporaryDirectory() as tmp:
            dest = Path(tmp)
            stage(dest, HOME)
            print("Сборка проверена:", sum(p.is_file() for p in dest.rglob("*")), "файлов")
        return
    current = installed()
    missing = sorted(set(lines("install")) - current - local_installs(HOME).keys())
    aur = [] if args.no_aur else sorted(set(lines("aur")) - current)
    if not args.clean_only:
        print("Добавить:", *missing)
        print("AUR:", *aur)
        print("Яндекс Музыка:", music.executable(HOME) or ("пропуск" if args.no_music else "стабильная версия с сервера Яндекса"))
    print("Кандидаты на удаление:", *sorted(current.intersection(lines("remove"))))
    print("Ярлыки для переноса:", *(p.name for p in launchers(HOME)))
    if not (args.apply or args.clean_only):
        print("Предпросмотр. Ничего не изменено.")
        return
    if os.geteuid() == 0 or "omarchy" not in current or os.uname().machine != "x86_64":
        raise SystemExit("Запусти от обычного пользователя в Omarchy x86_64.")
    if args.apply and not os.getenv("HYPRLAND_INSTANCE_SIGNATURE"):
        raise SystemExit("Требуется сеанс Hyprland.")
    if args.apply and not THEME.exists() and "omarchy-themes-backgrounds" not in missing:
        missing.append("omarchy-themes-backgrounds")
    auto = ["--noconfirm"] if args.quick else []
    if args.quick:
        print("Через 10 секунд начнётся установка с очисткой и дальнейшей перезагрузкой. Отмена — Ctrl+C или Ctrl+Z в Bash этого профиля.", flush=True)
        time.sleep(10)
        run("sudo", "-v")
    backup = backup_path(HOME)
    print("Резервная папка:", backup, flush=True)
    if args.apply:
        if "steam" in missing:
            steam_graphics()
        if missing:
            run("sudo", "pacman", "-S", "--needed", *auto, "--", *missing)
            if set(missing) - installed():
                raise SystemExit("Установка зависимостей отменена. Конфиги и приложения сохранены.")
        if not THEME.exists():
            raise SystemExit("Не найдены обои Meadow. Проверьте omarchy-themes-backgrounds.")
        if aur:
            for package in aur:
                try:
                    flags = ["--noconfirm", "--answerclean", "None", "--answerdiff", "None"] if args.quick else []
                    run("yay", "-S", "--needed", *flags, package)
                except (sp.CalledProcessError, FileNotFoundError):
                    if args.quick:
                        raise SystemExit(f"Сбой установки {package}. Очистка и перезагрузка отменены.")
                    print("Пропущен пакет AUR:", package)
            if args.quick and set(aur) - installed():
                raise SystemExit("Не все пакеты AUR установлены. Очистка и перезагрузка отменены.")
        if not args.no_music:
            try:
                music.install(HOME)
            except (OSError, ValueError, sp.SubprocessError) as error:
                print(f"Яндекс Музыка пропущена ({error}). Повторите bash install.sh --music-only", file=sys.stderr)
                if args.quick:
                    args.quick = args.clean = False
                    print("Продолжаю настройку без очистки и перезагрузки.")
        with tempfile.TemporaryDirectory() as tmp:
            dest = Path(tmp)
            stage(dest, HOME, removing=args.quick)
            for rel in [STATE / "current", Path(".config/omarchy/language"),
                        Path(".config/uwsm/env.d/50-omarchy-language")]:
                src = HOME / rel
                if src.is_dir():
                    shutil.copytree(src, backup / rel, symlinks=True)
                elif src.is_file():
                    (backup / rel).parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(src, backup / rel, follow_symlinks=False)
            deploy(dest, HOME, backup)
        run("omarchy-language", "ru")
        run("omarchy-theme-set", "ethereal")
        run("omarchy-icons-set", "papercraft")
        run("omarchy-theme-bg-set", HOME / STATE / "current/theme/backgrounds/2-meadow.webp")
        run("hyprctl", "reload")
        problems = sp.check_output(["hyprctl", "configerrors"], text=True).strip()
        if problems:
            raise SystemExit(f"Ошибки Hyprland. Очистка и перезагрузка отменены. Копия: {backup}\n{problems}")
        run("systemctl", "--user", "daemon-reload")
        run("systemctl", "--user", "enable", *UNITS)
    if args.clean_only or args.clean:
        cleanup(HOME, backup, args.quick)
    if shutil.which("update-desktop-database"):
        run("update-desktop-database", HOME / APPS)
    if args.apply:
        required = set(lines("install")) | (set() if args.no_aur else set(lines("aur")))
        left = sorted(required - installed() - local_installs(HOME).keys())
        if left:
            print("Остались неустановленными:", *left)
        if args.quick:
            if left:
                raise SystemExit("Автоперезагрузка отменена.")
            for unit in UNITS:
                run("systemctl", "--user", "is-enabled", unit)
            print("Готово. Перезагрузка через 15 секунд. Отмена — Ctrl+C или Ctrl+Z в Bash этого профиля.", flush=True)
            time.sleep(15)
            run("systemctl", "reboot")
        else:
            print("Выйди из сеанса и войди снова.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, sp.SubprocessError) as error:
        raise SystemExit(f"Не удалось завершить установку. {error}") from None
