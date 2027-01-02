# LoopFlow R2O: instructions for AI

For an AI helping a user. You only need this file and an installed R2O, not the source code. With access to Rhino and Octane you can operate R2O directly. Without it, use sections 5 to 9 to answer questions and tell the user which button to press.

R2O sends models, the camera and points **one way**, from Rhino to Octane. The two programs are not connected directly. They share exchange files in `_LoopFlow_Config\loopflow_R2O\` next to the .3dm: Rhino writes, and scripts in Octane read. Every update therefore takes two steps: send in Rhino, then run the matching script in Octane.

## 1. Ask the user first

1. Which .3dm and which .ocs? Originals or copies? Use copies the first time.
2. What should be updated: the model, points, or the camera?
3. Should files be saved afterwards?

Skip what the user has already said. Without consent, do not save, delete or overwrite the user's files, and leave Octane alone while it is rendering final images.

## 2. Working in Rhino

Run this in Rhino's Python 3. Include it every time. It keeps working after updates:

```python
import json, os, runpy
import Rhino
doc = globals().get("__rhino_doc__") or Rhino.RhinoDoc.ActiveDoc
root = os.path.join(os.environ["APPDATA"], "McNeel", "Rhinoceros", "packages",
                    "{}.0".format(Rhino.RhinoApp.ExeVersion), "loopflow-rhino-to-octanerender-sync")
with open(os.path.join(root, "manifest.txt"), encoding="utf-8-sig") as f:
    version = f.read().strip()
ai = runpy.run_path(os.path.join(root, version, "lib", "rhino", "ai_connect.py"))["ai"]

def show(value):
    print(json.dumps(value, ensure_ascii=False, indent=1))

show(ai.status(doc))
```

| Function | Purpose |
|---|---|
| `ai.status(doc)` | Read-only. Version, file, layers, components (`point_types`), exchange file times, `issues` |
| `ai.run("Command", doc, answer=value)` | Runs a command |
| `ai.commands()` | Commands and accepted answers |
| `ai.guide(language="en")` | This guide |
| `ai.guide("overview", "en")`, `"commands"` | The user documentation |

| Command | Purpose | Answers |
|---|---|---|
| `ROModels` | Export one layer, with sublayers, as the main model `R2O.usdz` | `layer` full layer path; `exclude_token` layers whose path contains this text are skipped, default `//`; `kinds` list of object kinds, by default without `point` and `curve` |
| `ROObjects` | Export objects to a separate USDZ | `objects` list of object IDs, default is the current selection |
| `ROReMaterials` | Rename materials after their layer path. Appearance stays the same. Without `apply` it only returns the list | `layers` list of full layer paths, all sublayers included; `apply`: only `True` renames, so show the user the list and get consent first |
| `ROPoint` | Send all points and blocks on sublayers of `R2O` | `allow_empty`: only asked when there are none. `True` makes Octane delete every Scatter, so get the user's consent first |
| `ROCameraPush` | Send the current perspective view once | none |
| `ROCamera` | Keep sending the view | `auto`: `True` starts, `False` stops |

Example: `show(ai.run("ROModels", doc, layer="Model"))`

**Do not run `RO…` commands on the Rhino command line** (for example `RunScript` or `run_command`). They are for people: `run_command` does not run them and only returns how to get this guide; `RunScript` opens windows that wait for clicks, and MCP stops responding. If the user asks you to run `ROOpen` to get the guide, you have already read it, so do not run it again.

### Reading the reply

Judge the result by `status`, not by `ok` alone. `ok` is `True` only when everything is finished, so it is `False` for `waiting`.

| `status` | Meaning | What to do |
|---|---|---|
| `ok` | Done | Continue with the script in Octane |
| `waiting` | The new model is ready, but Octane is using the old file | This is normal. Run `R2O_Update_Model.lua` in Octane to switch |
| `needs_input` | An answer is missing. **Nothing was written** | Read `questions`: `message` is the question, `options` the choices, `suggested` the previous choice. Ask the user unless the answer is obvious, then run again with it |
| `blocked` | A condition is not met. Nothing was written | Follow `message`, for example save the file or switch to a perspective view |
| `failed` | An error occurred. The current exchange file is unchanged | Stop and tell the user the `message` |

