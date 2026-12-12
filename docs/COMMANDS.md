# LoopFlow R2O commands

[Overview](./USER_GUIDE.md) · [Installation](../README.md)

Save the Rhino .3dm first. Run these names in Rhino's command line or use the LoopFlow R2O toolbar.

## Rhino

| Command | Purpose |
|---|---|
| `ROOpen` | Open project settings, exchange folders, and documentation. |
| `ROModels` | Export selected layers as the textured main model `R2O.usdz`. Load and connect materials in Octane once; quit and reopen Octane after later updates. |
| `ROObjects` | Export selected objects as a separate USDZ for manual loading in Octane. |
| `ROCamera` | Turn continuous export of the active view on or off. |
| `ROCameraPush` | Export the current view once; right-click the camera button. |
| `ROPoint` | Export Points and Blocks on child layers of `R2O::` for placing lights and furniture in Octane. |

Main-model material sockets follow Rhino material names; reconnect them after renaming. Put placement objects on child layers of `R2O::`, not on the parent layer.

## Octane scripts

| Script | Purpose |
|---|---|
| `R2O_Camera.lua` | Apply the Rhino view to the scene camera once. |
| `R2O_Point.lua` | Create Scatter nodes from the latest placement points. Connect the corresponding lights or furniture to them, then connect the graph output to the scene. |
| `R2O_Point_Rollback.lua` | Use a previously exported set of placement points. |

## Authoring helpers

These scripts organize Octane nodes and do not take part in Rhino synchronization.

| Script | Purpose |
|---|---|
| `Auto_Align_Nodes` | Arrange selected nodes. |
| `Auto_Convert_StdSurf_to_Universal` | Convert selected materials to Universal. |
| `Auto_PBR_Universal` | Build PBR materials from a texture folder. |
| `Auto_PBR_Switch_UV` | Switch the UV mode of PBR materials. |
| `BatchConnect` | Connect matching node sockets in batches. |
| `PatternProbe` | Create a tile or panel layout with adjustable joints and offsets for a PBR material. |
