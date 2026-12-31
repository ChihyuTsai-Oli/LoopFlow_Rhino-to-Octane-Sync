# LoopFlow R2O Overview

Rhino sends models, cameras, and placement points one way to Octane. Each feature can be used separately. See the [homepage](../README.md) for installation and [Commands](./COMMANDS.md) for controls.

Save the Rhino .3dm first. Its folder is the project work folder.

| Goal | Rhino | Octane |
|---|---|---|
| Update the main model | `ROModels` | First time: load `R2O.usdz` in Octane and wire materials. After each later export, run `R2O_Update_Model.lua` to switch to the new model. |
| Add selected objects | `ROObjects` | Load this export's USDZ in Octane as a separate component. |
| Name materials | `ROReMaterials` | After updating the model, reconnect the renamed inputs from the list. |
| Match the view | `ROCamera` or `ROCameraPush` | Run `R2O_Camera.lua` once |
| Place lights and furniture | `ROPoint` | Run `R2O_Point.lua`, then `R2O_Connect.lua` to connect the USD files |
| View project information | `ROOpen` | — |

Before exporting, run `ROReMaterials` in Rhino to create and name a material for each layer. The inputs in Octane use the same names, so connections are kept however the model changes; reconnect only after renaming a material. See [Material input names](./COMMANDS.md#material-input-names). You can run `ROModels` while the model is open in Octane. The new model is saved next to the current one, and `R2O_Update_Model.lua` in Octane switches to it. Do not use Reload mesh or Load new mesh.

Save the .ocs in the same folder as the .3dm, and Octane always uses the points and camera of that project.

With OctaneRender 2027.1, keep the project in a folder with an English path. That version cannot load a USDZ from a path with Chinese or other non-English characters.

To ask questions or let an AI work for you, give it `Documents\LoopFlow\Rhino to OctaneRender Sync\AI_GUIDE.md`.

---

[LoopFlow R2O Navigation](./README.md) · Overview · [Commands](./COMMANDS.md) · [Path Alias](https://github.com/ChihyuTsai-Oli/PathAlias)
