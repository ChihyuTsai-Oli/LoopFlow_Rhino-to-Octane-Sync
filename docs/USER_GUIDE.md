# LoopFlow R2O Overview

Rhino sends models, cameras, and placement points one way to Octane. Each feature can be used separately. See the [homepage](../README.md) for installation and [Commands](./COMMANDS.md) for controls.

Save the Rhino .3dm first. Its folder is the project work folder.

| Goal | Rhino | Octane |
|---|---|---|
| Update the main model | `ROModels` | First time: load `R2O.usdz` in Octane and wire materials. Before exporting again, close that file. After export, reopen it and the model updates. Quitting and reopening Octane also works. |
| Add selected objects | `ROObjects` | Load this export's USDZ in Octane as a separate component. |
| Match the view | `ROCamera` or `ROCameraPush` | Run `R2O_Camera.lua` once |
| Place lights and furniture | `ROPoint` | Run `R2O_Point.lua` |
| Reuse materials on other design options | — | Select the models to receive materials, run `MatchMaterials`, and choose the source model |
| View project information | `ROOpen` | — |

Octane material connections follow Rhino material names. Reconnect after renaming a material. Before running `ROModels` again, close the open `R2O.usdz` in Octane, or the overwrite will fail. After the export finishes, reopen that file in Octane to see the new model. Quitting and reopening Octane also works. Do not use Reload mesh or Load new mesh.

---

[LoopFlow R2O Navigation](./README.md) · Overview · [Commands](./COMMANDS.md)
