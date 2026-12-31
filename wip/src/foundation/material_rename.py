# -*- coding: utf-8 -*-
"""ROReMaterials 的命名規則、改名計畫與清單（純 Python；無 Rhino 依賴）。

先算完整份計畫再套用：兩個圖層互換名稱不會撞名，AI 也能先看清單再決定。
"""
from __future__ import annotations

from dataclasses import dataclass, field
from datetime import datetime
from typing import Dict, Iterable, List, Mapping, Optional, Sequence, Set, Tuple

from foundation.usdz_postprocess import layer_to_stable_prims

SEP = "::"
EXCLUDE_TOKEN = "//"
NEXUS_DATA_LAYER = "_Data"  # LoopFlow Nexus 的系統圖層，沒有材質
NEXUS_DOOR_LAYER = "20_DW"  # Nexus 字典裡唯一的兩層圖層，沿用 Nexus 名稱
NEXUS_REF_PREFIX = "DNA_REF_"  # Nexus 放在每個圖層的參考點，不算物件

KEEP = "unchanged"
RENAME = "renamed"
COPY = "copied"
CREATE = "created"
USE = "assigned"
CONFLICT = "not changed"


@dataclass(frozen=True)
class LayerInfo:
    """一個圖層。material 是材質的內部編號，沒有材質時為空字串。"""

    path: str
    material: str = ""
    has_objects: bool = True
    reference: bool = False


@dataclass
class RenamePlan:
    """rows 給人看；其餘是套用步驟，依欄位順序執行。"""

    rows: List[dict] = field(default_factory=list)
    copies: List[Tuple[str, str, List[str]]] = field(default_factory=list)  # 名稱、來源、圖層
    creates: List[Tuple[str, List[str]]] = field(default_factory=list)  # 名稱、圖層
    assigns: List[Tuple[str, str]] = field(default_factory=list)  # 圖層、材質
    retired: List[Tuple[str, str]] = field(default_factory=list)  # 沒人使用的材質、_old 名稱
    renames: List[Tuple[str, str]] = field(default_factory=list)  # 材質、名稱

    @property
    def writes(self) -> bool:
        return bool(self.copies or self.creates or self.assigns or self.renames)


def material_name_for_layer(path: str) -> str:
    """三層以上去掉最上層（同 LoopFlow Nexus）；兩層保留完整路徑，`20_DW` 除外。"""
    parts = path.split(SEP)
    if len(parts) > 2:
        return SEP.join(parts[1:])
    if len(parts) == 2 and parts[1] == NEXUS_DOOR_LAYER:
        return NEXUS_DOOR_LAYER
    return path


def _skipped(layer: LayerInfo) -> bool:
    return layer.reference or EXCLUDE_TOKEN in layer.path or NEXUS_DATA_LAYER in layer.path.split(SEP)


def _parents(layers: Iterable[LayerInfo]) -> Set[str]:
    return {layer.path.rsplit(SEP, 1)[0] for layer in layers if SEP in layer.path}


def selectable_layers(layers: Sequence[LayerInfo]) -> List[str]:
    """視窗要列的圖層：最上層，以及底下還有子圖層的圖層。父層在前。"""
    parents = _parents(layers)
    found = [
        layer.path
        for layer in layers
        if not _skipped(layer) and (SEP not in layer.path or layer.path in parents)
    ]
    return sorted(found, key=lambda path: path.lower().split(SEP))


def layers_to_rename(layers: Sequence[LayerInfo], selected: Iterable[str]) -> List[LayerInfo]:
    """勾選的圖層與底下所有層級。只用來分類、自己沒有物件的中間層略過。"""
    roots = list(selected)
    parents = _parents(layers)
    return [
        layer
        for layer in layers
        if any(layer.path == root or layer.path.startswith(root + SEP) for root in roots)
        and not _skipped(layer)
        and (layer.has_objects or layer.path not in parents)
    ]


def _free_name(name: str, taken: Set[str]) -> str:
    candidate = name + "_old"
    number = 2
    while candidate in taken:
        candidate = "{}_old_{}".format(name, number)
        number += 1
    taken.add(candidate)
    return candidate


