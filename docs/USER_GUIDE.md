# LoopFlow R2O Overview

Rhino sends models, cameras, and placement points one way to Octane. Each feature can be used separately. See the [homepage](../README.md) for installation and [Commands](./COMMANDS.md) for controls.

Save the Rhino .3dm first. Its folder is the project work folder.

| Goal | Rhino | Octane |
|---|---|---|
| Update the main model | `ROModels` | Load `R2O.usdz` once; quit and reopen Octane after updates |
| Add selected objects | `ROObjects` | Load the newly exported USDZ |
| Match the view | `ROCamera` or `ROCameraPush` | Run `R2O_Camera.lua` once |
| Place lights and furniture | `ROPoint` | Run `R2O_Point.lua` |
| View project information | `ROOpen` | — |

Octane material connections follow Rhino material names. Reconnect after renaming a material. Before running `ROModels` again, close the open `R2O.usdz` in Octane, or the overwrite will fail. For main-model updates, quit and reopen Octane instead of using Reload mesh or Load new mesh.

---

[LoopFlow R2O Navigation](./README.md) · Overview · [Commands](./COMMANDS.md)
