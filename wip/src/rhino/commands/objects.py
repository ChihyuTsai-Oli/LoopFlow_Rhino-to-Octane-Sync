# -*- coding: utf-8 -*-
"""Rhino 選取組件通道：目前選取 → models/R2O_Objects_時戳.usdz。"""
from __future__ import annotations

from typing import List, Optional, Sequence

from foundation.atomic import atomic_publish_from_pending
from foundation.log import append_log
from foundation.material_names import load_material_names, save_material_names
from foundation.paths import (
    config_root_for_document,
    ensure_config_layout,
    next_objects_path,
    pending_path_for,
    require_saved_document_path,
)
from foundation.pointer import write_current_project_pointer
from foundation.result import Result
from foundation.usdz_postprocess import (
    payload_name_for_final,
    promote_material_bindings_usdz,
    validate_usdz_file,
)
from rhino.commands.models import (
    _capture_export_state,
    _export_selected_usdz,
    _prepare_export_visibility,
    _restore_document,
    layer_material_names,
)


def _selected_ids() -> List:
    import rhinoscriptsyntax as rs  # type: ignore

    try:
        ids = rs.SelectedObjects(include_lights=False, include_grips=False) or []
    except TypeError:
        ids = rs.SelectedObjects() or []
    except Exception:
        return []
    return list(ids)


def _resolve_root() -> Result:
    import scriptcontext as sc  # type: ignore

    doc = sc.doc
    path = getattr(doc, "Path", None) if doc else None
    saved = require_saved_document_path(path)
    if not saved.ok:
        return saved
    root = ensure_config_layout(config_root_for_document(saved.data))
    return Result.success(
        data={"root": root, "document": saved.data},
        stage="resolve_path",
    )


def publish_objects_once(
    *, interactive: bool = True, object_ids: Optional[Sequence[str]] = None
) -> Result:
    """匯出指定物件（未指定則用目前選取）為一份時戳 USDZ。沒選取＝擋住。不搬原點。"""
    import Rhino  # type: ignore
    import rhinoscriptsyntax as rs  # type: ignore

    target = _resolve_root()
    if not target.ok:
        return target
    root = target.data["root"]

    ids = _selected_ids() if object_ids is None else list(object_ids)
    if not ids:
        return Result.blocked("Select objects to export first", stage="objects_select")

    doc = Rhino.RhinoDoc.ActiveDoc
    if not doc:
        return Result.fail("No active document", stage="publish_objects")

    try:
        final = next_objects_path(root)
    except RuntimeError as exc:
        return Result.fail(str(exc), stage="objects_name")
    pending = pending_path_for(final)

    snap = None
    rs.EnableRedraw(False)
    try:
        snap = _capture_export_state(doc, ids)
        layer_materials = layer_material_names(doc, ids)
        saved_names = load_material_names(root)
        plan = _prepare_export_visibility(doc, ids)
        exported = _export_selected_usdz(ids, pending, export_name=final.name)
        if not exported.ok:
            try:
                if pending.exists():
                    pending.unlink()
            except OSError:
                pass
            append_log(
                root,
                "Objects publish: {} ({})".format(exported.status, exported.message),
            )
            return exported

        promoted = promote_material_bindings_usdz(
            pending,
            payload_name=payload_name_for_final(final),
            layer_materials=layer_materials,
            path_alias=plan.get("path_alias"),
            layer_prim_names=plan.get("prim_names"),
            saved_names=saved_names,
        )
        if not promoted.ok:
            try:
                if pending.exists():
                    pending.unlink()
            except OSError:
                pass
            append_log(
                root,
                "Objects publish: {} ({})".format(promoted.status, promoted.message),
            )
            return promoted

        published = atomic_publish_from_pending(
            final, pending_path=pending, validate=validate_usdz_file
        )
        if published.ok:
            save_material_names(root, saved_names)
            write_current_project_pointer(root, target.data["document"])
            published = Result.success(
                "Published {} selected object(s) → {}".format(len(ids), final),
                stage="publish_objects",
                data=str(final),
            )
        append_log(
            root,
            "Objects publish: {} ({}); count={}".format(
                published.status, published.message, len(ids)
            ),
        )
        return published
    except Exception as exc:
        try:
            if pending.exists():
                pending.unlink()
        except OSError:
            pass
        fail = Result.fail("Objects export failed: {}".format(exc), stage="publish_objects")
        append_log(root, "Objects publish: {} ({})".format(fail.status, fail.message))
        return fail
    finally:
        try:
            if snap is not None:
                _restore_document(doc, *snap)
        finally:
            rs.EnableRedraw(True)
