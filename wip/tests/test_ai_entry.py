# -*- coding: utf-8 -*-
"""AI 入口：不開視窗、缺答案不寫入，說明檔與程式一致。"""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

WIP = Path(__file__).resolve().parents[1]
SRC = WIP / "src"
if str(SRC) not in sys.path:
    sys.path.insert(0, str(SRC))

from foundation.ai_core import Command, NeedsInput, execute, question
from foundation.result import Result
from rhino import ai

GUIDES = [WIP / "docs" / "ai" / name for name in ("AI_GUIDE_TW.md", "AI_GUIDE.md")]


def _need(layer=None):
    if not layer:
        raise NeedsInput(question("layer", "Which layer?", ["A", "B"], suggested="B"))
    return Result.success("done " + layer, data="x.3dm")


def _boom():
    raise ValueError("bad")


CASES = (
    Command("RONeed", "", _need, {"layer": ""}),
    Command("ROBlock", "", lambda: Result.blocked("Save first")),
    Command("ROBoom", "", _boom),
)


class ExecuteTests(unittest.TestCase):
    def test_missing_answer_returns_question(self):
        reply = execute(CASES, "RONeed", {})
        self.assertEqual((reply["ok"], reply["status"]), (False, "needs_input"))
        self.assertEqual(
            reply["questions"],
            [{"answer": "layer", "message": "Which layer?", "options": ["A", "B"], "suggested": "B"}],
        )

    def test_success_ignores_case_and_returns_data(self):
        reply = execute(CASES, "roneed", {"layer": "A"})
        self.assertEqual((reply["ok"], reply["status"], reply["data"]), (True, "ok", "x.3dm"))

    def test_unknown_names_run_nothing(self):
        self.assertIn("RONeed", execute(CASES, "RONope", {})["message"])
        reply = execute(CASES, "RONeed", {"layr": "A"})
        self.assertEqual(reply["status"], "failed")
        self.assertIn("Nothing was run", reply["message"])

    def test_waiting_is_not_ok(self):
        case = Command("ROWait", "", lambda: Result.waiting("Run the script"))
        reply = execute((case,), "ROWait", {})
        self.assertEqual((reply["ok"], reply["status"]), (False, "waiting"))

    def test_blocked_and_errors_never_raise(self):
        self.assertEqual(execute(CASES, "ROBlock", {})["status"], "blocked")
        self.assertEqual(execute(CASES, "ROBoom", {})["status"], "failed")


class GuideTests(unittest.TestCase):
    def test_guides_list_every_command_and_answer(self):
        for path in GUIDES:
            text = path.read_text(encoding="utf-8")
            for name, item in ai.commands().items():
                self.assertIn("| `{}` |".format(name), text, path.name)
                for answer in item["answers"]:
                    self.assertIn("`{}`".format(answer), text, path.name)

    def test_guides_have_matching_structure(self):
        shapes = []
        for path in GUIDES:
            lines = path.read_text(encoding="utf-8").splitlines()
            shapes.append(
                (
                    [line.split(" ")[0] for line in lines if line.startswith("#")],
                    sum(line.startswith("|") for line in lines),
                )
            )
        self.assertEqual(shapes[0], shapes[1])

    def test_guides_name_real_octane_scripts(self):
        import re

        scripts = {path.name for path in (SRC / "octane" / "entrypoints").glob("*.lua")}
        for path in GUIDES:
            named = set(re.findall(r"\b\w+\.lua\b", path.read_text(encoding="utf-8")))
            self.assertTrue(named)
            self.assertLessEqual(named, scripts, path.name)

    def test_every_octane_script_hands_the_guide_to_ai_first(self):
        """判斷要在任何動作之前，每支相同；會開視窗的腳本加了 quiet 也不執行。"""
        blocks = set()
        for path in sorted((SRC / "octane" / "entrypoints").glob("*.lua")):
            text = path.read_text(encoding="utf-8")
            before, rest = text.split("-- AI 經 MCP 執行時只交出操作說明", 1)
            self.assertFalse(
                [line for line in before.splitlines() if line.strip() and not line.startswith("--")],
                path.name,
            )
            block, body = rest.split("\nend\n\n", 1)
            opens = "MessageBoxW(" in body or "octane.gui" in body
            handles_quiet = 'arg[1] == "quiet"' in body
            first = 'SCRIPT_FILE, OPENS_WINDOWS = "{}", {}'.format(
                path.name, "true" if opens and not handles_quiet else "false"
            )
            self.assertIn(first, block, path.name)
            blocks.add(block.replace(first, ""))
        self.assertEqual(len(blocks), 1)

    def test_octane_guide_file_is_packaged_beside_the_lua_folder(self):
        build = (WIP / "packaging" / "g02-spike" / "build.ps1").read_text(encoding="utf-8")
        self.assertIn("octane\\ai_guide.lua", build)
        text = (SRC / "octane" / "ai_guide.lua").read_text(encoding="utf-8")
        for topic, stem in ai.HELP_TOPICS.items():
            self.assertIn('{} = "{}"'.format(topic, stem), text)

    def test_guide_tells_ai_how_to_answer_questions(self):
        """使用者可以直接問 AI：說明要列出每個主題，README 要有取得說明的提示句。"""
        for path, heading in zip(GUIDES, ("## 9. 使用者問怎麼用時", "## 9. When the user asks")):
            text = path.read_text(encoding="utf-8")
            section = text[text.index(heading):]
            for topic in ai.HELP_TOPICS:
                self.assertIn('ai.guide("{}"'.format(topic), section)
            for page in ("discussions", "issues"):
                self.assertIn("LoopFlow_Rhino-to-Octane-Sync/" + page, section)
        for name in ("README_zh-TW.md", "README.md"):
            self.assertIn("`ROOpen`", (WIP.parent / name).read_text(encoding="utf-8").split("MCPStart")[1])

    def test_guide_topics_and_language(self):
        self.assertTrue(ai.guide().startswith("# LoopFlow R2O：給 AI"))
        self.assertTrue(ai.guide(language="en").startswith("# LoopFlow R2O: instructions"))
        for topic in ai.HELP_TOPICS:
            self.assertNotEqual(ai.guide(topic), ai.guide(topic, "en"))
            self.assertNotIn("not found", ai.guide(topic))
        self.assertIn("overview", ai.guide("nope"))


