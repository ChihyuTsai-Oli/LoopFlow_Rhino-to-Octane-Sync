# -*- coding: utf-8 -*-
"""專案記住的材質接口名稱：同一個材質永遠拿到同一個 Octane 接口。"""
from __future__ import annotations

import json
from pathlib import Path
from typing import Dict, Union

from foundation.atomic import atomic_publish_json
from foundation.paths import models_dir
from foundation.result import Result

MATERIAL_NAMES_FILE = "material_names.json"

PathLike = Union[str, Path]


def material_names_path(root: PathLike) -> Path:
    return models_dir(root) / MATERIAL_NAMES_FILE


def load_material_names(root: PathLike) -> Dict[str, str]:
    """來源鍵 → 接口名稱。沒有檔案或讀不懂就回空的，等於重新編一次。"""
    try:
        data = json.loads(material_names_path(root).read_text(encoding="utf-8"))
        names = data["names"]
        return {
            key: prim
            for key, prim in names.items()
            if isinstance(prim, str) and prim.startswith("material_")
        }
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        return {}


def save_material_names(root: PathLike, names: Dict[str, str]) -> Result:
    if names == load_material_names(root):
        return Result.success(stage="material_names")
    return atomic_publish_json(
        material_names_path(root),
        {"schema_version": 1, "product": "loopflow_R2O", "names": dict(sorted(names.items()))},
    )