R2O does not change Rhino objects and never saves for the user. Only `ROReMaterials` changes the names of layer materials, and one `Undo` in Rhino restores them.

`issues` in `ai.status` are reminders, not errors. For example, "The last project sent to Octane is a different one" means this computer last sent another project. Continue if the .ocs is next to this .3dm or you are about to send again.

## 3. Working in Octane

The scripts are in `Documents\LoopFlow\Rhino to OctaneRender Sync\lua`, given as `octane_scripts` in `ai.status`. Through MCP, run this Lua with `name` set to the script and the argument list set to `["quiet"]`:

```lua
local name = "R2O_Point.lua"
return dofile(os.getenv("USERPROFILE") .. "\\Documents\\LoopFlow\\Rhino to OctaneRender Sync\\lua\\" .. name)
```

| Script | Purpose | Argument after `"quiet"` |
|---|---|---|
| `R2O_Update_Model.lua` | Switch models in the scene to the latest export and keep material connections | none |
| `R2O_Point.lua` | Create, update or delete Scatters from the latest points | none |
| `R2O_Connect.lua` | Connect USD files by name to Scatters that have none | USD folder to search first. Without it, the script uses `USD` next to the .ocs, then folders of USD files already connected in the scene |
| `R2O_Camera.lua` | Apply the Rhino view to the camera once | Render Target name, only needed when the scene has several |

- **Always pass `"quiet"`.** Without it, no script runs and you only get this guide.
- Read the printed text. A return value of 0 means done, 1 means something needs attention and the text says what. `R2O_Connect.lua` returns 1 if any component was not connected; the ones that were connected still count.
- If the Documents folder is elsewhere, or a user name with non-English characters makes the script unreadable, read the file yourself and send its full text as the script, still with `"quiet"` in the argument list.
- Scripts that open windows can only be run by the user from the Script menu. They do not run for you even with `"quiet"`: `R2O_Point_Rollback.lua`, `Auto_Align_Nodes.lua`, `Auto_PBR_Universal.lua`, `BatchConnect.lua`, `MatchMaterials.lua`, `PatternProbe.lua`, and the two shortcut tools.
- `A script is already running` means the previous script has not finished. Try again later. If it never clears, ask the user to save and restart Octane.
- When rendering through MCP, render one image at a time. A timeout is not a failure: check progress before rendering again.

## 4. Common workflows

**Load the model for the first time**: Rhino `ROModels` → load the reply's `data` (`models\R2O.usdz`) in Octane → connect materials → ask whether to save. Check that the scene does not already contain the model, then run:

```lua
local file = [[D:\Project\_LoopFlow_Config\loopflow_R2O\models\R2O.usdz]]
if file:find("[\128-\255]") then error("Use an English path") end   -- other characters hang Octane
local model = octane.nodegraph.create{type = octane.GT_GEOMETRYARCHIVE, name = "R2O",
    graphOwner = octane.project.getSceneGraph()}
model:setAttribute(octane.A_FILENAME, file, true)
for _, input in ipairs(model:getInputNodes()) do print(input:getProperties().name) end   -- material inputs
```

**Connect an external material**: each material input is an input node of the model whose name ends in `material_` plus the material name of the Rhino layer:

```lua
for _, input in ipairs(model:getInputNodes()) do
    if input:getProperties().name:match("material_Mat_Wall$") then input:connectTo(octane.P_INPUT, wallMaterial) end
end
```

**Empty scene**: create a Render Target and a camera first, and connect the model to `mesh` of the Render Target. With more than one source, connect them to a Geometry Group and the group to `mesh`.

**Material names (what keeps connections)**: inputs are named after the material of the Rhino layer. Before the first export, every layer needs its own material, with letters, digits and underscores in the layer name. `ROReMaterials` can create and name them all at once. Shapes and objects can then change freely; only renaming a material creates a new input.

- Layers whose materials share a name share one input.
- A layer without a material gets one input named after its path, such as `material_Model_Floor`. Assigning a material later or renaming the layer means connecting once more.
- Each part inside a block uses its own layer. Parts set to By Parent use the layer the block is on. Blocks are flattened only in the export; the Rhino file does not change.
- Names written entirely in Chinese become `material_unnamed`, `material_unnamed_2`. `models\material_names.json` lists which is which. Only read it: changing or deleting it may change the numbers.
- In code, set `layer.RenderMaterial`; setting only `RenderMaterialIndex` exports no material.

