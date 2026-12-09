[繁體中文版](./README_zh-TW.md)

An open-source workflow automation tool developed by **蔡智聿 (Chihyu Tsai)**. [https://intro.chihyu-tsai.com](https://intro.chihyu-tsai.com)

---

# LoopFlow｜Rhino to Octane Sync

Push Rhino models, cameras, and point positions one way into OctaneRender. You stay in control of every step; LoopFlow only writes what you ask for.

Rhino installs as a single `.yak`. A formal product command copies the Octane Lua pack to `Documents\LoopFlow\Rhino to OctaneRender Sync\lua`.

## Features

- **Model sync** — Export a clean USDZ from the working Rhino file. Load it once in Octane and wire materials; later updates are quit-and-reopen, not Reload mesh. Material and layer-node names keep only letters, digits, and underscores; any other character becomes `_`.
- **Selected objects** — Export the current selection as a stamped USDZ and load it yourself as a component.
- **Camera sync** — Write the active Rhino viewport. Octane applies it once to the camera connected to the Render Target, whether the Thin Lens is outside the node or still inside it.
- **Point alignment** — Points and Blocks on `R2O::` layers become Scatter nodes inside the `R2O_Point` node graph, auto-wired to `R2O_Point_Geometry`. Each apply lines those Scatter nodes up left to right by name. Wire the graph’s geometry output into the scene. Lights and furniture proxies stay on each Scatter input. Publishing points again keeps the previous `point.json` in the same folder. `R2O_Point.lua` applies the latest file. `R2O_Point_Rollback.lua` can apply an older file without rewriting `point.json`.

Each channel is independent. Authoring scripts in Octane are extras and are not part of sync.

Full command notes: [documentation](./docs/README.md).

## Quick start

- [Tutorial playlist](https://www.youtube.com/playlist?list=PLiJmu8T_uzJKBQ9LUzSmd7_OHV5fYjzII) (not every video is updated yet)

### Installation

**Rhino**

1. Open Rhino 8 or Rhino 9 and run `PackageManager`.
2. Search for **`loopflow Rhino to OctaneRender Sync`** and install.
3. Or download `loopflow-rhino-to-octanerender-sync-2.1.5-rh8_0-win.yak` from [Releases](https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-Octane-Sync/releases) and install from file.
4. **Quit Rhino completely and reopen it.**
5. Use the **LoopFlow R2O** toolbar. If it does not appear: **Tools → Options → Plug-ins**, enable **LoopFlow R2O**. If it still does not show, type `ROOpen` once.

Any formal command (toolbar or `ROOpen`) copies the Lua pack to `Documents\LoopFlow\Rhino to OctaneRender Sync\lua`. If that default folder is missing (for example you moved it), the command copies it again. After you install a new version, that command empties this lua folder and copies the official files from the package, including `R2O_Shortcuts.txt`. The same version does nothing while the folder is still there. If you edited hotkeys, set them again after the upgrade.

**Octane**

1. Run any Rhino product command so Lua appears in `Documents\LoopFlow\Rhino to OctaneRender Sync\lua`.
2. That folder includes `Set_Octane_Script_Directory.txt` (English then Chinese).
3. **File → Preferences → Directories and caching → Default locations → Script directory**, point at that `lua` folder (or any full copy you moved; keep the pack together).
4. Restart Octane. Scripts appear under **Script**.
5. Run `__Setup_Shortcuts.lua`, then rescan the script folder.

## Basic workflow

1. Save the `.3dm` (unpublished files cannot publish).
2. Run `ROOpen` to check the config folder and last-good times.
3. For models, run `ROModels` (with materials) or `ROObjects` (selection).
4. For camera or points, write from Rhino, then run the matching Lua once in Octane.
5. After another Models export, the previous file stays beside it as `R2O_YYMMDD_HHMMSS.usdz`. Octane still uses the unstamped `R2O.usdz`: quit and reopen. Do not Reload / Load new mesh.

Every step is started by you. If one channel fails, rerun that channel. You do not have to rebuild the whole scene.

## System requirements

- **Rhino 8 and Rhino 9** (Windows). Both install the same package. `rh8_0` in the filename is the package tag; Rhino 9 installs this file too.
- **OctaneRender Studio+ 2026.6** (current acceptance)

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
