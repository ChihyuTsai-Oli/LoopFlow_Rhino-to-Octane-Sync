# -*- coding: utf-8 -*-
"""ROReMaterials：依圖層路徑重新命名材質。只改名稱，外觀不變；不碰 Octane。"""
from __future__ import annotations

from typing import Dict, List, Optional, Sequence, Set, Tuple

from foundation.log import append_log
from foundation.material_names import load_material_names, save_material_names
from foundation.material_rename import (
    CONFLICT,
    NEXUS_REF_PREFIX,
    LayerInfo,
    RenamePlan,
    add_octane_inputs,
    log_text,
    plan_renames,
    report_text,
    rows_to_report,
    selectable_layers,
)
from foundation.paths import (
    config_root_for_document,
    ensure_config_layout,
    materials_log_path,
    require_saved_document_path,
)
from foundation.result import Result

TITLE = "ROReMaterials"
_STICKY_LAST_LAYERS = "R2O2_LAST_RENAME_LAYERS"
_EMPTY_ID = "00000000-0000-0000-0000-000000000000"


# ── 讀取文件 ────────────────────────────────────────────────────────


def _material_id(doc, index: int) -> str:
    """
    材質的身分。同一個材質給兩個圖層用時，材質表會有兩筆，只有 RenderMaterialInstanceId 相同。
    舊式材質沒有這個編號，改用材質表的位置。
    """
    if index < 0:
        return ""
    material = doc.Materials[index]
    if material is None or material.IsDeleted:
        return ""
    render_id = str(material.RenderMaterialInstanceId)
    return "index:{}".format(index) if render_id == _EMPTY_ID else render_id


def _all_objects(doc) -> List:
    """文件裡的物件（含隱藏與鎖定），加上圖塊定義裡的零件。"""
    import Rhino  # type: ignore

    settings = Rhino.DocObjects.ObjectEnumeratorSettings()
    settings.IncludeDeletedObjects = False
    settings.IncludeGrips = False
    settings.HiddenObjects = True
    settings.LockedObjects = True
    found = list(doc.Objects.GetObjectList(settings))
    for definition in doc.InstanceDefinitions:
        if definition is not None and not definition.IsDeleted:
            found.extend(definition.GetObjects() or [])
    return [item for item in found if item is not None]


def read_document(doc) -> Tuple[List[LayerInfo], Dict[str, str], Set[str]]:
    """圖層、材質編號 → 名稱、物件直接指定的材質編號。不改文件。"""
    import Rhino  # type: ignore

    materials: Dict[str, str] = {}
    for content in doc.RenderMaterials:
        materials[str(content.Id)] = str(content.Name or "")
    for material in doc.Materials:
        if material is not None and not material.IsDeleted:
            materials[_material_id(doc, material.Index)] = str(material.Name or "")

    from_object = Rhino.DocObjects.ObjectMaterialSource.MaterialFromObject
    occupied: Set[int] = set()
    object_users: Set[str] = set()
    for item in _all_objects(doc):
        attributes = item.Attributes
        if not str(attributes.Name or "").startswith(NEXUS_REF_PREFIX):
            occupied.add(int(attributes.LayerIndex))
        if attributes.MaterialSource == from_object:
            object_users.add(_material_id(doc, int(attributes.MaterialIndex)))
    object_users.discard("")

    layers = [
        LayerInfo(
            path=str(layer.FullPath),
            material=_material_id(doc, int(layer.RenderMaterialIndex)),
            has_objects=int(layer.Index) in occupied,
            reference=bool(layer.IsReference),
        )
        for layer in doc.Layers
        if layer is not None and not layer.IsDeleted
    ]
    return layers, materials, object_users


# ── 套用 ────────────────────────────────────────────────────────────


def _layer(doc, path: str):
    index = doc.Layers.FindByFullPath(path, -1)
    if index < 0:
        raise RuntimeError("Layer not found: {}".format(path))
    return doc.Layers[index]


