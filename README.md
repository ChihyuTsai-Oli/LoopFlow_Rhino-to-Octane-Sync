[繁體中文版](./README_zh-TW.md)

An open-source workflow automation tool developed by [**蔡智聿 (Chihyu Tsai)**](https://intro.chihyu-tsai.com).

---

# LoopFlow｜Rhino to Octane Sync

Push Rhino models, cameras, and point positions one way into OctaneRender. You stay in control of every step; LoopFlow only writes what you ask for.

Rhino installs as a single `.yak`. A formal product command copies the Octane Lua pack to `Documents\LoopFlow\Rhino to OctaneRender Sync\lua`.

[Explore the design concept and use cases on ATLAS](https://chihyu-tsai.com/loopflow/r2o/).

## Features

- **Model sync** — Export a clean USDZ from the working Rhino file. After Octane loads the USDZ, wire materials. When the model changes, export again from Rhino and run `R2O_Update_Model.lua` in Octane to switch to the new model. Connected materials stay in place, and Octane can stay open.
- **Material naming** — `ROReMaterials` creates and names materials from Rhino layer names in one run without changing their appearance. Material inputs in Octane use the same names.
- **Selected objects** — Export the current selection as a stamped USDZ and load it yourself as a component.
- **Camera sync** — Write the active Rhino viewport. Octane applies it once to the camera connected to the Render Target, whether the Thin Lens is outside the node or still inside it.
- **Point alignment** — Bring light and furniture positions from Rhino into Octane to align the scene. `R2O_Connect.lua` then connects your USD files by name. You can also apply previously published points.

Each channel is independent. Authoring scripts in Octane are extras, such as applying one design option's materials to the others, and are not part of sync.

Full command notes: [LoopFlow R2O Navigation](./docs/README.md).

## Quick start

Install **loopflow Rhino to OctaneRender Sync** through `PackageManager` in Rhino 9, then restart Rhino. Run `ROOpen` once. Point Octane's **Script directory** to Documents\LoopFlow\Rhino to OctaneRender Sync\lua, restart Octane, and run `__Setup_Shortcuts.lua`.

You can also download the latest `.yak` from [Releases](https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-Octane-Sync/releases/latest) and install from file.

[Overview](./docs/USER_GUIDE.md) · [Commands](./docs/COMMANDS.md) · [Tutorials](https://www.youtube.com/playlist?list=PLiJmu8T_uzJKBQ9LUzSmd7_OHV5fYjzII)

## Working with AI

Starting with 2.2.0, an AI can run R2O features in Rhino 9 through MCP and answer questions. When it is also connected to Octane, it can update the model, points, and camera there for you.

- **Operating**: when information is missing, the AI asks you first. It does not open windows or decide for you
- **Questions and lessons**: ask how a feature works or what to watch out for, or have the AI teach you step by step with your own file

To get started:

1. In Rhino 9, install McNeel's `Rhino-MCP-Platform` from `PackageManager`, then follow the [official instructions](https://mcneel.github.io/RhinoAI/) to connect your AI. To let the AI operate Octane, connect the MCP of Octane to the same AI as well.
2. Open a copy of your project the first time, and run `MCPStart` in Rhino.
3. Give the AI the prompt below.

**In every new AI conversation, first have the AI run any R2O command, or any of the Octane scripts.** Connecting through MCP does not give the AI the guide. Running one does. The feature itself does not run and your files are not touched. Once the AI has the guide, ask your questions or have it work for you. Your own work is not affected.

> Use MCP to run `ROOpen` in the Rhino I have open, get the LoopFlow R2O guide for AI, and follow it. Start by telling me the current project status. Do not change anything.

If the AI is only connected to Octane, replace "run `ROOpen` in the Rhino I have open" with "run `R2O_Open.lua` in Octane" (the script is in `Documents\LoopFlow\Rhino to OctaneRender Sync\lua`).

If your AI cannot connect at all, give it `Documents\LoopFlow\Rhino to OctaneRender Sync\AI_GUIDE.md` and you can still ask about features. If the file is missing, click any toolbar button once and it appears.

You can then say:

- "Update the `Model` layer in Octane, and tell me first what will change."
- "I changed the model in Rhino. Why is Octane still the same?"
- "What is the difference between `ROModels` and `ROObjects`?"
- "I am new to R2O. Teach me, starting with sending my first model."

## System requirements

- **Rhino 9** (Windows). Rhino 8 can install the same package but is no longer tested; report problems in Issues. `rh8_0` in the filename is the package tag; Rhino 9 installs this file too.
- **OctaneRender 2027.1** (current acceptance)

Rhino dialogs are English. This page is English; a Traditional Chinese edition is linked above.

## What changed from older versions

Do not mix old toolbars, packages, or Octane Lua in the same project.

## Support

- [Discussions](https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-Octane-Sync/discussions): ask questions and share your experience
- [Issues](https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-Octane-Sync/issues): report bugs or suggest improvements
- [Changelog](./CHANGELOG.md): review released changes

LoopFlow is a solo project by an architect and interior designer. AI assists with code and documentation; workflow, design decisions, and production checks stay with the author.

Response times vary with project workload.

## Related projects

- [LoopFlow｜Semi-automated Design](https://github.com/ChihyuTsai-Oli/LoopFlow)
- [LoopFlow｜Rhino to Blender Sync](https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-Blender-Sync)
- [LoopFlow｜Rhino to MEP Sync](https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-MEP-Sync)
- [LoopFlow｜R2X Toolbar](https://github.com/ChihyuTsai-Oli/LoopFlow_R2X)
- [Path Alias](https://github.com/ChihyuTsai-Oli/PathAlias) (optional; a pure-English path when the folder path is not pure English. Download on that page)

## License and credits

Released under the [MIT License](./LICENSE). See [CREDITS](./CREDITS.md).
