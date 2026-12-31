# Food4Rhino listing（已送審，待審核通過後再補頁面網址）

LoopFlow Rhino to OctaneRender Sync pushes models, cameras, and point positions one way from Rhino 8 and Rhino 9 into OctaneRender. Both install the same package. It exports a clean USDZ, writes the view and point positions, and applies them on the Octane side.

Typical flow: model in Rhino as you already do, then publish the model, a selection, the camera, or points when you need them. Load the main model once in Octane and wire materials. When the model changes, export again and run `R2O_Update_Model.lua` in Octane to switch to the new model with its materials still connected. Do not Reload mesh. Material sockets follow Rhino material names. A layer with no material uses its layer path, with Chinese turned into underscores. Point scatters pack into the `R2O_Point` node graph with `R2O_Point_Geometry` and line up left to right by name on each apply; wire that graph into the scene. Light and furniture proxies stay on each scatter input. `ROReMaterials` creates and names materials from layer names in one run without changing their appearance. `R2O_Connect.lua` connects light and furniture USD files to the scatters by name. Each channel is independent; you do not have to run them all at once.

An AI connected to Rhino 9 and Octane through MCP can answer questions, teach you, or update the model, points, and camera for you.

The aim is to keep Rhino's design freedom, while cutting the repeat work of rebuilding the render scene after every model change.

Install from Rhino's Package Manager (search **loopflow Rhino to OctaneRender Sync**). Point Octane's Script directory at the lua folder the package copies into Documents\LoopFlow (keep the pack together).

Do not mix old 1.x toolbars, packages, or Octane Lua with this version in the same project.

Requirements: Rhino 9 (Windows 10/11; Rhino 8 can install the same package but is no longer tested), OctaneRender 2027.1 (current acceptance). UI: English. Documentation: English / Traditional Chinese.
