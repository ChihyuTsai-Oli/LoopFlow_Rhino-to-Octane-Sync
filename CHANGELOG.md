# Changelog

## [2.2.1] - 2027-01-02

Rhino 工具列的按鈕名稱改為與指令一致：R2O Config 改為 **R2O Open**，R2O Model 改為 **R2O Models**，功能不變。Octane 腳本與材質接線沒有改變。

更新後請完全關閉再開 Rhino，並執行一次 `ROOpen`。更新會換上官方熱鍵表；如果你改過熱鍵，請先記下來。

Button names on the Rhino toolbar now match the commands: R2O Config is now **R2O Open** and R2O Model is now **R2O Models**. They work as before. Octane scripts and material connections are unchanged.

After updating, quit Rhino completely and reopen it, then run `ROOpen` once. The update installs the official hotkey list; if you changed any hotkeys, write them down first.

## [2.2.0] - 2026-12-31

新增 Rhino 指令 `ROReMaterials`（工具列 **R2O ReMaterials**），依圖層名稱一次建立並命名材質。勾選父圖層後，底下所有圖層都會處理；材質只改名稱，外觀不變，執行一次 `Undo` 就能還原。名稱有改變時會列出清單，方便在 Octane 重接。

更新模型不必再關閉 Octane。Rhino 執行 `ROModels` 後，在 Octane 執行新的 `R2O_Update_Model.lua`（預設熱鍵 `Ctrl+U`），就會換成新模型並保留已接好的材質。

新增 Octane 腳本 `R2O_Connect.lua`，依名稱把 `USD` 資料夾裡的檔案接到還沒接的 Scatter。檔案放在別處時可以選擇資料夾，選過並儲存場景後，下次會自動使用。這支腳本沒有預設熱鍵。

點位與相機腳本會先使用 .ocs 旁邊的專案，同時處理多個專案時不會套錯。

可以請 AI 協助使用 R2O。AI 透過 MCP 連上 Rhino 或 Octane，執行任何 R2O 功能都會先取得操作說明，之後可以回答問題、教你使用，或替你送出模型、點位與相機（更新到 Octane 時，也要連上 Octane）。缺少資料時，AI 會先問你。連線方式與提示句見 README 的「可與 AI 協作」。

材質接口的改變：沒有材質的圖層，整個圖層共用一個接口；Block 裡的零件，使用零件自己圖層的材質；子圖層不再被換成父圖層的材質。**舊專案若有這些情況，更新後第一次換模型時，要在 Octane 重接一次材質。** 其他材質名稱沒變的接線會保留。

更新後請完全關閉再開 Rhino，執行一次 `ROOpen`，再到 Octane 重新掃描腳本資料夾。更新會換上官方熱鍵表；如果你改過熱鍵，請先記下來。Rhino 8 可以安裝，但不再測試。

Adds the Rhino command `ROReMaterials` (toolbar: **R2O ReMaterials**), which creates and names materials from layer names in one run. Check a parent layer and every layer below it is processed. Only the names change, not the appearance, and one `Undo` restores everything. When names change, a list shows what to reconnect in Octane.

You no longer need to close Octane to update the model. After running `ROModels` in Rhino, run the new `R2O_Update_Model.lua` in Octane (default hotkey `Ctrl+U`) to switch to the new model and keep the materials you already connected.

Adds the Octane script `R2O_Connect.lua`, which connects files in the `USD` folder to unconnected Scatter nodes by name. You can select another folder when the files are elsewhere; after you save the scene, it is used automatically next time. This script has no default hotkey.

The point and camera scripts use the project next to the .ocs first, so working on several projects no longer mixes them up.

An AI can now help you use R2O. When it connects to Rhino or Octane through MCP and runs any R2O feature, it gets its guide first, and can then answer questions, teach you, or send the model, points, and camera for you (connect Octane as well to update it there). It asks you first when information is missing. For setup and what to say, see "Working with AI" in the README.

Material input changes: a layer without a material now shares one input for the whole layer; parts inside a block use the material of their own layer; child layers no longer take the material of the parent layer. **If an existing project has any of these, reconnect those materials in Octane once, the first time you switch the model after updating.** Other connections stay when the material name has not changed.

After updating, quit Rhino completely and reopen it, run `ROOpen` once, then rescan the script folder in Octane. The update restores the official hotkey table, so note down any hotkeys you changed first. Rhino 8 can install this package but is no longer tested.

## [2.1.8] - 2026-12-28

新增 Octane 腳本 Match Materials，把一個模型的材質一次套到其他設計方案。先選要接收材質的 USDZ 模型，執行後選一個來源模型，材質名稱相同的就會套上。來源已展開的材質由各模型共用；沒有展開的材質各複製一份，可以分別調整。再次執行會用來源重新覆蓋接收模型裡沒有展開的材質，已展開的不變。這支腳本沒有預設熱鍵。

更新後請完全關閉再開 Rhino，執行一次 `ROOpen`，再到 Octane 重新掃描腳本資料夾。更新會換上官方熱鍵表；如果你改過熱鍵，請先記下來。

