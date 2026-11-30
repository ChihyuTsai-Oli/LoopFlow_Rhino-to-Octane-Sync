# -*- coding: utf-8 -*-
"""ROModels 換檔前把舊的 R2O.usdz 留在同一層。Objects 檔不在這條。"""
from __future__ import annotations

import os
import sys
import tempfile
import unittest
from datetime import datetime
from pathlib import Path

SRC = Path(__file__).resolve().parents[1] / "src"
if str(SRC) not in sys.path:
    sys.path.insert(0, str(SRC))

from foundation.model_history import publish_keeping_previous
from foundation.paths import MODELS_LOG_FILE_NAME, models_log_path


def _ok(_path: Path):
    return None


class ModelHistoryTests(unittest.TestCase):
    def test_first_export_has_no_backup(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            final = root / "models" / "R2O.usdz"
            pending = root / "models" / "R2O_pending.usdz"
            pending.parent.mkdir()
            pending.write_bytes(b"new")
            result = publish_keeping_previous(
                final,
                pending=pending,
                validate=_ok,
                history_log=models_log_path(root),
                now=datetime(2026, 8, 29, 20, 1, 5),
            )
            self.assertTrue(result.ok)
            self.assertEqual(final.read_bytes(), b"new")
            self.assertEqual(list(final.parent.glob("R2O_*.usdz")), [])
            self.assertEqual(
                (root / MODELS_LOG_FILE_NAME).read_text(encoding="utf-8"),
                "260829_200105  R2O.usdz\n",
            )

    def test_second_export_keeps_old_bytes(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            folder = root / "models"
            folder.mkdir()
            objects = folder / "R2O_Objects_260829_200105.usdz"
            objects.write_bytes(b"objects")
            final = folder / "R2O.usdz"
            final.write_bytes(b"old")
            log = models_log_path(root)
            log.write_text("260829_200105  R2O.usdz\n", encoding="utf-8")
            pending = folder / "R2O_pending.usdz"
            pending.write_bytes(b"new")
            result = publish_keeping_previous(
                final,
                pending=pending,
                validate=_ok,
                history_log=log,
                now=datetime(2026, 8, 30, 9, 11, 22),
            )
            kept = folder / "R2O_260829_200105.usdz"
            self.assertTrue(result.ok, result.message)
            self.assertEqual(kept.read_bytes(), b"old")
            self.assertEqual(final.read_bytes(), b"new")
            self.assertEqual(objects.read_bytes(), b"objects")
            self.assertEqual(
                log.read_text(encoding="utf-8"),
                "260829_200105  R2O_260829_200105.usdz\n"
                "260830_091122  R2O.usdz\n",
            )

    def test_legacy_file_uses_mtime_once(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            folder = root / "models"
            folder.mkdir()
            final = folder / "R2O.usdz"
            final.write_bytes(b"legacy")
            when = datetime(2026, 8, 29, 20, 1, 5)
            os.utime(final, (when.timestamp(), when.timestamp()))
            pending = folder / "R2O_pending.usdz"
            pending.write_bytes(b"new")
            log = models_log_path(root)
            result = publish_keeping_previous(
                final,
                pending=pending,
                validate=_ok,
                history_log=log,
                now=datetime(2026, 8, 30, 9, 11, 22),
            )
            kept = folder / "R2O_260829_200105.usdz"
            self.assertTrue(result.ok, result.message)
            self.assertEqual(kept.read_bytes(), b"legacy")
            self.assertEqual(final.read_bytes(), b"new")

    def test_name_collision_adds_suffix(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            folder = root / "models"
            folder.mkdir()
            (folder / "R2O_260829_200105.usdz").write_bytes(b"earlier")
            final = folder / "R2O.usdz"
            final.write_bytes(b"old")
            log = models_log_path(root)
            log.write_text("260829_200105  R2O.usdz\n", encoding="utf-8")
            pending = folder / "R2O_pending.usdz"
            pending.write_bytes(b"new")
            result = publish_keeping_previous(
                final,
                pending=pending,
                validate=_ok,
                history_log=log,
                now=datetime(2026, 8, 30, 9, 11, 22),
            )
            kept = folder / "R2O_260829_200105_2.usdz"
            self.assertTrue(result.ok, result.message)
            self.assertEqual((folder / "R2O_260829_200105.usdz").read_bytes(), b"earlier")
            self.assertEqual(kept.read_bytes(), b"old")

    def test_failed_replace_restores_old_file_and_skips_log(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            folder = root / "models"
            folder.mkdir()
            final = folder / "R2O.usdz"
            final.write_bytes(b"old")
            log = models_log_path(root)
            log.write_text("260829_200105  R2O.usdz\n", encoding="utf-8")
            pending = folder / "R2O_pending.usdz"
            pending.write_bytes(b"new")

            def locked(_pending, _final):
                return OSError("locked")

            result = publish_keeping_previous(
                final,
                pending=pending,
                validate=_ok,
                history_log=log,
                now=datetime(2026, 8, 30, 9, 11, 22),
                replace_fn=locked,
            )
            self.assertFalse(result.ok)
            self.assertEqual(final.read_bytes(), b"old")
            self.assertEqual(pending.read_bytes(), b"new")
            self.assertFalse((folder / "R2O_260829_200105.usdz").exists())
            self.assertEqual(log.read_text(encoding="utf-8"), "260829_200105  R2O.usdz\n")

    def test_invalid_pending_does_not_rename(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            folder = root / "models"
            folder.mkdir()
            final = folder / "R2O.usdz"
            final.write_bytes(b"old")
            pending = folder / "R2O_pending.usdz"
            pending.write_bytes(b"bad")
            log = models_log_path(root)
            result = publish_keeping_previous(
                final,
                pending=pending,
                validate=lambda _path: "not a usdz",
                history_log=log,
                now=datetime(2026, 8, 30, 9, 11, 22),
            )
            self.assertFalse(result.ok)
            self.assertEqual(final.read_bytes(), b"old")
            self.assertFalse(pending.exists())
            self.assertFalse(log.exists())


if __name__ == "__main__":
    unittest.main()
