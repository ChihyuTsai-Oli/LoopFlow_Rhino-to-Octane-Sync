# -*- coding: utf-8 -*-
"""來源骨架自動檢查（不依賴 Rhino／Octane GUI）。"""
from __future__ import annotations

import compileall
import py_compile
import sys
import unittest
from pathlib import Path

WIP = Path(__file__).resolve().parents[1]
SRC = WIP / "src"
ENTRYPOINTS = SRC / "rhino" / "entrypoints"
OCTANE_LUA = SRC / "octane" / "entrypoints"
if str(SRC) not in sys.path:
    sys.path.insert(0, str(SRC))

from foundation.paths import waiting_path_for

REQUIRED_RHINO = (
    "ROCamera.py",
    "ROCameraPush.py",
    "ROPoint.py",
    "ROModels.py",
    "ROObjects.py",
    "ROReMaterials.py",
    "ROOpen.py",
)
REQUIRED_LUA = (
    "R2O_Camera.lua",
    "R2O_Update_Model.lua",
    "R2O_Point.lua",
    "R2O_Point_Rollback.lua",
    "R2O_Open.lua",
    "__Open_Shortcuts.lua",
    "__Setup_Shortcuts.lua",
    "Auto_Align_Nodes.lua",
    "Auto_Convert_StdSurf_to_Universal.lua",
    "Auto_PBR_Switch_UV.lua",
    "Auto_PBR_Universal.lua",
    "BatchConnect.lua",
    "MatchMaterials.lua",
    "PatternProbe.lua",
    "Set_Octane_Script_Directory.txt",
)
AUTHORING_LUA = (
    "Auto_Align_Nodes.lua",
    "Auto_Convert_StdSurf_to_Universal.lua",
    "Auto_PBR_Switch_UV.lua",
    "Auto_PBR_Universal.lua",
)

INSTALL_PATH_MARKER = r"McNeel\Rhinoceros\8.0\scripts\LoopFlow_R2O"