class CommandLineTests(unittest.TestCase):
    def test_guide_connects_to_the_lib_folder_the_build_ships(self):
        """Rhino 執行過指令才會解開 libs，所以說明不能依賴它。"""
        build = (WIP / "packaging" / "g02-spike" / "build.ps1").read_text(encoding="utf-8")
        self.assertIn('Join-Path $Stage "lib"', build)
        for name in ("AI_GUIDE_TW.md", "AI_GUIDE.md"):
            guide = (WIP / "docs" / "ai" / name).read_text(encoding="utf-8")
            self.assertIn('version, "lib", "rhino", "ai_connect.py"', guide)
            self.assertNotIn('"libs"', guide)

    def test_packaged_commands_open_no_error_window_for_ai(self):
        for path in sorted((WIP / "packaging" / "g02-spike" / "commands").glob("*.py")):
            text = path.read_text(encoding="utf-8")
            handler = text[text.index("err = traceback.format_exc()"):]
            self.assertLess(
                handler.index("CommandWindowCaptureEnabled"), handler.index("MessageBox"), path.name
            )

    def test_every_packaged_command_stops_for_ai_before_running(self):
        folder = WIP / "packaging" / "g02-spike" / "commands"
        files = sorted(folder.glob("RO*.py"))
        self.assertTrue(files)
        for path in files:
            text = path.read_text(encoding="utf-8")
            self.assertLess(text.index("if called_by_ai()"), text.index("sync_user_assets(src_root"))

    def test_packaged_commands_report_the_same_states_as_entrypoints(self):
        for path in sorted((WIP / "packaging" / "g02-spike" / "commands").glob("RO*.py")):
            entry = (SRC / "rhino" / "entrypoints" / path.name).read_text(encoding="utf-8")
            packaged = path.read_text(encoding="utf-8")
            body = entry[entry.index("def main"):entry.index('if __name__')]
            for line in body.splitlines():
                line = line.strip()
                if line.startswith(("if ", "elif ", "result =")):
                    self.assertIn(line, packaged, path.name)

    def test_people_are_not_stopped_outside_rhino(self):
        self.assertFalse(ai.called_by_ai())

    def test_notice_contains_runnable_code(self):
        notice = ai.command_line_notice("ROModels")
        code = notice.split("\n\n", 1)[1]
        compile(code, "notice", "exec")
        self.assertIn("ai_connect.py", code)


class TwoProductsTests(unittest.TestCase):
    """R2B 與 R2O 的模組同名；同一段程式交替呼叫時，各自要用自己的模組。"""

    def test_products_can_be_called_in_turn(self):
        import runpy
        import shutil
        import sys
        import tempfile

        def own_modules():
            return {
                name: module
                for name, module in sys.modules.items()
                if name.split(".")[0] in ("rhino", "foundation")
            }

        saved_modules, saved_path = own_modules(), list(sys.path)
        source = WIP / "src" / "rhino"
        with tempfile.TemporaryDirectory() as tmp:
            try:
                products = {}
                for name in ("one", "two"):
                    root = Path(tmp) / name / "rhino"
                    (root / "entrypoints").mkdir(parents=True)
                    (root / "commands").mkdir()
                    for folder in (root, root / "commands"):
                        (folder / "__init__.py").write_text("", encoding="utf-8")
                    shutil.copy(source / "ai_connect.py", root)
                    shutil.copy(source / "entrypoints" / "_isolate.py", root / "entrypoints")
                    (root / "commands" / "only_{}.py".format(name)).write_text(
                        "NAME = {!r}".format(name), encoding="utf-8"
                    )
                    (root / "ai.py").write_text(
                        "def prepare(): pass\n"
                        "def status(doc=None):\n"
                        "    from rhino.commands.only_{0} import NAME\n"
                        "    return NAME\n"
                        "run = commands = guide = status\n".format(name),
                        encoding="utf-8",
                    )
                    products[name] = runpy.run_path(str(root / "ai_connect.py"))["ai"]
                for name in ("one", "two", "one", "one", "two"):
                    self.assertEqual(products[name].status(), name)
                    self.assertEqual(products[name].run(), name)
            finally:
                for name in own_modules():
                    del sys.modules[name]
                sys.modules.update(saved_modules)
                sys.path[:] = saved_path


if __name__ == "__main__":
    unittest.main()