def plan_renames(
    layers: Sequence[LayerInfo],
    materials: Mapping[str, str],
    object_users: Iterable[str],
    selected: Iterable[str],
) -> RenamePlan:
    """
    materials：材質編號 → 名稱（含沒人使用的）。object_users：物件直接指定的材質編號。

    名稱被使用中的材質占用時，那個圖層不改；它留著舊材質，可能讓別的改名也不成立，
    所以重算到沒有新的占用為止。
    """
    by_objects = set(object_users)
    current = {layer.path: layer.material for layer in layers}
    groups: Dict[str, List[str]] = {}
    for layer in layers_to_rename(layers, selected):
        groups.setdefault(material_name_for_layer(layer.path), []).append(layer.path)
    named: Dict[str, List[str]] = {}
    for material, name in materials.items():
        named.setdefault(name, []).append(material)

    blocked: Set[str] = set()
    while True:
        action: Dict[str, str] = {}
        source: Dict[str, str] = {}  # 目標名稱 → 要改名或複製的材質
        for name, paths in groups.items():
            owned = [path for path in paths if current[path]]
            right = [path for path in owned if materials[current[path]] == name]
            if right:
                action.update({path: CONFLICT for path in owned})
                action.update({path: KEEP for path in right})
            elif owned and name in blocked:
                action.update({path: CONFLICT for path in owned})
            elif owned:
                source[name] = current[owned[0]]
                action.update(
                    {
                        path: RENAME if current[path] == source[name] else CONFLICT
                        for path in owned
                    }
                )

        staying = by_objects | {
            material
            for path, material in current.items()
            if material and action.get(path) != RENAME
        }
        renamed: Dict[str, str] = {}
        for name, material in source.items():
            if material not in staying and material not in renamed:
                renamed[material] = name
        taken_by = {
            name: [m for m in named.get(name, ()) if m not in renamed] for name in groups
        }
        clash = {name for name in source if any(m in staying for m in taken_by[name])}
        if not clash:
            break
        blocked |= clash

    plan = RenamePlan()
    names_in_use = set(materials.values()) | set(groups)
    for name, paths in groups.items():
        bare = [path for path in paths if not current[path]]
        if name in source:
            material = source[name]
            changing = [path for path in paths if action.get(path) == RENAME]
            if renamed.get(material) == name:
                plan.renames.append((material, name))
                plan.assigns.extend((path, material) for path in bare)
            else:
                action.update({path: COPY for path in changing})
                plan.copies.append((name, material, changing + bare))
            plan.retired.extend(
                (unused, _free_name(name, names_in_use)) for unused in taken_by[name]
            )
            action.update({path: USE for path in bare})
        elif bare:
            existing = [current[path] for path in paths if action.get(path) == KEEP]
            existing += taken_by[name]
            if existing:
                plan.assigns.extend((path, existing[0]) for path in bare)
                action.update({path: USE for path in bare})
            else:
                plan.creates.append((name, bare))
                action.update({path: CREATE for path in bare})

    for name, paths in groups.items():
        for path in paths:
            old = materials[current[path]] if current[path] else ""
            plan.rows.append(
                {
                    "layer": path,
                    "result": action[path],
                    "old_material": old,
                    "new_material": old if action[path] == CONFLICT else name,
                }
            )
            if action[path] == CONFLICT:
                plan.rows[-1]["note"] = "'{}' is already used by another material".format(name)
    order = {layer.path: index for index, layer in enumerate(layers)}
    plan.rows.sort(key=lambda row: order[row["layer"]])
    return plan


def add_octane_inputs(rows: Sequence[dict], saved_names: Dict[str, str]) -> None:
    """補上新舊接口名稱。新名稱寫回 saved_names，匯出時沿用，清單才會和 Octane 一致。"""
    before = layer_to_stable_prims(
        {row["layer"]: row["old_material"] for row in rows}, dict(saved_names)
    )
    after = layer_to_stable_prims({row["layer"]: row["new_material"] for row in rows}, saved_names)
    for row in rows:
        row["old_input"] = before[row["layer"]]
        row["new_input"] = after[row["layer"]]


def rows_to_report(rows: Iterable[dict]) -> List[dict]:
    """要讓使用者看到的：材質或接口名稱有變，或沒有處理。"""
    return [
        row
        for row in rows
        if row["result"] == CONFLICT
        or row["old_material"] != row["new_material"]
        or row["old_input"] != row["new_input"]
    ]


def report_text(rows: Iterable[dict]) -> str:
    """視窗用的清單。沒有處理的排在前面。"""
    blocks = []
    for row in sorted(rows, key=lambda item: item["result"] != CONFLICT):
        lines = [row["layer"]]
        if row["result"] == CONFLICT:
            lines.append("    NOT CHANGED: {}".format(row["note"]))
            lines.append("    Material:  {}".format(row["old_material"]))
        else:
            lines.append(
                "    Material:  {}  ->  {}".format(row["old_material"] or "(none)", row["new_material"])
            )
            lines.append("    Octane:    {}  ->  {}".format(row["old_input"], row["new_input"]))
        blocks.append("\n".join(lines))
    return "\n\n".join(blocks)


_LOG_COLUMNS = (
    ("Layer", "layer"),
    ("Result", "result"),
    ("Old material", "old_material"),
    ("New material", "new_material"),
    ("Old Octane input", "old_input"),
    ("New Octane input", "new_input"),
    ("Note", "note"),
)


def log_text(rows: Iterable[dict], selected: Iterable[str], now: Optional[datetime] = None) -> str:
    """一次執行的紀錄：時間與勾選的圖層一行，接著以 Tab 分欄，可貼進試算表。"""
    stamp = (now or datetime.now()).strftime("%Y-%m-%d %H:%M:%S")
    lines = ["# {}  ROReMaterials  {}".format(stamp, ", ".join(selected))]
    lines.append("\t".join(title for title, _key in _LOG_COLUMNS))
    lines.extend(
        "\t".join(str(row.get(key, "")) for _title, key in _LOG_COLUMNS) for row in rows
    )
    return "\n".join(lines) + "\n\n"