Adds the Octane script Match Materials, which applies one model's materials to other design options in one run. Select the USDZ models that should receive materials, run the script, then choose one source model. Materials with the same name are applied. Expanded materials in the source are shared by all models; materials that are not expanded are copied, so each model can be adjusted separately. Running it again replaces the materials that are not expanded in the receiving models and leaves expanded ones unchanged. This script has no default hotkey.

After updating, quit Rhino completely and reopen it, run `ROOpen` once, then rescan the script folder in Octane. The update restores the official hotkey table, so note down any hotkeys you changed first.

## [2.1.7] - 2026-12-12

新增 Octane 腳本 Pattern Probe，沒有預設熱鍵。選一個還沒分割的 Auto PBR 材料再執行，會複製成 `名稱_PT_01` 並新建 PatternProbe 接上。已有分割輸入的材料不再複製，直接改接。同時選材料與一顆 PatternProbe，就接到那一顆。Pattern 用數字：0 直縫、1 二分之一錯縫、2 三分之一錯縫、3 四分之一錯縫。Auto PBR 在 albedo 貼圖前加 Color correction，預設不改顏色。打開熱鍵表成功時不再彈窗。不要覆寫 `v2.1.6`。裝完要完全關再開 Rhino。

Adds the Octane script Pattern Probe, with no default hotkey. Select an Auto PBR material that is not yet split, then run it to copy the material as `Name_PT_01` and connect a new PatternProbe. A material that already has pattern inputs is not copied; it is rewired. Selecting a material together with one PatternProbe connects those two. Pattern is a number: 0 straight, 1 running bond, 2 third bond, 3 quarter bond. Auto PBR places a Color correction in front of the albedo texture; the default does not change the color. Opening the shortcut list no longer shows a dialog when it succeeds. Do not overwrite `v2.1.6`. Quit Rhino completely after install.

## [2.1.6] - 2026-12-11

新增 Octane 指令 Batch Connect，預設熱鍵 `Shift+C`。選取來源與同類型目標後執行，把來源接到對應的輸入 Pin。能接上多個 Pin 的來源若沒有同類型父節點，整批停止。全部 Lua 的驗收環境改為 OctaneRender 2027.1。不要覆寫 `v2.1.5`。裝完要完全關再開 Rhino。

Adds the Octane command Batch Connect, default hotkey `Shift+C`. Select sources and same-type targets, then run it to connect each source to the matching input pin. A source that can enter several pins stops the batch when it has no same-type parent. OctaneRender 2027.1 is now the acceptance environment for every Lua script. Do not overwrite `v2.1.5`. Quit Rhino completely after install.

## [2.1.5] - 2026-12-09

`ROPoint` 再次發布時，上一份 `point.json` 留在同一層，檔名是 `point_YYMMDD_HHMMSS.json`。`R2O_Point.lua` 仍只套用最新的 `point.json`。`R2O_Point_Rollback.lua` 可以選舊檔套用，不改寫 `point.json`。不要覆寫 `v2.1.4`。裝完要完全關再開 Rhino。

`ROPoint` keeps the previous `point.json` in the same folder as `point_YYMMDD_HHMMSS.json`. `R2O_Point.lua` still applies only the latest `point.json`. `R2O_Point_Rollback.lua` can apply an older file without rewriting `point.json`. Do not overwrite `v2.1.4`. Quit Rhino completely after install.

## [2.1.4] - 2026-11-30

`ROModels` keeps the previous `R2O.usdz` in the same folder as `R2O_YYMMDD_HHMMSS.usdz`. Octane still reads the file without a stamp. Do not overwrite `v2.1.3`. Quit Rhino completely after install.

## [2.1.1] - 2026-11-14

The first Rhino 9 command finds the package under `packages\9.0`. Rhino 8 still uses `packages\8.0`. Both install the same `rh8_0` file. Do not overwrite `v2.1.0`. Quit Rhino completely after install.

## [2.1.0] - 2026-11-14

Rhino 8 and Rhino 9 install the same `rh8_0` package. On Rhino 9, `ROObjects` and `ROModels` write a USDZ file. `ROModels` lists only the top layer and then opens Detailed Mesh Settings. Choosing that layer still exports its sublayers. Canceling the mesh dialog does not write a file. Do not overwrite `v2.0.16`. Quit Rhino completely after install.

## [2.0.16] - 2026-11-10

Toolbar buttons now have dedicated light and dark SVG artwork for Rhino 8 themes. Do not overwrite `v2.0.15`. Quit Rhino completely after install.

## [2.0.15] - 2026-11-09

Material and layer-node names keep only English letters, digits, and underscores. Every other character becomes `_`. Do not overwrite `v2.0.14`.

## [2.0.14] - 2026-11-08

`R2O_Camera.lua` applies the camera connected to the Render Target. The Thin Lens can sit outside the node or stay inside it. Success does not show a dialog. Do not overwrite `v2.0.13`.

## [2.0.13] - 2026-11-07

Each apply of `R2O_Point.lua` places managed Scatter nodes left to right by name, including a re-import. `R2O_Point_Geometry` stays where it is, and existing wires are left in place. Do not overwrite `v2.0.12`.

