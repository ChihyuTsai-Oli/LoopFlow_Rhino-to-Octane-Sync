# LoopFlow R2O overview

Rhino sends models, cameras, and placement points one way to Octane. Each feature can be used separately. See the [homepage](../README.md) for installation and the [command guide](./COMMANDS.md) for controls.

Save the Rhino .3dm first. Its folder is the project work folder.

| Goal | Rhino | Octane |
|---|---|---|
| Update the main model | `ROModels` | Load `R2O.usdz` once; quit and reopen Octane after updates |
| Add selected objects | `ROObjects` | Load the newly exported USDZ |
| Match the view | `ROCamera` or `ROCameraPush` | Run `R2O_Camera.lua` once |
| Place lights and furniture | `ROPoint` | Run `R2O_Point.lua` |
| View project information | `ROOpen` | — |

Octane material connections follow Rhino material names. Reconnect after renaming a material. For main-model updates, quit and reopen Octane instead of using Reload mesh or Load new mesh.

---

[Documentation index](./README.md) · Overview · [Commands](./COMMANDS.md)
