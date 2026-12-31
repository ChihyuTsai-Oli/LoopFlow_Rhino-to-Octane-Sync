# -*- coding: utf-8 -*-
"""USDZ 材質後處理自動測試（不依賴 Rhino／Octane）。"""
from __future__ import annotations

import io
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

SRC = Path(__file__).resolve().parents[1] / "src"
if str(SRC) not in sys.path:
    sys.path.insert(0, str(SRC))

from foundation.atomic import atomic_publish_from_pending
from foundation.paths import MODELS_FILE_NAME, models_path, pending_path_for
from foundation.usdz_postprocess import (
    apply_layer_prim_names,
    assign_materials_from_leaf_layers,
    layer_export_token,
    layer_to_stable_prims,
    match_layer_for_material_prim,
    normalize_guid_text,
    payload_name_for_final,
    plan_layer_export,
    promote_material_bindings_usda,
    promote_material_bindings_usdz,
    rewrite_material_prims,
    stable_material_prim,
    strip_material_tail,
    usd_material_prefix,
    usd_xform_name,
    validate_usdz_file,
)

_SAMPLE_USDA = """#usda 1.0
def Xform "Rhino"
{
    def Xform "Geometry"
    {
        def Xform "Wall"
        {
            def Mesh "mesh_0"
            {
                rel material:binding = </Rhino/Looks/Paint>
            }
            def Mesh "mesh_1"
            {
                rel material:binding = </Rhino/Looks/Paint>
            }
        }
    }
}
"""


def _write_usdz(path: Path, usda: str, inner_name: str = "model.usda") -> None:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_STORED) as zf:
        zf.writestr(inner_name, usda.encode("utf-8"))
        zf.writestr("dummy.bin", b"xx")
    path.write_bytes(buf.getvalue())