## [2.0.12] - 2026-11-07

Leaf layer nodes include the parent layer name, so the same child name under different parents stays separate. Each leaf gets its own material socket, and the exported shader is kept so Octane lists it. After `ROModels` or `ROObjects`, layer visibility and lock return to each layer's own state. The source `.3dm` is not saved. Do not overwrite `v2.0.11`.

## [2.0.11] - 2026-11-06

USD material sockets stay on the Rhino material name, so a later export after geometry edits keeps the Octane wires. Layer names in the USD stay ASCII; two layers that would collapse to the same underscores get `_2`. Confirmed on Rhino 8 and OctaneRender Studio+ 2026.6. The first export after this version needs each Universal wired once. Do not overwrite `v2.0.10`.

## [2.0.10] - 2026-11-04

Point scatters and `R2O_Point_Geometry` pack into the `R2O_Point` node graph. The graph exposes one geometry output (`NT_OUT_GEOMETRY`); wire that into the scene. Adding or deleting Rhino `R2O::` types and applying again updates the graph in place. Do not overwrite `v2.0.9`.

## [2.0.9] - 2026-11-04

Package updates write the Lua stamp from the yak `manifest.yml` version. Updating from 2.0.8 then running any formal command empties the Documents lua folder and copies the official scripts, including the Point Geometry group. Do not overwrite `v2.0.8`.

## [2.0.8] - 2026-11-03

Point scatters connect into one Geometry group named `R2O_Point_Geometry`, so the scene wires that group once. Each scatter input is still where you attach a light or furniture proxy. `ROObjects` starts again after the locked-layer export helpers were renamed. Do not overwrite `v2.0.7`.

## [2.0.7] - 2026-11-03

`ROModels` exports geometry on locked layers, including locked parent layers and layers inside block definitions. Blocks are not exploded. If those objects cannot be selected, the previous `R2O.usdz` is left in place. Do not overwrite `v2.0.6`.

## [2.0.6] - 2026-10-12

The Rhino toolbar is included again and opens on install. **LoopFlow R2X** stays an optional extra toolbar. Do not overwrite `v2.0.5`.

## [2.0.5] - 2026-10-12

This package no longer opens its own Rhino tab. Use the shared **LoopFlow R2X** tab from `loopflow-R2X-Toolbar`. A tab already loaded in Rhino stays until you close it. Do not overwrite `v2.0.4`.

## [2.0.4] - 2026-09-28

Patch release.

- Package Manager listing icon (800×800). Food4Rhino listing was updated separately.

## [2.0.3] - 2026-08-31

Patch release.

- Prefer Package Manager install src over stale `.rhinocode/libs` cache when resolving foundation.
- Formal commands use `find_templates` (not a new import) so an old cache cannot ImportError.

## [2.0.2] - 2026-08-31

Patch release.

- Formal Rhino commands always retry copying Octane Lua into Documents before the per-session `_started` gate.
- Pass package `src_root` into sync; show a MessageBox when yak `templates` are missing (e.g. Script Editor / Git button instead of Package Manager toolbar).

## [2.0.1] - 2026-08-31

Patch release.

- Fix Octane `__Open_Shortcuts.lua` / `__Setup_Shortcuts.lua` when `debug.getinfo` has no `@…lua` path: fall back to `Documents\LoopFlow\Rhino to OctaneRender Sync\lua` and show a MessageBox instead of a silent flash-exit.

## [2.0.0] - 2026-08-31

First public 2.0 release (Rhino yak with Octane Lua). See GitHub Release notes for the full feature set.

## [1.0.0] - 2026-04-28

First public release.

### Rhino-Side Scripts
- **LiveLink_R2O_Models** — One-click USDZ export; preserves layer-based UUID for material continuity across syncs
- **LiveLink_R2O_Camera** — Toggle-based live camera sync; writes LUA data file on every rotation/zoom
- **LiveLink_R2O_Point** — Scans Points and Blocks; exports full transform matrix data for Octane Scatter nodes
- **LiveLink_R2O_Scatter** — Exports selected Blocks as individual USD files for use as Octane Scatter proxies
- **LiveLink_R2O_Open** — Quick open utility for config file, data folder, and debug log

### Octane-Side LUA Scripts — Sync
- **LiveLink_R2O_Camera.lua** — Reads camera LUA sync file and updates Thin Lens Camera node (`Ctrl+Q`)
- **LiveLink_R2O_Point.lua** — Reads Points sync file; creates or updates Scatter nodes in scene

### Octane-Side LUA Scripts — Utilities
- **Auto_PBR_Universal.lua** — Auto-builds Universal Material Nodegraph from a texture folder (`Ctrl+Shift+T`)
- **Auto_PBR_Switch_UV.lua** — Toggles UV projection mode between Box Projection and UV Transform (`Ctrl+T`)
- **Auto_Convert_StdSurf_to_Universal.lua** — Converts Standard Surface materials to Universal Material (`Shift+M`)
- **Auto_Align_Nodes.lua** — Aligns selected nodes to a horizontal baseline with configurable gap (`Alt+A`)
