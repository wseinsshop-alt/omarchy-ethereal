import os
import runpy
import subprocess as sp
import unittest
from unittest.mock import patch

from restore import ROOT, lines


class RegionCapture(unittest.TestCase):
    script = ROOT / "home/.local/bin/copy-screen-region"

    def setUp(self):
        self.capture = runpy.run_path(str(self.script))["main"]

    def test_shortcut(self):
        bindings = (ROOT / "home/.config/hypr/bindings.lua").read_text()
        hotkey = [line for line in bindings.splitlines() if '"SUPER + SHIFT + S"' in line]
        self.assertEqual(len(hotkey), 1)
        self.assertIn('@@HOME@@/.local/bin/copy-screen-region', hotkey[0])
        self.assertTrue(os.access(self.script, os.X_OK))
        self.assertTrue({"grim", "slurp", "wl-clipboard"} <= set(lines("install")))

    @patch("subprocess.check_output")
    @patch("subprocess.run")
    def test_copy_only(self, run, grab):
        run.return_value = sp.CompletedProcess([], 0, "-800,22 800x600\n", "")
        grab.return_value = b"\x89PNG\r\n\x1a\nimage"
        self.assertEqual(self.capture(), 0)
        grab.assert_called_once_with(["grim", "-g", "-800,22 800x600", "-"])
        self.assertEqual(run.call_count, 2)
        run.assert_called_with(["wl-copy", "--sensitive", "--type", "image/png"],
                               input=grab.return_value, check=True)

    @patch("subprocess.check_output")
    @patch("subprocess.run")
    def test_cancel_or_empty_selection(self, run, grab):
        for result in (sp.CompletedProcess([], 1, "", "selection cancelled\n"),
                       sp.CompletedProcess([], 0, "0,0 0x0", "")):
            run.reset_mock()
            run.return_value = result
            self.assertEqual(self.capture(), 0)
            run.assert_called_once()
            grab.assert_not_called()

    @patch("subprocess.check_output", return_value=b"")
    @patch("subprocess.run", return_value=sp.CompletedProcess([], 0, "0,0 16x16", ""))
    def test_failed_grab_preserves_clipboard(self, run, grab):
        with self.assertRaises(ValueError):
            self.capture()
        run.assert_called_once()

    @patch("fcntl.flock", side_effect=BlockingIOError)
    @patch("subprocess.run")
    def test_repeat(self, run, lock):
        self.assertEqual(self.capture(), 0)
        run.assert_not_called()
