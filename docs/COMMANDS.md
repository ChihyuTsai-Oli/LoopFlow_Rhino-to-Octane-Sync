# LoopFlow R2O Commands

[Overview](./USER_GUIDE.md) · [Installation](../README.md)

Save the Rhino .3dm first. Run these names in Rhino's command line or use the LoopFlow R2O toolbar.

## Rhino

| Command | Purpose |
|---|---|
| `ROOpen` | Open project settings, exchange folders, and documentation. |
| `ROModels` | Export selected layers as the textured main model `R2O.usdz`. First time: load it in Octane and wire materials. Close the open `R2O.usdz` before exporting again. After export, reopen that file and the model updates. Quitting and reopening Octane also works. |
| `ROObjects` | Export selected objects as a separate USDZ for manual loading in Octane. |
| `ROCamera` | Turn continuous export of the active view on or off. |
| `ROCameraPush` | Export the current view once; right-click the camera button. |
| `ROPoint` | Export Points and Blocks on child layers of `R2O::` for placing lights and furniture in Octane. |

Main-model material sockets follow Rhino material names; reconnect them after renaming. Close the open `R2O.usdz` in Octane before exporting again. After export, reopen that file to see the new model. Quitting and reopening Octane also works. Put placement objects on child layers of `R2O::`, not on the parent layer.

## Octane scripts

| Script | Purpose |
|---|---|
| `R2O_Camera.lua` | Apply the Rhino view to the scene camera once. If the scene has multiple Render Targets, select the one to use first. |
| `R2O_Point.lua` | Create Scatter nodes from the latest placement points. Connect the corresponding lights or furniture to them, then connect the graph output to the scene. |
| `R2O_Point_Rollback.lua` | Use a previously exported set of placement points. |

## Authoring helpers

These scripts organize Octane nodes and do not take part in Rhino synchronization.

| Script | Purpose |
|---|---|
| `Auto_Align_Nodes` | Select at least two nodes, then arrange them and set their spacing. |
| `Auto_Convert_StdSurf_to_Universal` | Select one or more USDZ nodes to convert their Standard Surface materials to Universal. |
| `Auto_PBR_Universal` | Choose a texture folder to build a PBR material. Selecting a node first places the new material nearby. |
| `Auto_PBR_Switch_UV` | Select a PBR material graph or any node inside it to switch its UV mode. You can also run it from an open graph. |
| `BatchConnect` | Select source and target nodes together. Selecting multiple targets of the same type connects matching sockets in one run. |
| `MatchMaterials` | Reuse one model's materials on other design options. Select the USDZ models that should receive materials, run the script, then choose one source model. Materials with the same name are applied. |
| `PatternProbe` | Select one Auto PBR material to build a tile or panel layout with adjustable joints and offsets. Select a PatternProbe with it to connect to that node. |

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

[LoopFlow R2O Navigation](./README.md) · [Overview](./USER_GUIDE.md) · Commands
