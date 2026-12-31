# -*- coding: utf-8 -*-
"""ROReMaterials：依圖層路徑重新命名材質（只改名稱）。"""
from __future__ import annotations

import importlib.util
import os

_CMD = "ROReMaterials"


def _prepare_src() -> str:
    here = os.path.dirname(os.path.abspath(__file__))
    spec = importlib.util.spec_from_file_location(
        "_loopflow_isolate",
        os.path.join(here, "_isolate.py"),
    )
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod.isolate_from_entrypoint(__file__)


def main() -> None:
    _prepare_src()

    import rhinoscriptsyntax as rs  # type: ignore

    from rhino.commands.re_materials import run_re_materials

    result = run_re_materials()
    msg = "{} [{}] {}".format(_CMD, result.status, result.message)
    print(msg)
    if result.status in ("blocked", "fail"):
        rs.MessageBox(result.message, title=_CMD)


if __name__ == "__main__":
    main()
