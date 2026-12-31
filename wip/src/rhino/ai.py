# -*- coding: utf-8 -*-
"""R2O 給 AI 用的入口。不開視窗：缺答案時不寫入，改回傳問題與選項。

使用方式寫在 `AI_GUIDE_TW.md`／`AI_GUIDE.md`，也可用 guide() 取得全文。
人用的指令（ROModels 等）不經過這裡。Octane 端的操作是 lua 資料夾裡的腳本。
"""
from __future__ import annotations

import contextlib
from collections import Counter
from dataclasses import replace
from pathlib import Path
from typing import List, Optional

from foundation import ai_core
from foundation.ai_core import Command, NeedsInput, question
from foundation.health import file_stamp
from foundation.paths import (
    camera_path,
    config_root_for_document,
    latest_objects_path,
    models_path,
    point_path,
    waiting_path_for,
)
from foundation.pointer import read_current_project_pointer
from foundation.result import Result
from foundation.user_assets import documents_lua_dir, find_templates, installed_version

PRODUCT = "LoopFlow R2O"
HELP_TOPICS = {"overview": "USER_GUIDE", "commands": "COMMANDS"}
_SRC = Path(__file__).resolve().parents[1]


# ── 指令 ────────────────────────────────────────────────────────────


def _kinds() -> dict:
    """答案用的類別名稱 → (預設勾選, 內部類別)。與 ROModels 視窗同一份清單。"""
    from rhino.commands.models import _TYPE_ROWS

    names = ("point", "curve", "surface", "mesh", "subd", "extrusion", "block", "other")
    return {name: (row[1], row[2]) for name, row in zip(names, _TYPE_ROWS)}


def _layer_options(doc, exclude_token: str) -> List[dict]:
    """有物件的圖層（含子圖層的數量），上層在前。"""
    from rhino.commands.models import _all_layer_paths

    own = Counter(
        doc.Layers[item.Attributes.LayerIndex].FullPath for item in doc.Objects if not item.IsDeleted
    )
    options = []
    for path in sorted(_all_layer_paths(doc), key=lambda item: (item.count("::"), item)):
        if exclude_token and exclude_token in path:
            continue
        total = sum(
            n
            for name, n in own.items()
            if (name == path or name.startswith(path + "::"))
            and not (exclude_token and exclude_token in name)
        )
        if total:
            options.append({"value": path, "objects": total})
    return options


def _models(layer=None, exclude_token=None, kinds=None) -> Result:
    import scriptcontext as sc  # type: ignore

    from rhino.commands import models

    target = models._resolve_publish_target()
    if not target.ok:
        return target
    token = models.DEFAULT_LAYER_EXCLUDE_TOKEN if exclude_token is None else str(exclude_token)
    if not layer or str(layer) not in models._all_layer_paths(sc.doc):
        raise NeedsInput(
            question(
                "layer",
                "Which layer should be exported? Its sublayers are included."
                if not layer
                else "There is no layer named '{}'. Which layer should be exported?".format(layer),
                _layer_options(sc.doc, token),
                models._sticky().get(models._STICKY_LAST_LAYER),
            )
        )
    table = _kinds()
    chosen = [name for name, row in table.items() if row[0]] if kinds is None else kinds
    chosen = [chosen] if isinstance(chosen, str) else list(chosen)
    if not chosen or any(name not in table for name in chosen):
        raise NeedsInput(
            question(
                "kinds",
                "Which object kinds should be exported?",
                [{"value": name, "default": row[0]} for name, row in table.items()],
            )
        )
    return models.publish_models_once(
        layer=str(layer),
        include_kinds=set().union(*(table[name][1] for name in chosen)),
        exclude_token=token,
        interactive=False,
    )


def _objects(objects=None) -> Result:
    import rhinoscriptsyntax as rs  # type: ignore

    from rhino.commands.objects import _selected_ids, publish_objects_once

    ids = _selected_ids() if objects is None else objects
    ids = [ids] if isinstance(ids, str) else [str(item) for item in ids]
    if not ids:
        raise NeedsInput(
            question("objects", "Nothing is selected. Which object IDs should be exported?")
        )
    missing = [item for item in ids if not _exists(item)]
    if missing:
        return Result.fail("Object not found: {}".format(", ".join(missing[:10])))
    return publish_objects_once(
        interactive=False, object_ids=[rs.coerceguid(item) for item in ids]
    )


