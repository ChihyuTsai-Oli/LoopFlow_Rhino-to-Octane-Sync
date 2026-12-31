# -*- coding: utf-8 -*-
"""ROReMaterials 的命名規則、改名計畫與清單。"""
from __future__ import annotations

import sys
import unittest
from datetime import datetime
from pathlib import Path

SRC = Path(__file__).resolve().parents[1] / "src"
if str(SRC) not in sys.path:
    sys.path.insert(0, str(SRC))

from foundation.material_rename import (
    CONFLICT,
    COPY,
    CREATE,
    KEEP,
    RENAME,
    USE,
    LayerInfo,
    add_octane_inputs,
    layers_to_rename,
    log_text,
    material_name_for_layer,
    plan_renames,
    report_text,
    rows_to_report,
    selectable_layers,
)


def apply(plan, layers, materials):
    """照計畫的順序套用，回傳 圖層 → (材質編號, 名稱) 與所有材質名稱。"""
    names = dict(materials)
    used = {layer.path: layer.material for layer in layers}
    for name, source, paths in plan.copies:
        names["copy:" + name] = names[source]
        used.update({path: "copy:" + name for path in paths})
    for name, paths in plan.creates:
        names["new:" + name] = name
        used.update({path: "new:" + name for path in paths})
    used.update(dict(plan.assigns))
    names.update(dict(plan.retired))
    names.update(dict(plan.renames))
    names.update({"copy:" + name: name for name, _source, _paths in plan.copies})
    return {path: (mid, names.get(mid, "")) for path, mid in used.items()}, names


class RenameCase(unittest.TestCase):
    def run_plan(self, layers, materials, selected, objects=()):
        layers = [item if isinstance(item, LayerInfo) else LayerInfo(*item) for item in layers]
        plan = plan_renames(layers, materials, objects, selected)
        used, names = apply(plan, layers, materials)
        # 不論哪種狀況：改過的圖層名稱正確，而且不同名稱的材質不會變成同名
        for row in plan.rows:
            if row["result"] != CONFLICT:
                self.assertEqual(used[row["layer"]][1], material_name_for_layer(row["layer"]))
            else:
                before = {layer.path: layer.material for layer in layers}[row["layer"]]
                self.assertEqual(used[row["layer"]], (before, materials[before]))
        holders = {}
        for mid, name in used.values():
            if mid:
                holders.setdefault(name, set()).add(mid)
        for mid in objects:
            self.assertEqual(names[mid], materials[mid])
            holders.setdefault(names[mid], set()).add(mid)
        if len(set(materials.values())) == len(materials):
            self.assertEqual([n for n, ids in holders.items() if len(ids) > 1], [])
        return {row["layer"]: row["result"] for row in plan.rows}, used, names


class NameTests(unittest.TestCase):
    def test_names_follow_the_agreed_rule(self):
        for path, name in {
            "GG": "GG",
            "A::GG": "A::GG",
            "M3D::A::GG": "A::GG",
            "M3D::A::B::C": "A::B::C",
            "M3D::00_STR_結構::Beam.樑": "00_STR_結構::Beam.樑",
            "M3D::20_DW": "20_DW",
            "M3D::20_DW::QQ": "20_DW::QQ",
        }.items():
            self.assertEqual(material_name_for_layer(path), name)


class ScopeTests(unittest.TestCase):
    LAYERS = [
        LayerInfo("M3D", has_objects=False),
        LayerInfo("M3D::A", has_objects=False),
        LayerInfo("M3D::A::B"),
        LayerInfo("M3D::A::B::C"),
        LayerInfo("M3D::A::Empty", has_objects=False),
        LayerInfo("M3D::_Data", has_objects=False),
        LayerInfo("M3D::_Data::Space"),
        LayerInfo("Solo"),
        LayerInfo("//work"),
        LayerInfo("M3D::A//x"),
        LayerInfo("Linked", reference=True),
        LayerInfo("M3DX"),
    ]

    def test_dialog_lists_top_layers_and_every_parent(self):
        self.assertEqual(
            selectable_layers(self.LAYERS), ["M3D", "M3D::A", "M3D::A::B", "M3DX", "Solo"]
        )

    def test_scope_covers_all_levels_once(self):
        expected = ["M3D::A::B", "M3D::A::B::C", "M3D::A::Empty"]
        for selected in (["M3D"], ["M3D", "M3D::A", "M3D::A::B"]):
            found = [layer.path for layer in layers_to_rename(self.LAYERS, selected)]
            self.assertEqual(found, expected)

    def test_a_selected_layer_with_objects_is_included(self):
        self.assertEqual([x.path for x in layers_to_rename(self.LAYERS, ["Solo"])], ["Solo"])
        self.assertEqual(layers_to_rename(self.LAYERS, ["Linked", "//work"]), [])