def _set_name(doc, material: str, name: str) -> None:
    if material.startswith("index:"):
        index = int(material[len("index:"):])
        item = doc.Materials[index]
        item.Name = name
        if not doc.Materials.Modify(item, index, True):
            raise RuntimeError("Could not rename a material to {}".format(name))
        return
    from Rhino.Render import RenderContent  # type: ignore

    for content in doc.RenderMaterials:
        if str(content.Id) == material:
            content.BeginChange(RenderContent.ChangeContexts.Program)
            try:
                content.Name = name
            finally:
                content.EndChange()
            return
    raise RuntimeError("Material not found for {}".format(name))


def _assign_like(doc, path: str, like: str) -> None:
    """讓圖層使用和另一個圖層相同的材質。"""
    source = _layer(doc, like)
    target = _layer(doc, path)
    if _material_id(doc, int(source.RenderMaterialIndex)).startswith("index:"):
        target.RenderMaterialIndex = source.RenderMaterialIndex
    else:
        target.RenderMaterial = source.RenderMaterial


def _assign_material(doc, path: str, material: str) -> None:
    layer = _layer(doc, path)
    if material.startswith("index:"):
        layer.RenderMaterialIndex = int(material[len("index:"):])
        return
    for content in doc.RenderMaterials:
        if str(content.Id) == material:
            layer.RenderMaterial = content
            return
    raise RuntimeError("Material not found for layer {}".format(path))


def _apply(doc, plan: RenamePlan) -> None:
    """
    先複製與建立，最後才統一設定名稱：新增同名材質時 Rhino 會自動加上「(1)」，
    之後再改名則照給的名稱。
    """
    import Rhino  # type: ignore
    from Rhino.Render import RenderMaterial  # type: ignore

    added: List[Tuple[str, str]] = []
    for name, _source, paths in plan.copies:
        first = _layer(doc, paths[0])
        if _material_id(doc, int(first.RenderMaterialIndex)).startswith("index:"):
            duplicate = Rhino.DocObjects.Material(doc.Materials[first.RenderMaterialIndex])
            index = doc.Materials.Add(duplicate)
            if index < 0:
                raise RuntimeError("Could not copy the material of {}".format(paths[0]))
            first.RenderMaterialIndex = index
        else:
            duplicate = first.RenderMaterial.MakeCopy()
            if not doc.RenderMaterials.Add(duplicate):
                raise RuntimeError("Could not copy the material of {}".format(paths[0]))
            first.RenderMaterial = duplicate
        for path in paths[1:]:
            _assign_like(doc, path, paths[0])
        added.append((paths[0], name))
    for name, paths in plan.creates:
        first = _layer(doc, paths[0])
        plain = Rhino.DocObjects.Material()
        plain.Name = name
        plain.DiffuseColor = first.Color
        content = RenderMaterial.CreateBasicMaterial(plain, doc)
        if not doc.RenderMaterials.Add(content):
            raise RuntimeError("Could not create a material for {}".format(paths[0]))
        first.RenderMaterial = content
        for path in paths[1:]:
            _assign_like(doc, path, paths[0])
        added.append((paths[0], name))
    for path, material in plan.assigns:
        _assign_material(doc, path, material)
    for material, name in plan.retired + plan.renames:
        _set_name(doc, material, name)
    for path, name in added:
        _set_name(doc, _material_id(doc, int(_layer(doc, path).RenderMaterialIndex)), name)


def _check(doc, plan: RenamePlan) -> List[str]:
    """套用後重新讀取，回傳名稱和計畫不同的圖層。"""
    wrong = []
    for row in plan.rows:
        index = int(_layer(doc, row["layer"]).RenderMaterialIndex)
        name = str(doc.Materials[index].Name or "") if index >= 0 else ""
        if name != row["new_material"]:
            wrong.append(row["layer"])
    return wrong


# ── 指令 ────────────────────────────────────────────────────────────