class UsdzPostprocessTests(unittest.TestCase):
    def test_promote_shared_mesh_binding_to_xform(self):
        text, count = promote_material_bindings_usda(_SAMPLE_USDA)
        self.assertEqual(count, 1)
        self.assertIn('def Xform "Wall"', text)
        wall_idx = text.find('def Xform "Wall"')
        mesh_idx = text.find('def Mesh "mesh_0"')
        bind = "rel material:binding = </Rhino/Looks/Paint>"
        self.assertGreater(text.find(bind, wall_idx, mesh_idx), 0)
        mesh_block = text[mesh_idx:]
        self.assertNotIn("rel material:binding", mesh_block)

    def test_mixed_bindings_not_promoted(self):
        usda = """#usda 1.0
def Xform "Wall"
{
    def Mesh "mesh_0"
    {
        rel material:binding = </Rhino/Looks/Paint>
    }
    def Mesh "mesh_1"
    {
        rel material:binding = </Rhino/Looks/Wood>
    }
}
"""
        text, count = promote_material_bindings_usda(usda)
        self.assertEqual(count, 0)
        self.assertIn("</Rhino/Looks/Paint>", text)
        self.assertIn("</Rhino/Looks/Wood>", text)
        wall_bind = text.split('def Mesh')[0]
        self.assertNotIn("rel material:binding", wall_bind)

    def test_usdz_roundtrip_and_validate(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / MODELS_FILE_NAME
            _write_usdz(path, _SAMPLE_USDA)
            self.assertIsNone(validate_usdz_file(path))
            result = promote_material_bindings_usdz(path)
            self.assertTrue(result.ok, result.message)
            self.assertEqual(result.data["promoted"], 1)
            self.assertIsNone(validate_usdz_file(path))

    def test_missing_usda_fails(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "bad.usdz"
            buf = io.BytesIO()
            with zipfile.ZipFile(buf, "w", zipfile.ZIP_STORED) as zf:
                zf.writestr("only.usdc", b"not ascii usd")
            path.write_bytes(buf.getvalue())
            err = validate_usdz_file(path)
            self.assertIsNotNone(err)
            result = promote_material_bindings_usdz(path)
            self.assertFalse(result.ok)

    def test_atomic_from_pending_keeps_last_good_on_validate_fail(self):
        with tempfile.TemporaryDirectory() as tmp:
            final = Path(tmp) / MODELS_FILE_NAME
            _write_usdz(final, _SAMPLE_USDA)
            pending = pending_path_for(final)
            pending.write_bytes(b"not-a-zip")

            def bad(_path: Path):
                return "fake usdz fail"

            r = atomic_publish_from_pending(final, pending_path=pending, validate=bad)
            self.assertFalse(r.ok)
            self.assertEqual(r.stage, "validate")
            self.assertTrue(final.is_file())
            self.assertGreater(final.stat().st_size, 32)
            self.assertFalse(pending.exists())

    def test_models_path_name(self):
        root = Path(r"C:\proj\_LoopFlow_Config\loopflow_R2O")
        self.assertEqual(models_path(root).name, "R2O.usdz")
        self.assertEqual(models_path(root).parent.name, "models")
        self.assertEqual(pending_path_for(models_path(root)).name, "R2O_pending.usdz")
        self.assertEqual(payload_name_for_final(models_path(root)), "R2O.usda")

    def test_payload_renamed_to_final_stem(self):
        with tempfile.TemporaryDirectory() as tmp:
            pending = Path(tmp) / "R2O_pending.usdz"
            _write_usdz(pending, _SAMPLE_USDA, inner_name="R2O_pending.usda")
            r = promote_material_bindings_usdz(pending, payload_name="R2O.usda")
            self.assertTrue(r.ok, r.message)
            with zipfile.ZipFile(pending) as zf:
                names = zf.namelist()
            self.assertIn("R2O.usda", names)
            self.assertNotIn("R2O_pending.usda", names)


_GUIDED = """#usda 1.0
def Xform "Rhino"
{
    def Xform "Geometry"
    {
        def Xform "Metal_Black"
        {
            def Xform "M3D"
            {
                def Mesh "mesh0"
                {
                    rel material:binding = </Rhino/Materials/material_M3D__Metal_Black_BC2B9652_54A6_4FD0_E1AEDAD8>
                }
            }
        }
        def Xform "Mirror_Black"
        {
            def Xform "Mid"
            {
                def Xform "M3D"
                {
                    def Mesh "mesh1"
                    {
                        rel material:binding = </Rhino/Materials/material_M3D__Mid__Mirror_Black_2223B289_B6B3_40AF_E1AEDAD8>
                    }
                }
            }
        }
    }
    def "Materials"
    {
        def Material "material_M3D__Metal_Black_BC2B9652_54A6_4FD0_E1AEDAD8"
        {
            token outputs:surface.connect = </Rhino/Materials/material_M3D__Metal_Black_BC2B9652_54A6_4FD0_E1AEDAD8/shader0.outputs:surface>
            def Shader "shader0"
            {
                uniform token info:id = "UsdPreviewSurface"
            }
        }
        def Material "material_M3D__Mid__Mirror_Black_2223B289_B6B3_40AF_E1AEDAD8"
        {
            token outputs:surface.connect = </Rhino/Materials/material_M3D__Mid__Mirror_Black_2223B289_B6B3_40AF_E1AEDAD8/shader1.outputs:surface>
            def Shader "shader1"
            {
                uniform token info:id = "UsdPreviewSurface"
            }
        }
        def Material "material_Other_AAAA1111_BBBB_CCCC_DDDDDDDD"
        {
            token outputs:surface.connect = </Rhino/Materials/material_Other_AAAA1111_BBBB_CCCC_DDDDDDDD/shader2.outputs:surface>
            def Shader "shader2"
            {
                uniform token info:id = "UsdPreviewSurface"
            }
        }
    }
}
"""


class MaterialIdentityTests(unittest.TestCase):
    def test_longest_layer_prefix_wins(self):
        layers = {
            "M3D": "Root",
            "M3D::2_Mid": "Mid",
            "M3D::2_Mid::Metal_Black": "Metal_Black",
            "M3D::2_Mid::_Wall_White": "Wall White",
        }
        leaf = "material_M3D__2_Mid__Metal_Black_BC2B9652_54A6_4FD0_E1AEDAD8"
        wall = "material_M3D__2_Mid___Wall_White_BB535418_795_4D0B_E1AEDAD8"
        self.assertEqual(match_layer_for_material_prim(leaf, layers), "M3D::2_Mid::Metal_Black")
        self.assertEqual(match_layer_for_material_prim(wall, layers), "M3D::2_Mid::_Wall_White")
        self.assertIsNone(match_layer_for_material_prim("material_Other_AAAA", layers))

    def test_hex_tail_does_not_let_a_longer_layer_steal(self):
        layers = {
            "Wall::Painting__": "",
            "Wall::Painting___": "",
        }
        short = usd_material_prefix("Wall::Painting__") + _TAIL
        longer = usd_material_prefix("Wall::Painting___") + _TAIL
        self.assertEqual(match_layer_for_material_prim(short, layers), "Wall::Painting__")
        self.assertEqual(match_layer_for_material_prim(longer, layers), "Wall::Painting___")
        stolen = "material_Wall__AB" + _TAIL
        near = {
            "Wall::AB": "",
            "Wall::AB_AAAA1111": "Longer",
        }
        self.assertEqual(match_layer_for_material_prim(stolen, near), "Wall::AB")

    def test_blank_name_uses_layer_path_and_same_name_merges(self):
        key_a, prim_a = stable_material_prim("Paint", "M3D::Metal_Black")
        key_b, prim_b = stable_material_prim("Paint", "M3D::Mid::Mirror_Black")
        self.assertEqual(key_a, key_b)
        self.assertEqual(prim_a, prim_b)
        self.assertEqual(prim_a, "material_Paint")
        _key, blank = stable_material_prim("", "M3D::2_Mid::Glass")
        self.assertEqual(blank, "material_M3D_2_Mid_Glass")
        _key, numbered = stable_material_prim("01", "M3D::A")
        self.assertEqual(numbered, "material_m_01")
        _key, hyphen = stable_material_prim("G-Wall", "Models::02_Wall")
        self.assertEqual(hyphen, "material_G_Wall")
        self.assertNotIn("-", hyphen)

    def test_rewrite_merges_same_material_and_keeps_unknown(self):
        layers = {
            "M3D": "Root",
            "M3D::Metal_Black": "Paint",
            "M3D::Mid::Mirror_Black": "Paint",
        }
        text, changed = rewrite_material_prims(_GUIDED, layers)
        self.assertEqual(changed, 3)
        self.assertEqual(text.count('def Material "material_Paint"'), 1)
        self.assertNotIn("shader0", text)
        self.assertNotIn("shader1", text)
        self.assertNotIn("shader2", text)
        self.assertEqual(text.count('def Shader "surface"'), 2)
        self.assertIn("/Rhino/Materials/material_Paint/surface.outputs:surface", text)
        self.assertNotIn("material_M3D__Metal_Black_", text)
        self.assertNotIn("material_M3D__Mid__Mirror_Black_", text)
        self.assertEqual(text.count("/Rhino/Materials/material_Paint>"), 2)
        self.assertIn('def Material "material_Other"', text)
        self.assertNotIn("material_Other_AAAA1111", text)

    def test_usdz_promotes_then_renames(self):
        layers = {
            "M3D::Metal_Black": "Paint",
            "M3D::Mid::Mirror_Black": "Paint",
        }
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / MODELS_FILE_NAME
            _write_usdz(path, _GUIDED, inner_name="R2O.usda")
            result = promote_material_bindings_usdz(path, layer_materials=layers)
            self.assertTrue(result.ok, result.message)
            self.assertEqual(result.data["renamed"], 3)
            raw = zipfile.ZipFile(path).read("R2O.usda").decode("utf-8")
        self.assertNotIn('def Mesh "mesh0"\n                {\n                    rel material:binding', raw)
        self.assertIn('rel material:binding = </Rhino/Materials/material_Paint>', raw)
        self.assertEqual(raw.count('def Material "material_Paint"'), 1)


_TAILED = """#usda 1.0
def Xform "Rhino"
{
    def Mesh "mesh0"
    {
        rel material:binding = </Rhino/Materials/material_M3D__2_Mid___Wall_White_BB535418_795_4D0B_E1AEDAD8>
    }
    def Mesh "mesh1"
    {
        rel material:binding = </Rhino/Materials/material_M3D__Metal_Black_AAAA1111_BBBB_CCCC_DDDDDDDD>
    }
    def Mesh "mesh2"
    {
        rel material:binding = </Rhino/Materials/material_M3D__Metal_Black_11111111_2222_333_44444444>
    }
    def "Materials"
    {
        def Material "material_M3D__2_Mid___Wall_White_BB535418_795_4D0B_E1AEDAD8"
        {
            token outputs:surface.connect = </Rhino/Materials/material_M3D__2_Mid___Wall_White_BB535418_795_4D0B_E1AEDAD8/shader0.outputs:surface>
            def Shader "shader0"
            {
                uniform token info:id = "UsdPreviewSurface"
            }
        }
        def Material "material_M3D__Metal_Black_AAAA1111_BBBB_CCCC_DDDDDDDD"
        {
            token outputs:surface.connect = </Rhino/Materials/material_M3D__Metal_Black_AAAA1111_BBBB_CCCC_DDDDDDDD/shader4.outputs:surface>
            def Shader "shader4"
            {
                uniform token info:id = "UsdPreviewSurface"
            }
        }
        def Material "material_M3D__Metal_Black_11111111_2222_333_44444444"
        {
            token outputs:surface.connect = </Rhino/Materials/material_M3D__Metal_Black_11111111_2222_333_44444444/shader9.outputs:surface>
            def Shader "shader9"
            {
                uniform token info:id = "UsdPreviewSurface"
            }
        }
    }
}
"""


class MaterialTailTests(unittest.TestCase):
    def test_short_hex_group_is_a_tail(self):
        name = "material_M3D__2_Mid___Wall_White_BB535418_795_4D0B_E1AEDAD8"
        self.assertEqual(strip_material_tail(name), "material_M3D__2_Mid___Wall_White")
        self.assertEqual(strip_material_tail("material_Paint"), "material_Paint")

    def test_strip_tail_without_layer_map(self):
        text, changed = rewrite_material_prims(_TAILED, None)
        self.assertEqual(changed, 3)
        self.assertIn('def Material "material_M3D__2_Mid___Wall_White"', text)
        self.assertEqual(text.count('def Material "material_M3D__Metal_Black"'), 1)
        self.assertNotIn("shader0", text)
        self.assertNotIn("shader4", text)
        self.assertNotIn("shader9", text)
        self.assertNotIn("795", text)
        self.assertNotIn("E1AEDAD8", text)
        self.assertEqual(text.count('def Shader "surface"'), 2)
        self.assertEqual(text.count("/Rhino/Materials/material_M3D__Metal_Black>"), 2)
        self.assertIn(
            "/Rhino/Materials/material_M3D__2_Mid___Wall_White/surface.outputs:surface",
            text,
        )


_MODELS = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
_CB = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
_GRAY = "cccccccc-cccc-cccc-cccc-cccccccccccc"
_ADDED = "dddddddd-dddd-dddd-dddd-dddddddddddd"
_TAIL = "_AAAA1111_BBBB2222_CCCC3333_DDDD4444"


def _color_layer_rows():
    return [
        (_MODELS, "Models", "Models", None),
        (_CB, "04_CB_櫃體", "Models::04_CB_櫃體", _MODELS),
        (_GRAY, "Color.淺灰", "Models::04_CB_櫃體::Color.淺灰", _CB),
        (_ADDED, "Color.新增圖層", "Models::04_CB_櫃體::Color.新增圖層", _CB),
    ]


class LayerTokenTests(unittest.TestCase):
    def test_blank_layer_material_is_ascii(self):
        _key, gray = stable_material_prim("", "Models::04_CB_櫃體::Color.淺灰")
        _key, added = stable_material_prim("", "Models::04_CB_櫃體::Color.新增圖層")
        self.assertEqual(gray, "material_Models_04_CB____Color___")
        self.assertEqual(added, "material_Models_04_CB____Color_____")
        self.assertEqual(usd_xform_name("Color.淺灰"), "Color___")
        self.assertEqual(usd_xform_name("Color.新增圖層"), "Color_____")
        self.assertEqual(usd_xform_name("04_CB_櫃體"), "_04_CB___")
        self.assertEqual(layer_export_token(_GRAY), "LF" + "C" * 32)

    def test_sibling_sanitized_names_get_a_suffix(self):
        parent = "eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee"
        rows = [
            (parent, "Parent", "Parent", None),
            ("11111111-1111-1111-1111-111111111111", "Color.A", "Parent::Color.A", parent),
            ("22222222-2222-2222-2222-222222222222", "Color_A", "Parent::Color_A", parent),
            ("33333333-3333-3333-3333-333333333333", "Door", "Other::Door", "ffffffff-ffff-ffff-ffff-ffffffffffff"),
            ("ffffffff-ffff-ffff-ffff-ffffffffffff", "Other", "Other", None),
            ("44444444-4444-4444-4444-444444444444", "Door", "Parent::Door", parent),
        ]
        plan = plan_layer_export(rows)
        names = set(plan["prim_names"].values())
        self.assertIn("ParentColor_A", names)
        self.assertIn("ParentColor_A_2", names)
        self.assertIn("OtherDoor", names)
        self.assertIn("ParentDoor", names)
        self.assertNotIn("Door", names)

    def test_same_child_name_under_different_parents_includes_the_parent(self):
        rows = [
            ("a0000000-0000-0000-0000-000000000001", "Models", "Models", None),
            (
                "a0000000-0000-0000-0000-000000000002",
                "04_CB_櫃體",
                "Models::04_CB_櫃體",
                "a0000000-0000-0000-0000-000000000001",
            ),
            (
                "a0000000-0000-0000-0000-000000000003",
                "02_Wall",
                "Models::02_Wall",
                "a0000000-0000-0000-0000-000000000001",
            ),
            (
                "a0000000-0000-0000-0000-000000000004",
                "03_Floor",
                "Models::03_Floor",
                "a0000000-0000-0000-0000-000000000001",
            ),
            (
                "a0000000-0000-0000-0000-000000000005",
                "Metal",
                "Models::04_CB_櫃體::Metal",
                "a0000000-0000-0000-0000-000000000002",
            ),
            (
                "a0000000-0000-0000-0000-000000000006",
                "Metal",
                "Models::02_Wall::Metal",
                "a0000000-0000-0000-0000-000000000003",
            ),
            (
                "a0000000-0000-0000-0000-000000000007",
                "Tiles",
                "Models::02_Wall::Tiles",
                "a0000000-0000-0000-0000-000000000003",
            ),
            (
                "a0000000-0000-0000-0000-000000000008",
                "Tiles",
                "Models::03_Floor::Tiles",
                "a0000000-0000-0000-0000-000000000004",
            ),
        ]
        plan = plan_layer_export(rows)

        def prim(path):
            layer_id = next(row[0] for row in rows if row[2] == path)
            token = plan["renames"][normalize_guid_text(layer_id)]
            return plan["prim_names"][token]

        self.assertEqual(prim("Models::04_CB_櫃體::Metal"), "_04_CB___Metal")
        self.assertEqual(prim("Models::02_Wall::Metal"), "_02_WallMetal")
        self.assertEqual(prim("Models::02_Wall::Tiles"), "_02_WallTiles")
        self.assertEqual(prim("Models::03_Floor::Tiles"), "_03_FloorTiles")
        self.assertEqual(prim("Models::04_CB_櫃體"), "_04_CB___")
        self.assertEqual(prim("Models::02_Wall"), "_02_Wall")
        self.assertEqual(len(set(plan["prim_names"].values())), len(plan["prim_names"]))

    def test_copied_layer_stays_apart_from_the_original(self):
        plan = plan_layer_export(_color_layer_rows())
        gray_path = "Models::04_CB_櫃體::Color.淺灰"
        added_path = "Models::04_CB_櫃體::Color.新增圖層"
        layers = {gray_path: "", added_path: "Paint"}

        def _token(layer_id):
            return plan["renames"][normalize_guid_text(layer_id)]

        def _written(original):
            for written, orig in plan["path_alias"].items():
                if orig == original:
                    return usd_material_prefix(written) + _TAIL
            self.fail(original)

        gray_mat = _written(gray_path)
        added_mat = _written(added_path)
        usda = """#usda 1.0
def Xform "Rhino"
{{
    def Xform "Geometry"
    {{
        def Xform "{gray}"
        {{
            def Xform "{cb}"
            {{
                def Xform "{models}"
                {{
                    def Mesh "meshA"
                    {{
                        rel material:binding = </Rhino/Materials/{gray_mat}>
                    }}
                }}
            }}
        }}
        def Xform "{added}"
        {{
            def Xform "{cb}"
            {{
                def Xform "{models}"
                {{
                    def Mesh "meshB"
                    {{
                        rel material:binding = </Rhino/Materials/{added_mat}>
                    }}
                }}
            }}
        }}
    }}
    def "Materials"
    {{
        def Material "{gray_mat}"
        {{
            token outputs:surface.connect = </Rhino/Materials/{gray_mat}/shader0.outputs:surface>
            def Shader "shader0"
            {{
                uniform token info:id = "UsdPreviewSurface"
            }}
        }}
        def Material "{added_mat}"
        {{
            token outputs:surface.connect = </Rhino/Materials/{added_mat}/shader4.outputs:surface>
            def Shader "shader4"
            {{
                uniform token info:id = "UsdPreviewSurface"
            }}
        }}
    }}
}}
""".format(
            gray=_token(_GRAY),
            added=_token(_ADDED),
            cb=_token(_CB),
            models=_token(_MODELS),
            gray_mat=gray_mat,
            added_mat=added_mat,
        )
        text, changed = rewrite_material_prims(usda, layers, plan["path_alias"])
        text = apply_layer_prim_names(text, plan["prim_names"])
        self.assertGreaterEqual(changed, 2)
        self.assertIn('def Xform "_04_CB___Color___"', text)
        self.assertIn('def Xform "_04_CB___Color_____"', text)
        self.assertNotIn('def Xform "Color___"', text)
        self.assertIn('def Xform "_04_CB___"', text)
        self.assertIn('def Xform "Models"', text)
        self.assertNotIn(_token(_GRAY), text)
        self.assertNotIn(_token(_ADDED), text)
        self.assertNotIn(_token(_CB), text)
        self.assertNotIn(_token(_MODELS), text)
        self.assertNotIn("淺灰", text)
        self.assertNotIn("新增圖層", text)
        self.assertNotIn("櫃體", text)
        self.assertIn('def Material "material_Models_04_CB____Color___"', text)
        self.assertIn('def Material "material_Paint"', text)
        self.assertNotIn("AAAA1111", text)
        self.assertNotIn("shader0", text)
        self.assertNotIn("shader4", text)
        self.assertEqual(text.count('def Shader "surface"'), 2)
        self.assertIn(
            "/Rhino/Materials/material_Models_04_CB____Color___>",
            text,
        )
        self.assertIn("/Rhino/Materials/material_Paint>", text)

    def test_longer_sanitized_layer_does_not_keep_the_shorter_binding(self):
        wall = "44444444-4444-4444-4444-444444444444"
        rice = "11111111-1111-1111-1111-111111111111"
        white = "22222222-2222-2222-2222-222222222222"
        gray = "33333333-3333-3333-3333-333333333333"
        rows = [
            (_MODELS, "Models", "Models", None),
            (wall, "02_Wall_牆面", "Models::02_Wall_牆面", _MODELS),
            (rice, "Painting.米", "Models::02_Wall_牆面::Painting.米", wall),
            (white, "Painting.白", "Models::02_Wall_牆面::Painting.白", wall),
            (gray, "Painting.灰綠", "Models::02_Wall_牆面::Painting.灰綠", wall),
        ]
        plan = plan_layer_export(rows)
        layers = {row[2]: "" for row in rows if row[0] != _MODELS and row[0] != wall}

        def token(layer_id):
            return plan["renames"][normalize_guid_text(layer_id)]

        stolen = "material_02_Wall_____Painting___"
        prims = layer_to_stable_prims(layers)
        rice_name = prims["Models::02_Wall_牆面::Painting.米"]
        white_name = prims["Models::02_Wall_牆面::Painting.白"]
        gray_name = prims["Models::02_Wall_牆面::Painting.灰綠"]
        self.assertEqual(len({rice_name, white_name, gray_name}), 3)

        def branch(leaf_id):
            return (
                '        def Xform "{leaf}"\n'
                "        {{\n"
                '            def Xform "{parent}"\n'
                "            {{\n"
                '                def Xform "{models}"\n'
                "                {{\n"
                "                    rel material:binding = </Rhino/Materials/{stolen}>\n"
                '                    def Mesh "mesh"\n'
                "                    {{\n"
                "                    }}\n"
                "                }}\n"
                "            }}\n"
                "        }}\n"
            ).format(
                leaf=token(leaf_id),
                parent=token(wall),
                models=token(_MODELS),
                stolen=stolen,
            )

        usda = (
            "#usda 1.0\n"
            'def Xform "Rhino"\n'
            "{\n"
            '    def Xform "Geometry"\n'
            "{\n"
            + branch(rice)
            + branch(white)
            + branch(gray)
            + "    }\n"
            '    def "Materials"\n'
            "    {\n"
            '        def Material "' + stolen + '"\n'
            "        {\n"
            "            token outputs:surface.connect = </Rhino/Materials/"
            + stolen
            + "/surface.outputs:surface>\n"
            '            def Shader "surface"\n'
            "            {\n"
            '                uniform token info:id = "UsdPreviewSurface"\n'
            "            }\n"
            "        }\n"
            "    }\n"
            "}\n"
        )
        text, changed = assign_materials_from_leaf_layers(
            usda, plan["path_alias"], layers
        )
        self.assertEqual(changed, 3)
        for name in (rice_name, white_name, gray_name):
            self.assertEqual(text.count("</Rhino/Materials/{0}>".format(name)), 1)
            self.assertEqual(text.count('def Material "{0}"'.format(name)), 1)
        self.assertNotIn("</Rhino/Materials/{0}>".format(stolen), text)
        self.assertNotIn('def Material "{0}"'.format(stolen), text)
        self.assertEqual(text.count("{"), text.count("}"))

    def test_rebind_keeps_the_exported_shader(self):
        wall = "44444444-4444-4444-4444-444444444444"
        rice = "11111111-1111-1111-1111-111111111111"
        white = "22222222-2222-2222-2222-222222222222"
        rows = [
            (_MODELS, "Models", "Models", None),
            (wall, "02_Wall_牆面", "Models::02_Wall_牆面", _MODELS),
            (rice, "Painting.米", "Models::02_Wall_牆面::Painting.米", wall),
            (white, "Painting.白", "Models::02_Wall_牆面::Painting.白", wall),
        ]
        plan = plan_layer_export(rows)
        layers = {row[2]: "" for row in rows if row[0] != _MODELS and row[0] != wall}

        def token(layer_id):
            return plan["renames"][normalize_guid_text(layer_id)]

        stolen = "material_02_Wall_____Painting___"
        prims = layer_to_stable_prims(layers)
        rice_name = prims["Models::02_Wall_牆面::Painting.米"]
        white_name = prims["Models::02_Wall_牆面::Painting.白"]
        self.assertNotEqual(rice_name, white_name)

        def branch(leaf_id):
            return (
                '        def Xform "{leaf}"\n'
                "        {{\n"
                '            def Xform "{parent}"\n'
                "            {{\n"
                "                rel material:binding = </Rhino/Materials/{stolen}>\n"
                "            }}\n"
                "        }}\n"
            ).format(
                leaf=token(leaf_id),
                parent=token(wall),
                stolen=stolen,
            )

        usda = (
            "#usda 1.0\n"
            'def Xform "Rhino"\n'
            "{\n"
            '    def Xform "Geometry"\n'
            "{\n"
            + branch(rice)
            + branch(white)
            + "    }\n"
            '    def "Materials"\n'
            "    {\n"
            '        def Material "' + stolen + '"\n'
            "        {\n"
            "            token outputs:surface.connect = </Rhino/Materials/"
            + stolen
            + "/surface.outputs:surface>\n"
            '            def Shader "surface"\n'
            "            {\n"
            '                uniform token info:id = "UsdPreviewSurface"\n'
            "                color3f inputs:diffuseColor = (0.8, 0.7, 0.6)\n"
            "            }\n"
            "        }\n"
            "    }\n"
            "}\n"
        )
        text, changed = assign_materials_from_leaf_layers(
            usda, plan["path_alias"], layers
        )
        self.assertEqual(changed, 2)
        self.assertEqual(text.count("inputs:diffuseColor"), 2)
        for name in (rice_name, white_name):
            self.assertEqual(text.count('def Material "{0}"'.format(name)), 1)
            self.assertIn(
                "/Rhino/Materials/{0}/surface.outputs:surface".format(name),
                text,
            )
        self.assertNotIn('def Material "{0}"'.format(stolen), text)
        self.assertEqual(text.count("{"), text.count("}"))


class LayerWithoutMaterialTests(unittest.TestCase):
    """Rhino 9 的結構：父圖層在外，沒有材質的圖層不寫接線。"""

    MODEL = "aaaaaaaa-0000-0000-0000-000000000001"
    FLOOR = "aaaaaaaa-0000-0000-0000-000000000002"
    WALL = "aaaaaaaa-0000-0000-0000-000000000003"

    def _run(self, bound):
        rows = [
            (self.MODEL, "Model", "Model", None),
            (self.FLOOR, "Floor", "Model::Floor", self.MODEL),
            (self.WALL, "Wall", "Model::Wall", self.MODEL),
        ]
        plan = plan_layer_export(rows)
        token = {row[0]: plan["renames"][row[0]] for row in rows}

        def mesh(name, material=None):
            rel = "rel material:binding = </Rhino/Materials/{}>\n".format(material)
            return 'def Mesh "{}"\n{{\n{}}}\n'.format(name, rel if material else "")

        def xform(name, body):
            return 'def Xform "{}"\n{{\n{}}}\n'.format(name, body)

        tail = "_BC2B9652_54A6_4FD0_E1AEDAD8"
        names = {"Model": "material_Top" + tail, "Wall": "material_Paint" + tail} if bound else {}
        usda = "#usda 1.0\n" + xform(
            "World",
            xform(
                token[self.MODEL],
                mesh("Mesh0", names.get("Model"))
                + xform(token[self.FLOOR], mesh("Mesh1") + mesh("Mesh2"))
                + xform(token[self.WALL], mesh("Mesh3", names.get("Wall"))),
            ),
        )
        if bound:
            usda += 'def "Rhino"\n{\n    def "Materials"\n    {\n'
            for name in names.values():
                usda += '        def Material "%s"\n        {\n        }\n' % name
            usda += "    }\n}\n"
        layers = {
            "Model": "Top" if bound else "",
            "Model::Floor": "",
            "Model::Wall": "Paint" if bound else "",
        }
        with tempfile.TemporaryDirectory() as tmp:
            pending = Path(tmp) / "R2O_pending.usdz"
            _write_usdz(pending, usda, inner_name="R2O.usda")
            result = promote_material_bindings_usdz(
                pending,
                layer_materials=layers,
                path_alias=plan["path_alias"],
                layer_prim_names=plan["prim_names"],
            )
            self.assertTrue(result.ok, result.message)
            with zipfile.ZipFile(pending) as zf:
                text = zf.read("R2O.usda").decode("utf-8")
        self.assertEqual(text.count("{"), text.count("}"))
        found = {}
        current = None
        for line in text.splitlines():
            line = line.strip()
            if line.startswith("def "):
                current = line.split('"')[1]
            elif line.startswith("rel material:binding"):
                found[current] = line.split("/")[-1].rstrip(">")
        return text, found

    def test_each_layer_without_material_gets_one_input(self):
        text, found = self._run(bound=False)
        self.assertEqual(
            found,
            {
                "Model": "material_Model",
                "ModelFloor": "material_Model_Floor",
                "ModelWall": "material_Model_Wall",
            },
        )
        self.assertEqual(text.count('def "Materials"'), 1)
        for name in found.values():
            self.assertEqual(text.count('def Material "{}"'.format(name)), 1)

    def test_parent_layer_material_does_not_replace_child_layers(self):
        text, found = self._run(bound=True)
        self.assertEqual(
            found,
            {
                "Model": "material_Top",
                "ModelFloor": "material_Model_Floor",
                "ModelWall": "material_Paint",
            },
        )
        self.assertEqual(text.count("def Material "), 3)


class SavedMaterialNameTests(unittest.TestCase):
    def test_new_material_does_not_renumber_the_others(self):
        saved = {}
        first = layer_to_stable_prims({"A": "木頭", "B": "石材"}, saved)
        second = layer_to_stable_prims({"A": "木頭", "B": "石材", "C": "大理石"}, saved)
        self.assertEqual({key: second[key] for key in first}, first)
        self.assertEqual(len(set(second.values())), 3)
        # 沒有記錄時，名稱與舊版相同，既有專案不必重接
        self.assertEqual(first, layer_to_stable_prims({"A": "木頭", "B": "石材"}))

    def test_names_are_kept_in_the_project(self):
        from foundation.material_names import (
            load_material_names,
            material_names_path,
            save_material_names,
        )

        with tempfile.TemporaryDirectory() as tmp:
            self.assertEqual(load_material_names(tmp), {})
            names = {"name:木頭": "material_unnamed"}
            self.assertTrue(save_material_names(tmp, names).ok)
            self.assertEqual(load_material_names(tmp), names)
            material_names_path(tmp).write_text("broken", encoding="utf-8")
            self.assertEqual(load_material_names(tmp), {})


if __name__ == "__main__":
    unittest.main()