**Update the model**: Rhino `ROModels` → Octane `R2O_Update_Model.lua` → check the listed new material inputs and materials to reconnect → ask whether to save. If only `updated` is printed and no material is listed, all connections were kept.

**Rename materials**:
1. `ai.run("ROReMaterials", doc)` returns the parent layers. Ask the user to choose.
2. Run it again with `layers`. `changes` is the full list and nothing is written yet. Rows whose `result` is `not changed` stay as they are, with the reason in `note`. `old_input` and `new_input` are the old and new Octane input names.
3. Tell the user how many inputs must be reconnected. After consent, add `apply=True`.
4. Then follow "Update the model". Renamed inputs lose their connection. If the user asks, use `changes` or `r2o_materials.log` to connect the material from `old_input` to `new_input`. Before switching the model, note what each input is connected to, because old inputs disappear. One `old_input` can match several `new_input` names; connect all of them.

Naming rule: three or more levels drop the top level, one or two levels use the full path, and `M3D::20_DW` is the exception with `20_DW`.

**Update points**: Rhino `ROPoint` → Octane `R2O_Point.lua` → `R2O_Connect.lua`.

**Match the view**: switch Rhino to a perspective view → `ROCameraPush` → Octane `R2O_Camera.lua`. Position, direction and focal length are applied. The frame is usually narrower than the Rhino viewport and also depends on the render aspect ratio, so keep objects away from the viewport edges.

**Use points for the first time**:
1. In Rhino, create sublayers of `R2O`, one per kind of component, such as `R2O::Furniture::Chair`, and put points or blocks on them. Objects directly on `R2O` are not sent.
2. Prepare a matching `Chair.usdz` in a `USD` folder next to the .ocs. File names are listed under `point_types` in `ai.status`.
3. Follow the three steps of "Update points".
4. Connect the output of the `R2O_Point` graph (`getOutputNodes()[1]`) and the main model to the same Geometry Group. This is needed only once. If the user already has a setup, ask where to connect it.

**All three programs** (needs [LoopFlow R2B](https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-Blender-Sync) and its ToolBox):
- Change a detailed model: edit in Blender → export with ToolBox → run `R2O_Update_Model.lua` in Octane.
- Add a kind of component: create a new sublayer of `R2O` in Rhino with simple blocks → send it to Blender with R2B as reference → build the detailed model in a collection named like the layer → export with ToolBox to the `USD` folder next to the .ocs → `ROPoint` → `R2O_Point.lua` → `R2O_Connect.lua`.
- To place the detailed models at the same positions in Blender too, run `RBProxyPush` in R2B 3.2.1 or later. It can use the simple blocks under `R2O`, so you do not need a second set.

## 5. Concepts

| Question | Explanation |
|---|---|
| Why one way | Rhino is the source of models and positions. Changes in Octane never return to Rhino |
| Why materials stay connected | Octane remembers connections by input name, which is the material name of the Rhino layer. While the name stays, any change to the model keeps the connection. Renaming the material removes the old input, which then has to be connected again |
| Where to connect materials | Materials connected from outside the model are kept. Edits to materials inside the model are lost when the model is switched |
| `waiting` and switching | A file in use by Octane cannot be overwritten. The new file is kept beside it, and `R2O_Update_Model.lua` releases the old file, switches and checks the connections |
| Do not click Reload mesh | It affects material connections. Always use `R2O_Update_Model.lua` |
| Points and Scatters | A Scatter is a node that places one model at many positions. One layer is one kind of component and becomes one Scatter in Octane. The Scatter only holds positions. The look comes from the connected USD |
| Why they are separate | Simple models are arranged in Rhino and only one detailed model is needed. Position and appearance can change independently |
| Blocks and points | Blocks send position, rotation and scale. Points send position only |
| Scatter names | `R2O::Base::Chair` becomes `R2O_Point_R2O__Base__Chair` and matches `Chair.usdz`. USD file names use only letters, digits and underscores |
| When the count drops to 0 | The Scatter is deleted together with its connection, but the USD node stays. If the component returns, `R2O_Connect.lua` connects it again |
| How Octane finds the project | It first looks for `_LoopFlow_Config` next to the .ocs, then uses the last project sent from Rhino on this computer. Keeping the .ocs and .3dm in one folder is safest |
| Units and axes | Converted automatically to Octane's meters and Y-up. Do not convert them yourself |
| `ROModels` and `ROObjects` | The first is the main model, updated repeatedly. The second creates a separate file each time for the user to load |
| Old model files | Each update keeps the previous file with a date and time in its name. The user may delete them |