class PlanTests(RenameCase):
    def test_rename_keep_create(self):
        result, used, _ = self.run_plan(
            [("M::A::X", "1"), ("M::A::Y", "2"), ("M::A::Z", "")],
            {"1": "Paint", "2": "A::Y"},
            ["M"],
        )
        self.assertEqual(result, {"M::A::X": RENAME, "M::A::Y": KEEP, "M::A::Z": CREATE})
        self.assertEqual(used["M::A::X"][0], "1")

    def test_shared_material_is_split_and_keeps_its_source(self):
        result, used, _ = self.run_plan(
            [("M::A::X", "1"), ("M::A::Y", "1")], {"1": "Paint"}, ["M"]
        )
        self.assertEqual(result, {"M::A::X": RENAME, "M::A::Y": COPY})
        self.assertNotEqual(used["M::A::X"][0], used["M::A::Y"][0])

    def test_users_outside_the_selection_keep_their_material(self):
        for outside, objects in (([("Other", "1")], ()), ([], ("1",))):
            result, used, names = self.run_plan(
                [("M::A::X", "1")] + outside, {"1": "Paint"}, ["M"], objects
            )
            self.assertEqual(result["M::A::X"], COPY)
            self.assertEqual(names["1"], "Paint")

    def test_swapped_names(self):
        result, used, _ = self.run_plan(
            [("M::A::X", "1"), ("M::A::Y", "2")], {"1": "A::Y", "2": "A::X"}, ["M"]
        )
        self.assertEqual(set(result.values()), {RENAME})
        self.assertEqual((used["M::A::X"][0], used["M::A::Y"][0]), ("1", "2"))

    def test_unused_material_gives_up_the_name(self):
        _, used, names = self.run_plan(
            [("M::A::X", "1")], {"1": "Paint", "2": "A::X", "3": "A::X_old"}, ["M"]
        )
        self.assertEqual((used["M::A::X"][0], names["2"]), ("1", "A::X_old_2"))

    def test_name_used_elsewhere_is_not_taken(self):
        for outside, objects in (([("Other", "2")], ()), ([], ("2",))):
            result, _, _ = self.run_plan(
                [("M::A::X", "1")] + outside, {"1": "Paint", "2": "A::X"}, ["M"], objects
            )
            self.assertEqual(result["M::A::X"], CONFLICT)

    def test_blocked_layer_blocks_the_next_one(self):
        # Y 的名稱被外面占用而留著 A::X，所以 X 也不能改
        result, _, _ = self.run_plan(
            [("M::A::X", "1"), ("M::A::Y", "2"), ("Other", "3")],
            {"1": "Paint", "2": "A::X", "3": "A::Y"},
            ["M"],
        )
        self.assertEqual((result["M::A::X"], result["M::A::Y"]), (CONFLICT, CONFLICT))

    def test_same_path_under_two_top_layers(self):
        layers = [("A::Chair::Wood", "1"), ("B::Chair::Wood", "2")]
        result, _, _ = self.run_plan(layers, {"1": "Oak", "2": "Pine"}, ["A", "B"])
        self.assertEqual(result, {"A::Chair::Wood": RENAME, "B::Chair::Wood": CONFLICT})
        layers = [("A::Chair::Wood", "1"), ("B::Chair::Wood", "1")]
        result, used, _ = self.run_plan(layers, {"1": "Oak"}, ["A", "B"])
        self.assertEqual(set(result.values()), {RENAME})
        self.assertEqual(used["A::Chair::Wood"], used["B::Chair::Wood"])

    def test_layer_without_material_joins_the_same_name(self):
        for first, expected in (("Oak", RENAME), ("Chair::Wood", KEEP)):
            result, used, _ = self.run_plan(
                [("A::Chair::Wood", "1"), ("B::Chair::Wood", "")], {"1": first}, ["A", "B"]
            )
            self.assertEqual(result, {"A::Chair::Wood": expected, "B::Chair::Wood": USE})
            self.assertEqual(used["A::Chair::Wood"], used["B::Chair::Wood"])
        result, used, _ = self.run_plan([("A::Chair::Wood", "")], {"9": "Chair::Wood"}, ["A"])
        self.assertEqual((result["A::Chair::Wood"], used["A::Chair::Wood"][0]), (USE, "9"))

    def test_copy_group_takes_layers_without_material_along(self):
        result, used, _ = self.run_plan(
            [("A::C::W", "1"), ("B::C::W", ""), ("Other", "1")], {"1": "Oak"}, ["A", "B"]
        )
        self.assertEqual((result["A::C::W"], result["B::C::W"]), (COPY, USE))
        self.assertEqual(used["A::C::W"], used["B::C::W"])

    def test_two_and_three_levels_with_the_same_name(self):
        result, _, _ = self.run_plan(
            [("A::GG", "1"), ("M3D::A::GG", "2"), ("GG", "3")],
            {"1": "a", "2": "b", "3": "c"},
            ["A", "M3D", "GG"],
        )
        self.assertEqual(result, {"A::GG": RENAME, "M3D::A::GG": CONFLICT, "GG": RENAME})

    def test_second_run_changes_nothing(self):
        layers = [("M::A::X", "1"), ("M::A::Y", "1"), ("M::A::Z", ""), ("M::B", "2")]
        infos = [LayerInfo(*item) for item in layers]
        materials = {"1": "Paint", "2": ""}
        plan = plan_renames(infos, materials, (), ["M"])
        used, names = apply(plan, infos, materials)
        again = plan_renames([LayerInfo(p, m) for p, (m, _n) in used.items()], names, (), ["M"])
        self.assertFalse(again.writes)
        self.assertEqual({row["result"] for row in again.rows}, {KEEP})

    def test_every_small_arrangement_stays_consistent(self):
        """窮舉四個圖層、三個材質的共用與命名組合；檢查寫在 run_plan。"""
        import itertools

        paths = ("A::C::W", "B::C::W", "A::C::V", "Other")
        labels = ("C::W", "C::V", "Paint", "Oak")
        for names in itertools.permutations(labels, 3):
            materials = dict(zip("123", names))
            for used in itertools.product(("", "1", "2", "3"), repeat=4):
                for objects in ((), ("1",)):
                    self.run_plan(list(zip(paths, used)), materials, ["A", "B"], objects)


