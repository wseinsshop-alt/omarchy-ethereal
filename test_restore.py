import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import restore as app


class Profile(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name) / "newuser"
        self.apps = self.home / app.APPS
        self.apps.mkdir(parents=True)
        self.old = self.apps / "Spotify.desktop"
        self.old.write_text("Exec=omarchy-launch-webapp https://example.org")
        self.custom = self.apps / "Discord.desktop"
        self.custom.write_text("Exec=custom")
        self.backup = app.backup_path(self.home)

    def test_selection(self):
        self.assertEqual(list(app.launchers(self.home)), [app.APPS / "Spotify.desktop"])
        self.assertFalse(set(app.lines("explicit")) & set(app.lines("remove")))
        self.assertFalse(set(app.lines("hardware")) & set(app.lines("install")))
        self.assertIn("steam", app.lines("install"))

    @patch("restore.installed", return_value={"firefox", "obsidian", "steam", "linux", "custom"})
    @patch("restore.run")
    def test_clean(self, run, packages):
        with patch("builtins.input", return_value="no"):
            app.cleanup(self.home, self.backup)
        run.assert_not_called()
        self.assertTrue(self.old.exists())
        with patch("builtins.input", return_value="да"):
            app.cleanup(self.home, self.backup)
        run.assert_called_once_with("sudo", "pacman", "-R", "--", "obsidian")
        self.assertTrue(self.custom.exists())
        self.assertFalse(self.old.exists())
        self.assertTrue((self.backup / app.APPS / self.old.name).is_file())

    def test_restore(self):
        staged = self.home.parent / "stage"
        target = self.home / ".bashrc"
        target.write_text("local")
        app.stage(staged, self.home)
        app.deploy(staged, self.home, self.backup)
        self.assertEqual((self.backup / ".bashrc").read_text(), "local")
        self.assertIn(str(self.home), (self.home / ".config/hypr/bindings.lua").read_text())
        self.assertTrue(self.custom.exists())
        self.assertTrue((self.home / ".local/bin/arch-melody-spectrum").stat().st_mode & 0o100)
        json.loads((self.home / ".config/omarchy/shell.json").read_text())
        for item in staged.rglob("*"):
            if item.is_file():
                self.assertNotIn(b"@@HOME@@", item.read_bytes())
        app.deploy(staged, self.home, app.backup_path(self.home))

    def test_missing_vulkan(self):
        with patch("restore.run", side_effect=[None, app.sp.CalledProcessError(127, "pacman")]):
            with self.assertRaises(SystemExit):
                app.steam_graphics()

    def test_quick(self):
        for failure in ("", "yay", "pacman", "omarchy-icons-set", "omarchy-install-gaming-gpu-lib32"):
            with self.subTest(failure=failure), tempfile.TemporaryDirectory() as user:
                home = Path(user)
                (home / app.APPS).mkdir(parents=True)
                pkgs = (set(app.lines("install")) - {"firefox", "steam"}) | {"omarchy", "obsidian", "unrelated"}
                calls = []
                def fake(*cmd):
                    calls.append(cmd)
                    if failure and failure in cmd:
                        raise app.sp.CalledProcessError(1, cmd)
                    if cmd[:2] == ("sudo", "pacman"):
                        data = cmd[cmd.index("--")+1:]
                        if "-S" in cmd:
                            pkgs.update(data)
                        else:
                            pkgs.difference_update(data)
                    if cmd[0] == "yay":
                        pkgs.add(cmd[-1])
                with (patch("sys.argv", ["install.sh", "--quick", "--no-music"]), patch("restore.HOME", home),
                      patch("restore.installed", side_effect=lambda: set(pkgs)),
                      patch("restore.run", side_effect=fake), patch("restore.sp.check_output", return_value=""), patch("restore.time.sleep"),
                      patch("restore.os.geteuid", return_value=1000),
                      patch.dict(app.os.environ, HYPRLAND_INSTANCE_SIGNATURE="mock"),
                      patch("restore.shutil.which", return_value=None),
                      patch("restore.THEME", app.ROOT / "README.md"),
                      patch("builtins.input", side_effect=AssertionError("interactive prompt"))):
                    if failure:
                        with self.assertRaises((app.sp.CalledProcessError, SystemExit)):
                            app.main()
                        self.assertNotIn(("systemctl", "reboot"), calls)
                        self.assertIn("obsidian", pkgs)
                    else:
                        app.main()
                        self.assertLess(calls.index(("omarchy-install-gaming-gpu-lib32",)),
                                        calls.index(("pacman", "-T", "vulkan-driver", "lib32-vulkan-driver")))
                        self.assertEqual(calls[-1], ("systemctl", "reboot"))
                        self.assertNotIn("obsidian", pkgs)
                        self.assertTrue({"unrelated", "firefox", "steam"}.issubset(pkgs))

if __name__ == "__main__":
    unittest.main()