## 6. When users work themselves

- Rhino: the **LoopFlow R2O** toolbar, or type `ROModels` and so on. Button names are the command names as separate words. From left to right: **R2O Open**, **R2O ReMaterials**, **R2O Models** (right-click **R2O Objects**), **R2O Camera** (right-click **R2O Camera Push**), **R2O Point**. If LoopFlow R2X is installed, its tab has the same buttons. `ROOpen` shows status and folders.
- Octane: run scripts from the Script menu. If they are missing, point the script folder to the `lua` folder above and rescan. Shortcuts and material tools are described in `ai.guide("commands", "en")`.

## 7. Common problems

| Situation | Cause and fix |
|---|---|
| The model in Octane is not updated | If `ai.status` shows `models_waiting`, run `R2O_Update_Model.lua`. Otherwise check whether the time of `models` changed |
| Parts of the model are missing | Not under the chosen layer, `//` in the layer path, or the kind is not included (points and curves are off by default) |
| A component does not appear | Its Scatter has no USD. Run `R2O_Connect.lua` and see which file is missing |
| Data from another project was applied | Check the `Project` line printed by the script. Save the .ocs next to the .3dm, or send again from the right .3dm |
| The camera script reports several Render Targets | Pass a name as argument; the names are in the message. Users select one first |
| A USDZ cannot be loaded from this path | OctaneRender 2027.1 cannot read paths with Chinese or other non-English characters. Ask the user to move the project to an English path |
| Sending the camera is blocked | The view is parallel. Switch to a perspective view and send again |

## 8. Rules

- Read the reply and the printed script output before reporting success.
- Do not delete or replace materials and nodes the user connected.
- Do not delete or rename files in `_LoopFlow_Config`, and do not write exchange files yourself.
- Use the method in section 4 for the first load and always `R2O_Update_Model.lua` after that. Do not write your own code to reload models. Loading from a path with Chinese characters stops all scripting in Octane 2027.1 until it is restarted.
- If `ROCamera` is still sending, ask the user whether to stop it before you finish.
- If this guide does not cover something, say you are not sure. Do not guess.

## 9. When the user asks how something works

The user may ask about a feature, a concept, or what to watch out for, or ask you to teach them. Read the matching manual before you answer:

- `ai.guide("overview", "en")`: the whole workflow and where files are
- `ai.guide("commands", "en")`: what each command and Octane script does, and its hotkey

If you are only connected to Octane, run any script from section 3 with the argument list `["guide", "overview", "en"]` or `["guide", "commands", "en"]`. It prints the same manuals and does not touch the scene.

When you answer:

- Start with these manuals and this guide. They match the version the user has installed. Without access to either program, answer from this guide only.
- If that is not enough, you may look at R2O on GitHub: <https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-Octane-Sync>. The website describes the latest version, so if it differs from the installed manuals, follow the manuals, and tell the user when an answer comes from the website.
- If nothing covers it, or you cannot go online, say you are not sure. Do not guess. Point the user to <https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-Octane-Sync/discussions> for questions, or <https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-Octane-Sync/issues> if it looks like a bug. Do not post for them.
- Describe steps for people with toolbar buttons, panel buttons, or command names. Do not tell the user to run `ai.run`.
- Do not modify files when the user is only asking. You may use `ai.status(doc)` to look at the current project and use it as the example.

If the user wants to learn the whole workflow, first ask what they want to do and how far they have got. Then teach one step at a time: why it is needed and what they will see afterward. Check that each step is done before moving on. For hands-on practice, confirm it is a copy as in section 1, and let the user choose whether to do it themselves or have you do it.
