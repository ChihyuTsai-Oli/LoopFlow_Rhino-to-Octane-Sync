# LoopFlow R2O Commands

[Overview](./USER_GUIDE.md) · [Installation](../README.md)

Save the Rhino .3dm first. Run these names in Rhino's command line or use the LoopFlow R2O toolbar. Button names are the command names as separate words: `ROModels` is **R2O Models**.

## Rhino

| Command | Purpose |
|---|---|
| `ROOpen` | Open project settings, exchange folders, and documentation. |
| `ROModels` | Export selected layers as the textured main model `R2O.usdz`. First time: load it in Octane and wire materials. After each later export, run `R2O_Update_Model.lua` in Octane to update. |
| `ROObjects` | Export selected objects as a separate USDZ for manual loading in Octane; right-click the models button. |
| `ROReMaterials` | Rename materials after their layers. See below. |
| `ROCamera` | Turn continuous export of the active view on or off. |
| `ROCameraPush` | Export the current view once; right-click the camera button. |
| `ROPoint` | Export Points and Blocks on child layers of `R2O::` for placing lights and furniture in Octane. |

### Material input names

Material inputs in Octane follow the **material name of the Rhino layer**. As long as the name stays the same, connections are kept.

1. In Rhino, first create a material for each layer. Use letters, digits and underscores in layer names. `ROReMaterials` creates and names them all at once.
2. Run `ROModels` and load `R2O.usdz` in Octane. The inputs have the same names.
3. Connect your materials to the inputs. You can then change shapes and add or remove objects and layers without losing connections.

- Only renaming the Rhino material creates a new input that you have to connect again.
- Layers whose materials share a name share one input.
- A layer without a material gets one input for the whole layer, named after the layer path, such as `Model_Floor`. Assigning a material later or renaming the layer means connecting once more.
- Each part inside a block uses the material of its own layer. Parts set to By Parent use the layer the block is on.
- Chinese characters and symbols become underscores. A name written entirely in Chinese shows as `unnamed`. Connections are still kept, but the inputs are hard to tell apart.

### Name materials with ROReMaterials

1. Run `ROReMaterials`, check one or more parent layers and click OK. All sublayers are included.
2. If a name changed or a layer could not be processed, a list appears. Otherwise no window opens.
3. After the next model update in Octane, use the list to reconnect the renamed inputs.

Only the names change. The appearance stays the same. To go back, run `Undo` once in Rhino. The old and new names of every run are kept in `_LoopFlow_Config/loopflow_R2O/r2o_materials.log`.

| Layer | Material name |
|---|---|
| Three or more levels, such as `M3D::Wall::Wood` | Without the top level: `Wall::Wood` |
| Two levels, such as `Wall::Wood` | Full name: `Wall::Wood` |
| One level, such as `Wood` | `Wood` |
| `M3D::20_DW` (doors and windows in LoopFlow Nexus) | `20_DW` |

| Situation | Result |
|---|---|
| Several layers share one material | Each layer gets its own copy with the same appearance. |
| A layer has no material | One is created with the layer color. |
| A material assigned directly to an object | Not renamed. |
| The name is already used by another material in use | The layer is not changed and appears at the top of the list. |
| Parent layers without objects, layers with `//` in the name, layers from reference files | Skipped. |

Put placement objects on child layers of `R2O::`, not on the parent layer.

## Octane scripts

| Script | Purpose |
|---|---|
| `R2O_Camera.lua` | Apply the Rhino view to the scene camera once. If the scene has multiple Render Targets, select the one to use first. |
| `R2O_Update_Model.lua` | Switch the model in the scene to the latest export and keep connected materials. See below. |
| `R2O_Point.lua` | Create Scatter nodes from the latest placement points. Connect the corresponding lights or furniture to them, then connect the graph output to the scene. |
| `R2O_Connect.lua` | Connect USD files by name to Scatters that have none. See below. |
| `R2O_Point_Rollback.lua` | Use a previously exported set of placement points. |

The point and camera scripts use the project next to the .ocs first. If there is no `_LoopFlow_Config` beside it, they use the last project sent from Rhino on this computer.

### Connect USD files with R2O_Connect

1. Put the USDZ files in a `USD` folder next to the .ocs. Name each file after the last part of the Rhino layer. For example, `R2O::Furniture::Chair` matches `Chair.usdz`.
2. Run `R2O_Point.lua`, then `R2O_Connect.lua`.

You can keep the files somewhere else. The script looks for them in this order and opens no selection window when it finds everything:

1. The `USD` folder next to the .ocs.
2. Folders of USD files already connected in this scene. After you select a folder once and save the scene, it is used automatically next time.

If neither folder exists, a window opens so you can select one. If only some files are missing, the result asks whether to select another folder; press Enter to skip.

Scatters that are already connected are not changed. If a component is removed from Rhino and added again later, run the script once more to reconnect the same USD with its materials. Missing files are listed in the result. Replace spaces and non-English characters in the layer name with `_` in the file name. There is no default shortcut.

### Update the model with R2O_Update_Model

1. Run `ROModels` in Rhino. Octane can stay open; if the model is in use, Rhino tells you that the new one is ready.
2. Run `R2O_Update_Model.lua` in Octane.
3. When it finishes, it lists new material inputs and any material you need to reconnect.
4. Save the Octane scene.

