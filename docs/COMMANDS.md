# LoopFlow R2O commands

> Do not mix old toolbars, packages, or Octane Lua in the same project.
>
> Workflow logic: [user guide](./USER_GUIDE.md). Command names are the Rhino command-line names (no spaces), for example `ROModels`.
>
> Rhino dialogs are English. Octane Lua files stay named `R2O_*.lua`.

## Project folder

Save the `.3dm` first. **That folder is the work folder.** Exchange files live in `_LoopFlow_Config/loopflow_R2O/` next to it. You can move the whole pack to another disk or computer without editing absolute paths.

## Quick index

| Stage | Rhino | Octane | In one line |
|---|---|---|---|
| Open | `ROOpen` | (none) | Config root, last-good times, folders, this documentation |
| Main model | `ROModels` | Load / quit-and-reopen `R2O.usdz` | Layer export of textured USDZ |
| Selection | `ROObjects` | Load stamped USDZ yourself | Current selection → stamped USDZ |
| Camera | `ROCamera` / `ROCameraPush` | `R2O_Camera.lua` (Ctrl+Q) | Active view → `live/camera.json`, apply once |
| Points | `ROPoint` | `R2O_Point.lua`; older file via `R2O_Point_Rollback.lua` | Points / Blocks on `R2O::` → `live/point.json`. The next publish keeps `point_timestamp.json` |
| Shading extras | (none) | Authoring Auto scripts; `BatchConnect` | Align nodes, convert Universal, build PBR, switch UV; connect selected sources to same-type targets |

Toolbar, four buttons, left / right click:

| Button | Left hover | Left command | Right hover | Right command |
|---|---|---|---|---|
| 1 | R2O Config | `ROOpen` | — | — |
| 2 | R2O Model (button face: R2O Models) | `ROModels` | R2O Objects | `ROObjects` |
| 3 | R2O Camera | `ROCamera` | R2O Camera Push | `ROCameraPush` |
| 4 | R2O Point | `ROPoint` | — | — |

## Contents