def _re_materials(layers=None, apply=None) -> Result:
    import scriptcontext as sc  # type: ignore

    from foundation.material_rename import CONFLICT, layers_to_rename, selectable_layers
    from rhino.commands.re_materials import read_document, rename_materials_once

    chosen = [layers] if isinstance(layers, str) else [str(item) for item in layers or ()]
    infos = read_document(sc.doc)[0]
    known = {info.path for info in infos}
    unusable = [path for path in chosen if path not in known]
    if not chosen or unusable or not layers_to_rename(infos, chosen):
        raise NeedsInput(
            question(
                "layers",
                "There is no layer named {}. Which layers should be renamed?".format(
                    ", ".join("'{}'".format(path) for path in unusable[:10])
                )
                if unusable
                else "Which parent layers should be processed? All sublayers are included.",
                selectable_layers(infos),
            )
        )
    preview = rename_materials_once(chosen, apply=False)
    if not preview.ok or all(row["result"] == CONFLICT for row in preview.data["changes"]):
        return preview  # 沒有可以改的，不必問
    if apply is not True:
        asked = question(
            "apply",
            preview.message.replace("updated", "to update")
            + " Changed Octane inputs must be reconnected after the next model update. Apply?",
            [{"value": True, "label": "apply"}],
        )
        asked.update(_shorten(preview.data))
        raise NeedsInput(asked)
    result = rename_materials_once(chosen)
    return replace(result, data=_shorten(result.data)) if result.ok else result


def _shorten(data: dict) -> dict:
    """清單太長時只回前面一段；完整內容在 r2o_materials.log。"""
    changes = data["changes"]
    short = dict(data, changes=changes[: ai_core.MAX_ITEMS])
    if len(changes) > ai_core.MAX_ITEMS:
        short["changes_total"] = len(changes)
    return short


def _exists(object_id: str) -> bool:
    import rhinoscriptsyntax as rs  # type: ignore

    try:
        return bool(rs.IsObject(object_id))
    except Exception:
        return False


def _point(allow_empty=None) -> Result:
    from rhino.commands.point import capture_point_items, publish_points_once

    captured = capture_point_items()
    if captured.ok and not captured.data["items"] and allow_empty is not True:
        raise NeedsInput(
            question(
                "allow_empty",
                "No points or blocks were found on sublayers of R2O. If this is sent, "
                "R2O_Point.lua deletes every Scatter in Octane. Send it anyway?",
                [{"value": True, "label": "send"}],
            )
        )
    return publish_points_once()


def _camera_push() -> Result:
    from rhino.commands.camera import publish_camera_once

    return publish_camera_once()


def _camera(auto=None) -> Result:
    from rhino.commands.camera import camera_auto_off, camera_auto_on

    if not isinstance(auto, bool):
        raise NeedsInput(
            question(
                "auto",
                "Start or stop sending the camera automatically?",
                [{"value": True, "label": "start"}, {"value": False, "label": "stop"}],
            )
        )
    return camera_auto_on() if auto else camera_auto_off()


COMMANDS = (
    Command(
        "ROModels",
        "Export the main model from one layer to R2O.usdz. "
        "If the reply is 'waiting', run R2O_Update_Model.lua in Octane.",
        _models,
        {
            "layer": "Full layer path. Sublayers are included.",
            "exclude_token": "Layers whose path contains this text are skipped. Default: //",
            "kinds": "List of point, curve, surface, mesh, subd, extrusion, block, other. "
            "Default: all except point and curve.",
        },
    ),
    Command(
        "ROObjects",
        "Export selected objects to a new USDZ. Load it in Octane by hand.",
        _objects,
        {"objects": "List of object IDs. Default: the current selection."},
    ),
    Command(
        "ROReMaterials",
        "Rename layer materials after their layer path. Appearance stays the same. "
        "Without 'apply' it only returns the list of changes.",
        _re_materials,
        {
            "layers": "List of full layer paths. All sublayers are included.",
            "apply": "True renames. Ask the user first.",
        },
    ),
    Command(
        "ROPoint",
        "Send all points and blocks on sublayers of R2O. In Octane, run R2O_Point.lua.",
        _point,
        {"allow_empty": "True sends even when there is nothing, which clears the Scatters."},
    ),
    Command(
        "ROCameraPush",
        "Send the active perspective view once. In Octane, run R2O_Camera.lua.",
        _camera_push,
    ),
    Command(
        "ROCamera",
        "Start or stop sending the active view while it changes.",
        _camera,
        {"auto": "True starts, False stops."},
    ),
)


# ── 對外入口 ────────────────────────────────────────────────────────


@contextlib.contextmanager
def _document(doc):
    """讓內部的 scriptcontext 指到這份文件，結束後還原。"""
    import scriptcontext as sc  # type: ignore

    previous = sc.doc
    if doc is not None:
        sc.doc = doc
    try:
        yield sc.doc
    finally:
        sc.doc = previous


def prepare() -> None:
    """把說明與 Octane 腳本放到「文件」資料夾。不開資料夾；失敗不影響操作。"""
    try:
        from foundation.user_assets import sync_user_assets

        sync_user_assets(src_root=_SRC, open_folder=False)
    except Exception:
        pass


def run(command: str, doc=None, **given) -> dict:
    """執行一個指令。doc 傳入目前文件；其餘具名參數是答案。"""
    with _document(doc):
        return ai_core.execute(COMMANDS, command, given)


def commands() -> dict:
    """指令、用途與可接受的答案。"""
    return ai_core.describe(COMMANDS)