| Situation | Result |
|---|---|
| Material names are unchanged | Connected materials stay in place. |
| A material was added in Rhino | The model gains a material input that starts with the exported material. |
| A material was renamed or removed in Rhino | The old input disappears. A material connected from outside stays in the scene, so you can connect it again. |

The previous model stays in the same folder with its export time in the file name. If the switch does not succeed, the scene keeps the previous model and the script shows the reason.

The script also updates USDZ files exported from Blender with LoopFlow ToolBox. The default hotkey is `Ctrl+U`.

---

## Authoring helpers

These scripts organize Octane nodes and do not take part in Rhino synchronization.

| Script | Purpose |
|---|---|
| `Auto_Align_Nodes` | Select at least two nodes, then arrange them and set their spacing. |
| `Auto_Convert_StdSurf_to_Universal` | Select one or more USDZ nodes to convert their Standard Surface materials to Universal. |
| `Auto_PBR_Universal` | Choose a texture folder to build a PBR material. Selecting a node first places the new material nearby. |
| `Auto_PBR_Switch_UV` | Select a PBR material graph or any node inside it to switch its UV mode. You can also run it from an open graph. |
| `BatchConnect` | Connect the selected source nodes to several nodes of the same type in one run. See below. |
| `MatchMaterials` | Reuse one model's materials on other design options. See below. |
| `PatternProbe` | Add a tile or panel layout with adjustable joints and offsets to an Auto PBR material. See below. |

---

### Connect several nodes at once with BatchConnect

1. In one Node Graph, select the source nodes together with every target node.
2. Press `Shift+C`, or run `BatchConnect`.

| Selection | Notes |
|---|---|
| Target nodes | Must all be the same type, and that type must be the most common one in the selection. |
| Source nodes | You can select several. Each one connects to its matching socket. |

If a source fits more than one socket on the target, such as a texture that works for both color and roughness, connect it to one target by hand first. Then select everything and run the script; the other targets use the same socket.

If a target socket is already connected to another node, it is replaced by the selected source. No window appears when it succeeds. If the script cannot tell how to connect the nodes, it shows the reason and leaves the scene unchanged.

It does not work on USDZ models or packed material graphs. To reuse materials between models, use `MatchMaterials`.

---

### Reuse materials on other design options with MatchMaterials

1. In Octane, select one or more USDZ models that should receive materials. Leave the source model unselected.
2. Run `MatchMaterials`, choose one source model in the window, and click OK.
3. When it finishes, it shows how many materials were shared, copied, and kept.

| Material in the source model | Result |
|---|---|
| Expanded and connected from outside the model | All models share one material. Change it once and every model updates. |
| Not expanded | Each model gets its own copy that you can adjust separately. |

Running it again replaces the materials that are not expanded in the receiving models with the source version, so earlier adjustments to them are lost. To keep a material specific to one option, expand it in Octane first; expanded materials are never changed. Materials without a matching name are also left as they are.

This script has no default hotkey. To add one, run `__Open_Shortcuts.lua` and enter a key, then run `__Setup_Shortcuts.lua` and rescan the script folder.

---

### Build tile and panel layouts with PatternProbe

1. Create a material with `Auto_PBR_Universal` first.
2. Select one material and run `PatternProbe`.
3. Connect the new material to the model, then select the `PatternProbe` node to adjust it. You do not need to open the node.

| Selection | Result |
|---|---|
| A material without a layout | Copied as `Name_PT_01` and connected to a new PatternProbe. The original material is unchanged. |
| A material that already has a layout | Not copied. It is connected to a new PatternProbe. |
| A material together with one PatternProbe | Connected to the selected PatternProbe, so several materials can share one layout. |

Select only one material at a time, plus at most one PatternProbe.

| Setting | Purpose |
|---|---|
| Pattern | Layout: 0 straight, 1 running bond, 2 third bond, 3 quarter bond. |
| Width cm, Height cm | Size of each piece. |
| Joint cm, Depth cm, Bevel cm | Joint width, depth, and bevel. |
| Texture | 0 continuous texture, 1 random offset for each piece. |
| Texture scale | Texture size. It does not change the piece size. |
| Brightness | Brightness variation between pieces. 0 means no variation. |
| Seed | Change the random result. |
| Texture groups, Group 1–3 | Split the pieces randomly into 2 or 3 groups, each with its own texture size, shift, and rotation. |

Sizes are in centimeters and suit models built in centimeters. Layouts do not line up automatically around corners. This script has no default hotkey, and no window appears when it finishes.

## Working with AI

An AI does not click these buttons. It runs the same features by following the included guide for AI. When an AI directly runs any `RO` command, or any of the Octane scripts, through MCP, no window opens, your files are not touched, and it only gets that guide; anything you run yourself is not affected. You can also ask the AI how the commands on this page work. For setup and what to say, see [Working with AI](../README.md#working-with-ai).

---

[LoopFlow R2O Navigation](./README.md) · [Overview](./USER_GUIDE.md) · Commands · [Path Alias](https://github.com/ChihyuTsai-Oli/PathAlias)