[01 Open and docs](#01-open-and-docs) · [02 Main model](#02-main-model) · [03 Selected objects](#03-selected-objects) · [04 Camera](#04-camera) · [05 Points](#05-points) · [06 Octane Lua](#06-octane-lua) · [07 Authoring](#07-authoring) · [08 Do not](#08-do-not)

---

## 01 Open and docs

**Command:** `ROOpen`

Run after the file is saved. An English Health window appears, four equal-width buttons left to right:

- **Open Config** — `_LoopFlow_Config/loopflow_R2O/`
- **Open live** — camera / point JSON
- **Open models** — `R2O.usdz` and selection files
- **Open Docs** — this GitHub documentation entry

The summary lists the config-root path and last-good times for Camera / Point / Models / Objects. An unsaved file is blocked.

Octane has no matching Health panel yet.

---

## 02 Main model

**Command:** `ROModels`

Export the clean USDZ for Octane’s main sync (**with materials**).

1. The file must be saved.
2. Optional exclude mark (default `//`; empty = none). Layer paths that contain this text are skipped.
3. Pick layers to export (including children; the list scrolls). Rhino 8 can expand the list. Rhino 9 shows only the top layer; the sublayers of that choice are still exported.
4. Check geometry types. The same Rhino window remembers the last successful set. The first time, Point / Curve start unchecked. On Rhino 9, Detailed Mesh Settings opens next and the USD options stay at their defaults. Canceling that mesh dialog does not write a file.
5. On success, `models/R2O.usdz` is written. Failure does not replace the last good file. The source Rhino file is restored.

Hidden or locked objects are exported too. The source `.3dm` is **not** auto-saved. Afterwards, layer visibility and lock, and object hide and lock, return to what they were.

Octane has **no** Models script. Load this `R2O.usdz` once and wire materials. Sockets = Rhino **material names**; the same name on different layers or objects is one socket. When you run `ROModels` again and overwrite the same file, **do not** Reload mesh / Load new mesh; **quit Octane and reopen**. Linked USDZ then follows. Studio+ 2026.6 still needs that quit-and-reopen (confirmed 2026-11-06). The earlier confirmation was 2026.4.

The first export that switches sockets to the material name needs each Universal material wired once. Later exports with the same name keep that wire. A layer with no material uses its full layer path. Material and leaf-node names keep only letters, digits, and underscores; any other character becomes `_`. A `_2` suffix appears only when two names collapse to the same text. Any other character in those names does not create an Octane material input.

Renaming a Rhino material makes a new socket. Old wiring will not match.

---

## 03 Selected objects

**Command:** `ROObjects`

Export the **current selection** as a USDZ for Octane to load as a component.

- New file each time: `models/R2O_Objects_YYYYMMDD_HHMMSS.usdz`. Old files are kept.
- **Select first**; nothing selected is blocked.
- Not limited to Blocks; **origin is not moved**.
- Visibility, lock, and material sockets follow the main-model export. Afterwards the file returns to its previous state and is not auto-saved.

Keep asset Blocks under `USD::` (not `R2O::`) so point sync does not pick them up.

Octane has **no** Objects script. Load this new USDZ yourself. Do not Reload / Load new mesh.

Do not use `R2O.usdz` as a component file, and do not treat a stamped file as the main model you quit-and-reopen.

---

## 04 Camera

**Commands:** `ROCamera` (keep writing on/off), `ROCameraPush` (once)

- Uses the active perspective viewport; not perspective → stop
- File must be saved
- Writes `live/camera.json`
- Run `ROCamera` again to stop writing

Octane: run `R2O_Camera.lua` (default Ctrl+Q). **Applies the current file once and stops.** It does not keep following. It writes the camera connected to the only Render Target, whether that Thin Lens is expanded or still inside the node. Success does not show a dialog. A dialog appears only when it cannot apply. After you orbit in Rhino, press Ctrl+Q again.

---

## 05 Points

**Command:** `ROPoint`

Scans **Points and Blocks on `R2O::` child layers** (including nested, hidden, and locked). Do not put points on the parent `R2O` itself. Asset Blocks under `USD::` are not scanned.

**Rhino layers**

| Layer | Put | Synced? |
|---|---|---|
| `R2O` (root) | No Points / Blocks | No |
| `R2O::LT_Points::Downlight` | Points | Yes; type follows the full layer path |
| `R2O::FUR_Points::Sofa_A` | Blocks | Yes; includes transform |

Writes `live/point.json`. The next publish keeps the previous file beside it as `point_YYMMDD_HHMMSS.json`. The list is `r2o_point.log` in the config root.

Octane: run `R2O_Point.lua` (no default hotkey) to apply the latest `point.json`. **Applies once and stops.** For an older file, run `R2O_Point_Rollback.lua` (no default hotkey). The file window opens in `live/`. Choosing `point.json` or a stamped file applies that copy and does not rewrite `point.json`. Run `R2O_Point.lua` again to return to the latest. Scatter nodes (prefix `R2O_Point_`) and `R2O_Point_Geometry` live inside the `R2O_Point` node graph. Wire that graph’s geometry output into the scene. Each apply, including a re-import, places the managed Scatter nodes left to right by name. `R2O_Point_Geometry` stays put, and wires that are already connected are left alone. Light and furniture proxies stay on each Scatter input and are not torn down. If you delete a type in Rhino and apply again, matching managed nodes are removed.

Blocks meant for Scatter: place them correctly in world space first, then make the Block with the world origin as the insertion point.

---

## 06 Octane Lua

Lua is **not** one copy per project. After a formal Rhino command, the default is `Documents\LoopFlow\Rhino to OctaneRender Sync\lua`. If that default folder is missing, the next command copies it back. You can put the whole pack anywhere as long as Octane’s Script directory points there. The hotkey table `R2O_Shortcuts.txt` lives next to the scripts. That folder also has `Set_Octane_Script_Directory.txt` (English then Chinese). After a yak upgrade, this lua folder is emptied and refilled with the official files, including the hotkey table.

1. Octane: **File → Preferences → Directories and caching → Default locations → Script directory**, point at that folder.
2. Restart Octane. Scripts appear under **Script**.
3. To change keys, run `__Open_Shortcuts.lua` and edit the table. Success does not show a dialog.
4. Run `__Setup_Shortcuts.lua`, then rescan the script folder.

| Script | Hotkey | What it does |
|---|---|---|
| `R2O_Camera.lua` | Ctrl+Q | Apply camera once |
| `R2O_Point.lua` | (none) | Apply the latest points once |
| `R2O_Point_Rollback.lua` | (none) | Apply a chosen point JSON; does not rewrite `point.json` |
| `R2O_Open.lua` | — | Empty shell for now |

Main model and selected objects have **no** LiveLink scripts.

---

## 07 Authoring

Shading extras, separate from camera / point sync. Not on the Rhino toolbar. Same lua folder as LiveLink.

| Script | Hotkey | What it does |
|---|---|---|
| `Auto_Align_Nodes` | Alt+A | Align selected nodes and set spacing |
| `Auto_Convert_StdSurf_to_Universal` | Shift+M | Convert materials on selected USDZ nodes to Universal |
| `Auto_PBR_Universal` | Ctrl+Shift+T | Pick a PBR folder and build materials. A Color correction sits in front of the albedo texture and does not change the color by default |
| `Auto_PBR_Switch_UV` | Ctrl+T | Switch UV mode inside those materials |
| `BatchConnect` | Shift+C | Connect selected sources to the matching pin on same-type targets. An isolated source that fits several pins stops |
| `PatternProbe` | (none) | Create or connect a PatternProbe pattern effect for a material |

To use `PatternProbe`, select an unsplit material to copy it as `Name_PT_01` and connect a new node. A material with pattern inputs is rewired. Select one PatternProbe alongside the material to use that node. Pattern values: 0 straight, 1 running bond, 2 third bond, 3 quarter bond.

---

## 08 Do not

- Publish before saving
- Reload mesh / Load new mesh after a main-model update (quit and reopen instead)
- Cross `R2O.usdz` and stamped component files onto the other use
- Expect these Octane buttons inside a Blender workflow
- Rename the source `.3dm` or save the work file as an intermediate file just to sync