class ReportTests(unittest.TestCase):
    def rows(self, layers, materials, saved=None):
        plan = plan_renames([LayerInfo(*item) for item in layers], materials, (), ["M", "N"])
        saved = {} if saved is None else saved
        add_octane_inputs(plan.rows, saved)
        return plan.rows, saved

    def test_layer_without_material_changes_its_input(self):
        rows, _ = self.rows([("M::Chair::Wood", "")], {})
        self.assertEqual(rows[0]["old_input"], "material_M_Chair_Wood")
        self.assertEqual(rows[0]["new_input"], "material_Chair__Wood")
        self.assertEqual(rows_to_report(rows), rows)

    def test_inputs_match_the_next_export(self):
        from foundation.usdz_postprocess import layer_to_stable_prims

        rows, saved = self.rows(
            [("M::木紋::甲", "1"), ("M::石材::乙", "2")],
            {"1": "木", "2": "石"},
            {"name:木": "material_unnamed"},
        )
        # 之後只匯出其中一個圖層，接口仍要和清單相同
        exported = layer_to_stable_prims({"M::石材::乙": "石材::乙"}, saved)
        self.assertEqual(exported["M::石材::乙"], rows[1]["new_input"])
        self.assertEqual(len({row["new_input"] for row in rows}), 2)

    def test_unchanged_rows_are_not_reported(self):
        rows, _ = self.rows([("M::A::X", "1")], {"1": "A::X"})
        self.assertEqual(rows_to_report(rows), [])

    def test_text_lists_conflicts_first_and_log_has_fixed_columns(self):
        rows, _ = self.rows(
            [("M::C::W", "1"), ("N::C::W", "2")], {"1": "Oak", "2": "Pine"}
        )
        text = report_text(rows)
        self.assertTrue(text.startswith("N::C::W\n    NOT CHANGED"))
        self.assertIn("Oak  ->  C::W", text)
        log = log_text(rows, ["M", "N"], datetime(2026, 12, 31, 19, 5, 0)).splitlines()
        self.assertEqual(log[0], "# 2026-12-31 19:05:00  ROReMaterials  M, N")
        self.assertEqual({line.count("\t") for line in log[1:4]}, {6})


if __name__ == "__main__":
    unittest.main()