def _summary(rows: Sequence[dict], reported: Sequence[dict]) -> str:
    skipped = sum(row["result"] == CONFLICT for row in reported)
    text = "{} material name(s) updated, {} already correct".format(
        len(reported) - skipped, len(rows) - len(reported)
    )
    return text + (", {} not changed".format(skipped) if skipped else "") + "."


def rename_materials_once(layers: Sequence[str], *, apply: bool = True) -> Result:
    """
    依勾選的圖層改名，不開視窗。apply=False 只算清單，什麼都不寫。

    data：changes（名稱有變或沒處理的圖層）、log（有寫入時）。
    """
    import scriptcontext as sc  # type: ignore

    doc = sc.doc
    saved = require_saved_document_path(getattr(doc, "Path", None) if doc else None)
    if not saved.ok:
        return saved
    root = config_root_for_document(saved.data)
    infos, materials, object_users = read_document(doc)
    plan = plan_renames(infos, materials, object_users, layers)
    if not plan.rows:
        return Result.blocked("The selected layers have no materials to rename.", stage="rename")
    names = load_material_names(root)
    add_octane_inputs(plan.rows, names)
    reported = rows_to_report(plan.rows)
    message = _summary(plan.rows, reported)
    data = {"changes": reported}
    if not apply or not reported:
        return Result.success(message, stage="rename", data=data)

    if plan.writes:
        undo = doc.BeginUndoRecord(TITLE)  # 在指令裡執行時回傳 0，由指令自己的紀錄涵蓋
        problem = None
        try:
            _apply(doc, plan)
            wrong = _check(doc, plan)
            if wrong:
                problem = "these layers did not get the expected name: " + ", ".join(wrong[:10])
        except Exception as exc:
            problem = str(exc)
        finally:
            if undo:
                doc.EndUndoRecord(undo)
            doc.Views.Redraw()
        if problem:
            append_log(root, "ReMaterials: fail ({})".format(problem), level="ERROR")
            return Result.fail(
                "Renaming stopped: {}. Use Undo to go back.".format(problem), stage="rename"
            )

    # 文件已經改好；紀錄寫不進去時要說，但不算失敗
    log = materials_log_path(root)
    try:
        ensure_config_layout(root)
        with open(log, "a", encoding="utf-8", newline="\n") as handle:
            handle.write(log_text(reported, layers))
        data["log"] = str(log)
    except OSError as exc:
        message += " Could not write r2o_materials.log: {}".format(exc)
    if plan.writes and not save_material_names(root, names).ok:
        message += " Could not write material_names.json."
    append_log(root, "ReMaterials: success ({})".format(message))
    return Result.success(message, stage="rename", data=data)


def run_re_materials() -> Result:
    """人用的流程：勾選圖層 → 改名 → 有變動才顯示清單。"""
    import scriptcontext as sc  # type: ignore

    from rhino.ui.layer_picker import check_layer_paths, show_text_report

    saved = require_saved_document_path(getattr(sc.doc, "Path", None) if sc.doc else None)
    if not saved.ok:
        return saved
    options = selectable_layers(read_document(sc.doc)[0])
    if not options:
        return Result.blocked("There are no layers to choose from.", stage="rename")
    chosen: Optional[List[str]] = check_layer_paths(
        options,
        checked=sc.sticky.get(_STICKY_LAST_LAYERS) or (),
        title=TITLE,
        message="Select the parent layers. All sublayers are included.",
    )
    if chosen is None:
        return Result.cancel()
    if not chosen:
        return Result.cancel("No layer was selected.")
    sc.sticky[_STICKY_LAST_LAYERS] = chosen
    result = rename_materials_once(chosen)
    if result.ok and result.data["changes"]:
        show_text_report(
            title=TITLE,
            message=result.message
            + "\nOctane material inputs follow these names. After the next model update, "
            "reconnect the inputs that changed.",
            text=report_text(result.data["changes"]),
            open_path=result.data.get("log"),
        )
    return result
