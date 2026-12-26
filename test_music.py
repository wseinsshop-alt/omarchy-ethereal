import base64
import hashlib
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import music
import restore


class Music(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        self.digest = hashlib.sha512(b"package").digest()
        self.manifest = ("path: Yandex_Music_amd64_5.1.0.deb\nsha512: >-\n  "
                         + base64.b64encode(self.digest).decode() + "\n")

    def test_release(self):
        self.assertEqual(music.release(self.manifest), ("Yandex_Music_amd64_5.1.0.deb", self.digest))
        for value in ("", self.manifest.replace("Yandex", "../Yandex"),
                      self.manifest.replace("sha512:", "wrong:")):
            with self.assertRaises(ValueError):
                music.release(value)

    @patch("music.sp.run")
    def test_checksum_before_unpacking(self, run):
        def download(name, dest):
            dest.write_text(self.manifest if name.endswith(".yml") else "damaged")
        with patch("music.executable", return_value=None), patch("music.download", side_effect=download):
            with self.assertRaisesRegex(ValueError, "SHA-512"):
                music.install(self.home)
        run.assert_not_called()
        self.assertFalse((self.home / music.APP).exists())

    @patch("music.download", side_effect=AssertionError("unexpected network"))
    def test_preserve_local_copy_and_create_launcher(self, download):
        app = self.home / music.APP / "yandexmusic"
        app.parent.mkdir(parents=True)
        app.touch(mode=0o755)
        with patch("restore.HOME", self.home), patch("sys.argv", ["install.sh", "--music-only"]):
            restore.main()
        launcher = self.home / restore.APPS / "yandexmusic.desktop"
        self.assertIn(f'Exec="{app}" %U', launcher.read_text())

    def test_no_game_files_and_correct_widgets(self):
        dest = self.home / "staged"
        with patch("music.executable", return_value=None):
            restore.stage(dest, self.home)
        config = restore.json.loads((dest / ".config/omarchy/shell.json").read_text())
        self.assertNotIn("yandexmusic", config["dock"]["pinned"])
        self.assertFalse((dest / restore.APPS / "yandexmusic.desktop").exists())
        self.assertIn("ghostty", (dest / ".config/xdg-terminals.list").read_text())
        for item in config["bar"]["layout"]["right"] + config["bar"]["layout"]["center"]:
            if item["id"].startswith("arch."):
                folder = dest / ".config/omarchy/plugins" / item["id"]
                manifest = restore.json.loads((folder / "manifest.json").read_text())
                self.assertTrue((folder / manifest["entryPoints"]["barWidget"]).is_file())
        for path in dest.rglob("*"):
            self.assertNotIn("steamapps", path.parts)
            if path.suffix == ".desktop":
                self.assertNotIn("steam://rungameid/", path.read_text())