class SourceSkeletonTests(unittest.TestCase):
    def test_rhino_entrypoints_exist_and_compile(self):
        for name in REQUIRED_RHINO:
            path = ENTRYPOINTS / name
            self.assertTrue(path.is_file(), name)
            py_compile.compile(str(path), doraise=True)
            text = path.read_text(encoding="utf-8")
            self.assertIn("_prepare_src", text)
            self.assertIn("_isolate.py", text)
        self.assertTrue((ENTRYPOINTS / "_isolate.py").is_file())

    def test_foundation_compile(self):
        self.assertTrue(compileall.compile_dir(str(SRC / "foundation"), quiet=1))
        self.assertTrue(compileall.compile_dir(str(SRC / "rhino"), quiet=1))

    def test_octane_lua_present(self):
        for name in REQUIRED_LUA:
            self.assertTrue((OCTANE_LUA / name).is_file(), name)
        camera = (OCTANE_LUA / "R2O_Camera.lua").read_text(encoding="utf-8")
        self.assertNotIn("not implemented yet", camera.lower())
        self.assertNotIn("loadfile", camera)
        self.assertIn("current_project.json", camera)
        self.assertIn("camera.json", camera)
        self.assertIn("NT_CAM_THINLENS", camera)
        self.assertIn("getConnectedNode", camera)
        self.assertIn("P_CAMERA", camera)
        self.assertIn("MessageBoxW", camera)
        self.assertNotIn("Keep exactly one", camera)
        self.assertIn("config_root_short", camera)
        self.assertIn("Applied once", camera)
        self.assertIn("@shortcut Ctrl + Q", camera)
        self.assertNotIn("showWindow", camera)
        self.assertNotIn("dispatchGuiEvents", camera)
        self.assertNotIn("sleep_ms", camera)
        self.assertNotIn("void Sleep", camera)
        self.assertNotIn("TIMERPROC", camera)

        shortcuts_txt = (OCTANE_LUA / "R2O_Shortcuts.txt").read_text(encoding="utf-8")
        self.assertIn("R2O_Camera:", shortcuts_txt)
        active = "\n".join(
            ln for ln in shortcuts_txt.splitlines()
            if ln.strip() and not ln.lstrip().startswith("#")
        )
        self.assertIn("Auto_Align_Nodes:", active)
        self.assertIn("Auto_Convert_StdSurf_to_Universal:", active)
        self.assertIn("Auto_PBR_Switch_UV:", active)
        self.assertIn("Auto_PBR_Universal:", active)
        self.assertIn("BatchConnect: Shift+C", active)
        self.assertIn("1.x default", shortcuts_txt)
        batch = (OCTANE_LUA / "BatchConnect.lua").read_text(encoding="utf-8")
        self.assertIn("@shortcut Shift+C", batch)
        self.assertNotIn("octane.gui", batch)
        self.assertNotIn("loadfile", batch)
        self.assertIn("MatchMaterials:", active)
        self.assertNotIn("Ctrl+M", active)
        match = (OCTANE_LUA / "MatchMaterials.lua").read_text(encoding="utf-8")
        self.assertIn("-- @shortcut\n", match)
        self.assertNotIn("Ctrl+M", match)
        self.assertIn("GT_GEOMETRYARCHIVE", match)
        self.assertIn("NT_IN_MATERIAL", match)
        self.assertIn("COMBO_BOX", match)
        self.assertIn("copyFrom", match)
        self.assertNotIn("loadfile", match)
        self.assertNotIn("project.save", match)

        for name in AUTHORING_LUA:
            auto = (OCTANE_LUA / name).read_text(encoding="utf-8")
            self.assertIn("@shortcut", auto, name)
            self.assertIn("R2O_Path.txt", auto, name)
        self.assertIn(
            "octane.gui",
            (OCTANE_LUA / "Auto_Align_Nodes.lua").read_text(encoding="utf-8"),
        )
        self.assertIn(
            "octane.gui",
            (OCTANE_LUA / "Auto_PBR_Universal.lua").read_text(encoding="utf-8"),
        )
        self.assertNotIn("octane.gui", camera)

        setup = (OCTANE_LUA / "__Setup_Shortcuts.lua").read_text(encoding="utf-8")
        self.assertIn("R2O_Shortcuts.txt", setup)
        self.assertIn("@shortcut", setup)
        self.assertNotIn(INSTALL_PATH_MARKER, setup)
        open_sc = (OCTANE_LUA / "__Open_Shortcuts.lua").read_text(encoding="utf-8")
        self.assertIn("R2O_Shortcuts.txt", open_sc)
        self.assertNotIn(INSTALL_PATH_MARKER, open_sc)

        point = (OCTANE_LUA / "R2O_Point.lua").read_text(encoding="utf-8")
        self.assertNotIn("not implemented yet", point.lower())
        self.assertNotIn("loadfile", point)
        self.assertIn("point.json", point)
        self.assertIn("NT_GEO_SCATTER", point)
        self.assertIn("A_TRANSFORMS", point)
        self.assertIn("getSceneGraph", point)
        self.assertIn("scatter(s) on the scene", point)
        self.assertIn("NT_GEO_GROUP", point)
        self.assertIn("R2O_Point_Geometry", point)
        self.assertIn("NT_OUT_GEOMETRY", point)
        self.assertIn("octane.nodegraph.create", point)
        self.assertIn("connectToIx", point)
        self.assertIn("A_PIN_COUNT", point)
        self.assertNotIn("has no pins; this script no longer", point)
        self.assertIn("config_root_short", point)
        self.assertIn("Applied once", point)
        self.assertIn("@shortcut", point)
        self.assertNotIn("Ctrl + Q", point)
        self.assertNotIn("showWindow", point)
        self.assertNotIn("dispatchGuiEvents", point)
        self.assertNotIn("octane.gui", point)

        rollback = (OCTANE_LUA / "R2O_Point_Rollback.lua").read_text(encoding="utf-8")
        self.assertNotIn("loadfile", rollback)
        self.assertIn("octane.gui.showDialog", rollback)
        self.assertIn("FILE_DIALOG", rollback)
        self.assertIn("browseDirectory = false", rollback)
        self.assertIn("point.json was not changed", rollback)
        self.assertIn("@shortcut", rollback)
        self.assertIn("R2O_Point_Rollback:", shortcuts_txt)

    def test_model_swap_script(self):
        model = (OCTANE_LUA / "R2O_Update_Model.lua").read_text(encoding="utf-8")
        shortcuts = (OCTANE_LUA / "R2O_Shortcuts.txt").read_text(encoding="utf-8")
        self.assertIn("-- @shortcut Ctrl + U\n", model)
        self.assertIn("\nR2O_Update_Model: Ctrl + U\n", shortcuts)
        self.assertIn('"_waiting"', model)
        self.assertEqual(waiting_path_for("R2O.usdz").name, "R2O_waiting.usdz")
        self.assertIn('arg[1] == "quiet"', model)
        self.assertIn("r2o_models.log", model)
        # 這些遇到中文路徑會失敗；一律走 Windows W 系列
        for banned in ("io.open", "os.rename", "loadfile", "octane.gui", "project.save"):
            self.assertNotIn(banned, model)
        message = (SRC / "rhino" / "commands" / "models.py").read_text(encoding="utf-8")
        self.assertIn("R2O_Update_Model.lua", message)

    def test_connect_script_asks_only_when_needed(self):
        connect = (OCTANE_LUA / "R2O_Connect.lua").read_text(encoding="utf-8")
        shortcuts = (OCTANE_LUA / "R2O_Shortcuts.txt").read_text(encoding="utf-8")
        self.assertIn("-- @shortcut\n", connect)
        self.assertIn("\nR2O_Connect:\n", shortcuts)
        self.assertIn("browseDirectory = true", connect)
        # quiet 給 AI 用，任何視窗都會讓 MCP 停住
        self.assertIn("while #missing > 0 and not QUIET do", connect)
        self.assertNotIn("project.save", connect)
        self.assertFalse((OCTANE_LUA / "R2O_Model.lua").exists())

    def test_camera_command_mentions_perspective(self):
        text = (SRC / "rhino" / "commands" / "camera.py").read_text(encoding="utf-8")
        self.assertIn("IsPerspectiveProjection", text)
        self.assertIn("write_current_project_pointer", text)
        self.assertIn("CameraThrottleGate", text)

    def test_point_command_scans_r2o_prefix(self):
        text = (SRC / "rhino" / "commands" / "point.py").read_text(encoding="utf-8")
        self.assertIn("POINT_LAYER_PREFIX", text)
        self.assertIn("write_current_project_pointer", text)
        self.assertIn("identity_xform_at_point", text)
        self.assertIn("block_xform_from_rhino_matrix", text)
        self.assertIn("publish_keeping_previous", text)
        self.assertIn("point_log_path", text)
        paths = (SRC / "foundation" / "paths.py").read_text(encoding="utf-8")
        self.assertIn("r2o_point.log", paths)

    def test_models_command_exports_usdz(self):
        text = (SRC / "rhino" / "commands" / "models.py").read_text(encoding="utf-8")
        self.assertIn("R2O.usdz", text)
        self.assertIn("promote_material_bindings_usdz", text)
        self.assertIn("layer_material_names", text)
        self.assertIn("plan_layer_export", text)
        self.assertIn("path_alias", text)
        self.assertIn("publish_keeping_previous", text)
        self.assertIn("_-Export", text)
        self.assertIn("ExportSelected", text)
        self.assertIn("GetMeshParameters", text)
        self.assertIn("Detailed Mesh Settings", text)
        self.assertNotIn("ExportUsdDialog", text)
        self.assertIn("ToDictionary", text)
        self.assertNotIn("System.Windows.Forms", text)
        self.assertNotIn("UITimer", text)
        self.assertNotIn("RhinoApp.Idle", text)
        self.assertNotIn('status="deferred"', text)
        self.assertIn("use_rhino9_runtime", text)
        self.assertIn("pack_usda_as_usdz", text)
        self.assertNotIn("_-Save", text)
        self.assertIn("write_current_project_pointer", text)
        self.assertIn("doc.Modified", text)
        self.assertIn("GetPersistentVisibility", text)
        self.assertIn("SetPersistentVisibility", text)
        self.assertIn("GetPersistentLocking", text)
        self.assertIn("SetPersistentLocking", text)
        self.assertIn("AutoSaveEnabled", text)
        self.assertIn("plan_layer_restore", text)
        self.assertIn("layer.IsVisible", text)
        self.assertIn("layer.IsLocked", text)
        self.assertIn("pick_layer_path", text)
        self.assertIn("Exclude Token", text)
        self.assertIn("rhino_export_target", text)
        self.assertIn("DEFAULT_LAYER_EXCLUDE_TOKEN", text)
        self.assertNotIn("GetLayer", text)
        export_cmd = (SRC / "foundation" / "export_cmd.py").read_text(encoding="utf-8")
        self.assertNotIn("windows_short_path", export_cmd)
        self.assertIn("gettempdir", export_cmd)
        self.assertIn("export_name", export_cmd)
        picker = (SRC / "rhino" / "ui" / "layer_picker.py").read_text(encoding="utf-8")
        self.assertIn("pick_layer_path", picker)
        self.assertIn("TreeGridView", picker)
        self.assertIn("use_rhino9_runtime", picker)
        self.assertIn("ScaleHeight", picker)

        entry = (ENTRYPOINTS / "ROModels.py").read_text(encoding="utf-8")
        self.assertIn('"waiting"', entry)
        self.assertNotIn("Close Octane and reopen", entry)
        self.assertIn("Rhino material name", entry)
        self.assertIn("reconnected once", entry)
        self.assertIn("Reload mesh", entry)
        self.assertIn("Load new mesh", entry)
        self.assertNotIn("File > Replace", entry)

    def test_objects_command_exports_usdz(self):
        text = (SRC / "rhino" / "commands" / "objects.py").read_text(encoding="utf-8")
        self.assertIn("next_objects_path", text)
        self.assertIn("promote_material_bindings_usdz", text)
        self.assertIn("layer_material_names", text)
        self.assertIn("_prepare_export_visibility", text)
        self.assertIn("_restore_document", text)
        self.assertIn("path_alias", text)
        self.assertIn("Select objects to export first", text)
        self.assertNotIn("_-Save", text)
        self.assertNotIn("MoveObject", text)
        self.assertNotIn("GetObjects", text)
        self.assertNotIn("map_block_stems", text)
        entry = (ENTRYPOINTS / "ROObjects.py").read_text(encoding="utf-8")
        self.assertIn("Reload mesh", entry)
        self.assertIn("standalone component", entry)
        self.assertNotIn("Close Octane and reopen", entry)

    def test_open_health_modules_compile(self):
        py_compile.compile(str(SRC / "foundation" / "health.py"), doraise=True)
        py_compile.compile(str(SRC / "foundation" / "docs.py"), doraise=True)
        py_compile.compile(str(SRC / "rhino" / "commands" / "open.py"), doraise=True)
        open_py = (SRC / "rhino" / "commands" / "open.py").read_text(encoding="utf-8")
        order = ("Open Config", "Open live", "Open models", "Open Docs")
        found = [open_py.find('"{}"'.format(name)) for name in order]
        self.assertTrue(all(i > 0 for i in found), found)
        self.assertEqual(found, sorted(found))
        self.assertNotIn('Text = "Close"', open_py)
        entry = (ENTRYPOINTS / "ROOpen.py").read_text(encoding="utf-8")
        self.assertIn("run_open", entry)
        self.assertIn("_CMD = \"ROOpen\"", entry)

    def test_layer_restore_writes_current_state_without_touching_parents(self):
        if str(SRC) not in sys.path:
            sys.path.insert(0, str(SRC))
        from rhino.commands.models import plan_layer_restore

        def as_map(records):
            planned = plan_layer_restore(records)
            return planned, {key: (visible, locked) for key, visible, locked in planned}

        _order, flat = as_map(
            [
                ("A", None, True, False),
                ("B", None, True, True),
                ("C", None, False, False),
                ("D", None, False, True),
            ]
        )
        self.assertEqual(flat["A"], (True, False))
        self.assertEqual(flat["B"], (True, True))
        self.assertEqual(flat["C"], (False, False))
        self.assertEqual(flat["D"], (False, True))

        hidden_order, hidden = as_map(
            [
                ("child", "parent", True, False),
                ("parent", None, False, False),
            ]
        )
        self.assertEqual(hidden["parent"], (False, False))
        self.assertIsNone(hidden["child"][0])
        self.assertEqual(hidden["child"][1], False)
        self.assertLess(
            [key for key, _visible, _locked in hidden_order].index("parent"),
            [key for key, _visible, _locked in hidden_order].index("child"),
        )

        _locked_order, locked = as_map(
            [
                ("child", "parent", True, False),
                ("parent", None, True, True),
            ]
        )
        self.assertEqual(locked["parent"], (True, True))
        self.assertEqual(locked["child"][0], True)
        self.assertIsNone(locked["child"][1])

        _deep_order, deep = as_map(
            [
                ("child", "parent", True, False),
                ("parent", "grand", True, False),
                ("grand", None, False, True),
            ]
        )
        self.assertEqual(deep["grand"], (False, True))
        self.assertIsNone(deep["parent"][0])
        self.assertIsNone(deep["parent"][1])
        self.assertIsNone(deep["child"][0])
        self.assertIsNone(deep["child"][1])
