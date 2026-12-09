# -*- coding: utf-8 -*-
"""ROPoint 再次發布時把舊的 point.json 留在 live/。相機與模型檔不在這條。"""
from __future__ import annotations

import sys
import tempfile
import unittest
from datetime import datetime
from pathlib import Path

SRC = Path(__file__).resolve().parents[1] / "src"
if str(SRC) not in sys.path:
    sys.path.insert(0, str(SRC))

from foundation.model_history import publish_keeping_previous
from foundation.paths import POINT_LOG_FILE_NAME, point_log_path


def _ok(_path: Path):
    return None


class PointHistoryTests(unittest.TestCase):
    def test_first_export_has_no_backup(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            live = root / "live"
            live.mkdir()
            final = live / "point.json"
            pending = live / "point_pending.json"
            pending.write_bytes(b"new")
            result = publish_keeping_previous(
                final,
                pending=pending,
                validate=_ok,
                history_log=point_log_path(root),
                now=datetime(2026, 8, 29, 20, 1, 5),
            )
            self.assertTrue(result.ok, result.message)
            self.assertEqual(final.read_bytes(), b"new")
            self.assertEqual(list(live.glob("point_*.json")), [])
            self.assertEqual(
                (root / POINT_LOG_FILE_NAME).read_text(encoding="utf-8"),
                "260829_200105  point.json\n",
            )

    def test_second_export_keeps_old_bytes_and_leaves_other_channels(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            live = root / "live"
            models = root / "models"
            live.mkdir()
            models.mkdir()
            camera = live / "camera.json"
            camera.write_bytes(b"camera")
            usdz = models / "R2O.usdz"
            usdz.write_bytes(b"model")
            final = live / "point.json"
            final.write_bytes(b"old")
            log = point_log_path(root)
            log.write_text("260829_200105  point.json\n", encoding="utf-8")
            pending = live / "point_pending.json"
            pending.write_bytes(b"new")
            result = publish_keeping_previous(
                final,
                pending=pending,
                validate=_ok,
                history_log=log,
                now=datetime(2026, 8, 30, 9, 11, 22),
            )
            kept = live / "point_260829_200105.json"
            self.assertTrue(result.ok, result.message)
            self.assertEqual(kept.read_bytes(), b"old")
            self.assertEqual(final.read_bytes(), b"new")
            self.assertEqual(camera.read_bytes(), b"camera")
            self.assertEqual(usdz.read_bytes(), b"model")
            self.assertEqual(result.data["backup"], str(kept))
            self.assertEqual(
                log.read_text(encoding="utf-8"),
                "260829_200105  point_260829_200105.json\n"
                "260830_091122  point.json\n",
            )

    def test_invalid_pending_does_not_rename(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            live = root / "live"
            live.mkdir()
            final = live / "point.json"
            final.write_bytes(b"old")
            pending = live / "point_pending.json"
            pending.write_bytes(b"bad")
            log = point_log_path(root)
            result = publish_keeping_previous(
                final,
                pending=pending,
                validate=lambda _path: "not point json",
                history_log=log,
                now=datetime(2026, 8, 30, 9, 11, 22),
            )
            self.assertFalse(result.ok)
            self.assertEqual(final.read_bytes(), b"old")
            self.assertFalse(pending.exists())
            self.assertFalse(log.exists())
            self.assertEqual(list(live.glob("point_*.json")), [])


if __name__ == "__main__":
    unittest.main()