def status(doc=None) -> dict:
    """只讀：版本、文件、交換檔時間、圖層、構件與需要處理的事。"""
    with _document(doc) as current:
        return _status(current)


def _point_types() -> List[dict]:
    """R2O 子圖層的構件：數量、Octane 的 Scatter 名稱與要準備的 USD 檔名。"""
    from foundation.usdz_postprocess import usd_xform_name
    from rhino.commands.point import capture_point_items

    captured = capture_point_items()
    if not captured.ok:
        return []
    counts = Counter(item["type_id"] for item in captured.data["items"])
    return [
        {
            "layer": layer,
            "count": count,
            "scatter": "R2O_Point_" + layer.replace("::", "__"),
            "usd": usd_xform_name(layer.split("::")[-1]) + ".usdz",
        }
        for layer, count in sorted(counts.items())
    ]


def _status(doc) -> dict:
    import Rhino  # type: ignore

    from rhino.commands.camera import camera_is_auto_on
    from rhino.commands.models import DEFAULT_LAYER_EXCLUDE_TOKEN
    from rhino.commands.objects import _selected_ids

    path = str(getattr(doc, "Path", None) or "")
    report = {
        "product": PRODUCT,
        "version": installed_version(_SRC),
        "rhino": str(Rhino.RhinoApp.Version),
        "document": path,
        "unsaved_changes": bool(doc.Modified),
        "units": str(doc.ModelUnitSystem),
        "layers": _layer_options(doc, DEFAULT_LAYER_EXCLUDE_TOKEN)[: ai_core.MAX_ITEMS],
        "point_types": _point_types()[: ai_core.MAX_ITEMS],
        "selected_objects": len(_selected_ids()),
        "camera_auto": camera_is_auto_on(),
        "octane_scripts": str(documents_lua_dir()),
        "issues": [],
    }
    if not path:
        report["issues"].append("Save the Rhino file first. Nothing can be exported yet.")
        return report
    root = config_root_for_document(path)
    latest = latest_objects_path(root)
    waiting = waiting_path_for(models_path(root))
    report["work_folder"] = str(Path(path).parent)
    report["config_root"] = str(root)
    report["files"] = {
        "models": _file(models_path(root)),
        "models_waiting": _file(waiting),
        "objects": _file(latest) if latest else None,
        "point": _file(point_path(root)),
        "camera": _file(camera_path(root)),
    }
    if waiting.is_file():
        report["issues"].append("A new model is waiting. Run R2O_Update_Model.lua in Octane.")
    if any(ord(char) > 127 for char in path):
        report["issues"].append(
            "The path has non-English characters. OctaneRender 2027.1 cannot load a USDZ from it."
        )
    pointer = read_current_project_pointer()
    if pointer.ok:
        current = str(pointer.data["config_root"])
        report["last_project_sent"] = current
        if Path(current) != Path(root):
            report["issues"].append(
                "The last project sent to Octane is a different one. "
                "Keep the .ocs next to this .3dm, or send again before running Octane scripts."
            )
    return report


def _file(path) -> Optional[dict]:
    return {"path": str(path), "updated": file_stamp(path)} if Path(path).is_file() else None


def guide(topic: Optional[str] = None, language: str = "zh-TW") -> str:
    """說明全文。不給 topic 是 AI 操作說明；topic 見 HELP_TOPICS。"""
    if topic is None:
        stem = "AI_GUIDE"
        names = ai_core.language_names("AI_GUIDE_TW.md", "AI_GUIDE.md", language)
    elif topic in HELP_TOPICS:
        stem = HELP_TOPICS[topic]
        names = ai_core.language_names(stem + "_zh-TW.md", stem + ".md", language)
    else:
        return "Unknown topic '{}'. Available: {}".format(topic, ", ".join(HELP_TOPICS))
    templates = find_templates(_SRC)
    folders = [templates, templates / "help"] if templates else []
    # 開發時直接讀 repo
    folders += [_SRC.parent / "docs" / "ai", _SRC.parent.parent / "docs"]
    path = ai_core.find_guide(names, folders)
    return path.read_text(encoding="utf-8") if path else "Guide not found: {}".format(stem)


# ── AI 用命令列執行指令時 ───────────────────────────────────────────


def called_by_ai() -> bool:
    """MCP 的 run_command 會先打開命令列擷取；人按按鈕或打指令時不會開。"""
    try:
        import Rhino  # type: ignore

        return Rhino.RhinoApp.CommandWindowCaptureEnabled is True
    except Exception:
        return False


def command_line_notice(command: str) -> str:
    """指令會開視窗，AI 無法回答；改給取得說明的程式碼。"""
    return (
        "{0} was not run. It opens windows that an AI cannot answer.\n"
        "Run this Python 3 code in Rhino to read the instructions, then use ai.run:\n\n"
        "import runpy\n"
        "ai = runpy.run_path({1!r})[\"ai\"]\n"
        "print(ai.guide())  # English: ai.guide(language=\"en\")"
    ).format(command, str(_SRC / "rhino" / "ai_connect.py"))
