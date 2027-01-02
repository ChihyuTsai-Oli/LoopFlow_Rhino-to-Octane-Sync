# LoopFlow R2O：給 AI 的操作說明

這份說明給協助使用者的 AI 閱讀。只需要這份檔案與已安裝的 R2O，不需要原始碼。能連到 Rhino、Octane 時可以直接操作；不能連線時，用第 5～9 節回答問題並教使用者按哪個按鈕。

R2O 把 Rhino 的模型、相機與點位**單向**送到 Octane。兩邊不直接連線，靠 .3dm 旁邊 `_LoopFlow_Config\loopflow_R2O\` 裡的交換檔溝通：Rhino 寫入，Octane 用腳本讀取。所以每次都是兩步，先在 Rhino 送出，再到 Octane 執行對應的腳本。

## 1. 開始前先問使用者

1. 要操作哪一份 .3dm、哪一份 .ocs？是正本還是副本？第一次請用副本。
2. 這次要更新什麼：模型、點位，還是相機？
3. 做完要不要存檔？

已經說清楚的不必再問。沒有得到同意，不存檔、不刪除、不覆蓋使用者的檔案，也不要動正在出圖的 Octane。

## 2. 在 Rhino 操作

在 Rhino 的 Python 3 執行。每次都帶上這一段，換版本後不用修改：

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

| 函式 | 用途 |
|---|---|
| `ai.status(doc)` | 只讀。版本、檔案、圖層、構件（`point_types`）、交換檔更新時間、`issues` |
| `ai.run("指令", doc, 答案=值)` | 執行指令 |
| `ai.commands()` | 指令與可用的答案 |
| `ai.guide()` | 這份說明 |
| `ai.guide("overview")`、`"commands"` | 給使用者看的說明，可加 `language="en"` |

| 指令 | 用途 | 答案 |
|---|---|---|
| `ROModels` | 匯出一個圖層（含子圖層）成主模型 `R2O.usdz` | `layer` 圖層完整路徑；`exclude_token` 路徑含此文字的圖層不匯出，預設 `//`；`kinds` 物件類別清單，預設不含 `point`、`curve` |
| `ROObjects` | 把物件匯出成一份獨立的 USDZ | `objects` 物件 ID 清單，預設用目前選取 |
| `ROReMaterials` | 依圖層路徑重新命名材質，外觀不變。不給 `apply` 只回傳清單 | `layers` 圖層完整路徑清單，含底下所有層級；`apply`：`True` 才會改名，要先給使用者看清單並得到同意 |
| `ROPoint` | 送出 `R2O` 子圖層裡全部的點與 Block | `allow_empty`：一個都沒有時才會問。`True` 會讓 Octane 刪掉全部 Scatter，要先得到使用者同意 |
| `ROCameraPush` | 送出目前的透視視角一次 | 無 |
| `ROCamera` | 持續送出視角 | `auto`：`True` 開始，`False` 停止 |

例：`show(ai.run("ROModels", doc, layer="Model"))`

**不要用 Rhino 命令列執行 `RO…` 指令**（例如 `RunScript`、`run_command`）。那是給人用的：`run_command` 不會執行，只會回傳怎麼取得這份說明；`RunScript` 會開視窗等人點選，MCP 會停住。使用者請你用 `ROOpen` 取得說明時，你已經讀到這份，不必再執行。

### 讀懂回傳

以 `status` 判斷結果，不要只看 `ok`。`ok` 只有在完全完成時是 `True`，`waiting` 時是 `False`。

| `status` | 意思 | 要做的事 |
|---|---|---|
| `ok` | 完成 | 接著到 Octane 執行腳本 |
| `waiting` | 新模型已準備好，但 Octane 正在使用舊檔 | 這是正常情況。到 Octane 執行 `R2O_Update_Model.lua` 換上 |
| `needs_input` | 缺答案，**什麼都沒寫入** | 看 `questions`：`message` 是問題，`options` 是選項，`suggested` 是上次的選擇。答案不明顯時問使用者，再帶著答案執行一次 |
| `blocked` | 條件不符，沒有寫入 | 照 `message` 處理，例如先存檔、切到透視視角 |
| `failed` | 發生錯誤，正式的交換檔維持原樣 | 停下，把 `message` 告訴使用者 |

R2O 不會改 Rhino 的物件，也不會替使用者存檔。只有 `ROReMaterials` 會改圖層的材質名稱，在 Rhino 執行一次 `Undo` 可以還原。

`ai.status` 的 `issues` 是提醒，不是錯誤。例如「The last project sent to Octane is a different one」表示這台電腦上次送出的是別的專案；.ocs 就在這個 .3dm 旁邊，或接著就要送出時，可以直接繼續。

## 3. 在 Octane 操作

腳本在「文件\LoopFlow\Rhino to OctaneRender Sync\lua」，也就是 `ai.status` 的 `octane_scripts`。透過 MCP 執行時，用這段 Lua，把 `name` 換成要執行的腳本，並把參數清單設成 `["quiet"]`：

```lua
local name = "R2O_Point.lua"
return dofile(os.getenv("USERPROFILE") .. "\\Documents\\LoopFlow\\Rhino to OctaneRender Sync\\lua\\" .. name)
```

| 腳本 | 用途 | `"quiet"` 後面可加的參數 |
|---|---|---|
| `R2O_Update_Model.lua` | 把場景裡的模型換成最新匯出的版本，保留材質接線 | 無 |
| `R2O_Point.lua` | 依最新點位建立、更新或刪除 Scatter | 無 |
| `R2O_Connect.lua` | 依名稱把 USD 接到還沒接的 Scatter | 最先要找的 USD 資料夾。不給時先找 .ocs 旁邊的 `USD`，再找場景裡已接上的 USD 所在的資料夾 |
| `R2O_Camera.lua` | 把 Rhino 視角套用到相機一次 | Render Target 名稱；場景有多個時才需要 |

- **一定要加 `"quiet"`**。沒加時任何腳本都不會執行，只會印出這份說明。
- 讀印出的文字判斷結果。回傳 0 是完成，1 是有事要處理，原因在文字裡。`R2O_Connect.lua` 只要有構件沒接上就回傳 1，已經接好的仍然有效。
- 「文件」資料夾的位置不同，或使用者名稱含中文而讀不到腳本時，改成自己讀取檔案內容，再把全文當成腳本送出，參數清單一樣要有 `"quiet"`。
- 會開視窗的腳本只能由使用者從 Script 選單執行，加了 `"quiet"` 也不會執行：`R2O_Point_Rollback.lua`、`Auto_Align_Nodes.lua`、`Auto_PBR_Universal.lua`、`BatchConnect.lua`、`MatchMaterials.lua`、`PatternProbe.lua` 與兩支熱鍵工具。
- 出現 `A script is already running` 時，代表前一支腳本還沒結束。稍後再試；一直都這樣就請使用者存檔後重開 Octane。
- 透過 MCP 算圖時一次只算一張。等待逾時不代表失敗，先查進度再決定要不要重算。

## 4. 常見流程

**第一次載入模型**：Rhino `ROModels` → Octane 載入回傳的 `data`（`models\R2O.usdz`）→ 接材質 → 詢問是否存檔。先用 `ai.status` 的資料確認場景裡還沒有這個模型，再執行：

```lua
local file = [[D:\Project\_LoopFlow_Config\loopflow_R2O\models\R2O.usdz]]
if file:find("[\128-\255]") then error("Use an English path") end   -- 含中文會讓 Octane 停住
local model = octane.nodegraph.create{type = octane.GT_GEOMETRYARCHIVE, name = "R2O",
    graphOwner = octane.project.getSceneGraph()}
model:setAttribute(octane.A_FILENAME, file, true)
for _, input in ipairs(model:getInputNodes()) do print(input:getProperties().name) end   -- 材質接口
```

**接外部材質**：每個材質接口是模型的一個輸入節點，名稱結尾是 `material_` 加上 Rhino 圖層的材質名稱。把自己的材質接上去：

```lua
for _, input in ipairs(model:getInputNodes()) do
    if input:getProperties().name:match("material_Mat_Wall$") then input:connectTo(octane.P_INPUT, wallMaterial) end
end
```

**空場景**：要先有 Render Target 與相機，並把模型接到 Render Target 的 `mesh`。不只一個來源時，先接進 Geometry Group，再把 Group 接到 `mesh`。

**材質命名（接線不斷的條件）**：接口名稱跟著 Rhino 圖層的材質名稱。第一次送出前，每個圖層都要有自己的材質，圖層名稱用英文、數字與底線；可以用 `ROReMaterials` 一次建立並命名。之後改形狀、增減物件都不會斷線；只有材質改名才會變成新接口。

- 不同圖層用同名材質＝共用一個接口。
- 圖層沒有材質＝整個圖層共用一個以圖層路徑命名的接口，例如 `material_Model_Floor`。之後才指定材質或圖層改名，要重接一次。
- Block 的每個零件看自己的圖層；零件的材質設成 By Parent 時，看 Block 所在的圖層。圖塊匯出時會攤平，Rhino 裡的 Block 不變。
- 名稱全是中文時，接口會叫 `material_unnamed`、`material_unnamed_2`。對照表在 `models\material_names.json`，只能讀，不要修改或刪除，否則編號可能改變。
- 用程式指定材質時設定 `layer.RenderMaterial`；只設 `RenderMaterialIndex` 不會匯出材質。

**更新模型**：Rhino `ROModels` → Octane `R2O_Update_Model.lua` → 看結果列出的新材質接口，以及要重新接線的材質 → 詢問是否存檔。只印出 `updated` 而沒有列出材質，代表原本的接線都保留。

**重新命名材質**：
1. `ai.run("ROReMaterials", doc)` 取得可選的父圖層，請使用者選。
2. 帶上 `layers` 再執行一次。回傳的 `changes` 是完整清單，還沒寫入：`result` 是 `not changed` 的不會改，原因在 `note`；`old_input` 與 `new_input` 是 Octane 接口的新舊名稱。
3. 說明有幾個接口要重接，得到同意後加上 `apply=True`。
4. 之後照「更新模型」換上新模型。改名的接口會斷線；使用者要求時，依 `changes` 或 `r2o_materials.log` 把原本接在 `old_input` 的材質接到 `new_input`。先記下換模型前每個接口接了什麼，因為舊接口換完就消失。同一個 `old_input` 可能對應多個 `new_input`，全部都要接。

命名規則：三層以上去掉最上層，兩層以內用完整路徑，`M3D::20_DW` 是例外，用 `20_DW`。

**更新點位**：Rhino `ROPoint` → Octane `R2O_Point.lua` → `R2O_Connect.lua`。

**對齊視角**：Rhino 切到透視視角 → `ROCameraPush` → Octane `R2O_Camera.lua`。套用的是位置、方向與鏡頭焦距，畫面範圍通常比 Rhino 視窗窄，也受算圖比例影響。物件不要貼著 Rhino 視窗邊緣。

**第一次使用點位**：
1. Rhino 在 `R2O` 底下建子圖層，一種構件一個，例如 `R2O::Furniture::Chair`，把點或 Block 放在子圖層。直接放在 `R2O` 的不會送出。
2. 準備同名的 `Chair.usdz`，放在 .ocs 旁邊的 `USD` 資料夾。檔名見 `ai.status` 的 `point_types`。
3. 執行上面「更新點位」的三步。
4. 把 `R2O_Point` 圖表的輸出（`getOutputNodes()[1]`）和主模型一起接進同一個 Geometry Group。只需要接一次。場景已有使用者的接法時，先問要接到哪裡。

**三個軟體一起用**（需要 [LoopFlow R2B](https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-Blender-Sync) 與它的 ToolBox）：
- 改一個高模：Blender 修改 → ToolBox 匯出 → Octane 執行 `R2O_Update_Model.lua`。
- 新增一種構件：Rhino 在 `R2O` 底下建新的子圖層並放低模 Block → R2B 送到 Blender 當參照 → 建高模，Collection 名稱與圖層相同 → ToolBox 匯出到 .ocs 旁邊的 `USD` → `ROPoint` → `R2O_Point.lua` → `R2O_Connect.lua`。
- Blender 也要照同樣位置擺放高模：R2B 3.2.1 以上執行 `RBProxyPush`，可以直接用 `R2O` 底下的低模 Block，不必再放一份。

## 5. 觀念

| 問題 | 說明 |
|---|---|
| 為什麼是單向 | Rhino 是模型與位置的來源。Octane 的修改不會回到 Rhino |
| 為什麼材質不會掉 | Octane 依接口名稱記住接線，而接口名稱就是 Rhino 圖層的材質名稱。名稱不變，模型怎麼改都不會斷；材質改名，舊接口就會消失，要重新接一次 |
| 材質接在哪裡 | 接在模型外面的材質會保留。直接改模型裡面的材質，換模型後就會不見 |
| `waiting` 與換檔 | Octane 使用中的檔案不能覆蓋，所以新檔先放在旁邊，由 `R2O_Update_Model.lua` 放開舊檔、換上新檔並核對接線 |
| 不要按 Reload mesh | 那會影響材質接線。一律用 `R2O_Update_Model.lua` |
| 點位與 Scatter | Scatter 是「把同一份模型放到很多位置」的節點。一個圖層是一種構件，在 Octane 成為一個 Scatter；它只記位置，外觀來自接上的 USD |
| 為什麼要分開 | 低模在 Rhino 排位置，高模只需要一份。改位置與改外觀互不影響 |
| Block 與點 | Block 會送出位置、旋轉與縮放；點只有位置 |
| Scatter 名稱 | `R2O::Base::Chair` 變成 `R2O_Point_R2O__Base__Chair`，對應 `Chair.usdz`。USD 檔名只有英文、數字與底線 |
| 數量變成 0 | Scatter 會刪除，接線一起消失，USD 節點留著。之後再出現時，執行 `R2O_Connect.lua` 就會接回 |
| Octane 怎麼認專案 | 先看 .ocs 旁邊有沒有 `_LoopFlow_Config`，沒有才用這台電腦最近從 Rhino 送出的專案。把 .ocs 和 .3dm 放在同一個資料夾最保險 |
| 單位與方向 | 送出時自動換成 Octane 的公尺與 Y 軸向上，不必自己換算 |
| `ROModels` 與 `ROObjects` | 前者是會反覆更新的主模型；後者每次多一份獨立檔案，由使用者自己載入 |
| 舊模型檔 | 每次更新會把上一份改名留著，檔名有日期時間。不需要時可由使用者自行刪除 |

## 6. 使用者自己操作時

- Rhino：**LoopFlow R2O** 工具列，或輸入 `ROModels` 等指令。按鈕名稱是指令拆開的英文，由左到右：**R2O Open**、**R2O ReMaterials**、**R2O Models**（右鍵 **R2O Objects**）、**R2O Camera**（右鍵 **R2O Camera Push**）、**R2O Point**。裝了 LoopFlow R2X 時，那個分頁也有同樣的按鈕。`ROOpen` 查看狀態與資料夾。
- Octane：從 Script 選單執行腳本。選單裡沒有時，把腳本資料夾指到上面的 `lua` 資料夾，再重新掃描。快速鍵的設定與材質整理工具見 `ai.guide("commands")`。

## 7. 常見問題

| 情況 | 原因與處理 |
|---|---|
| Octane 的模型沒更新 | `ai.status` 有 `models_waiting` 就執行 `R2O_Update_Model.lua`。沒有的話，看 `models` 的時間有沒有變 |
| 模型少了東西 | 不在選的圖層底下、圖層路徑含 `//`，或類別沒選（點與曲線預設不匯出） |
| 構件沒有出現 | Scatter 沒接 USD。執行 `R2O_Connect.lua`，看它列出缺哪個檔案 |
| 套到別的專案 | 看腳本印出的 `Project`。把 .ocs 存到 .3dm 旁邊，或在正確的 .3dm 重新送出 |
| 相機說有多個 Render Target | 用參數指定名稱，名稱會列在訊息裡；使用者自己操作時先選取一個 |
| 無法從這個路徑載入 USDZ | OctaneRender 2027.1 讀不到含中文的路徑。請使用者把專案移到英文路徑 |
| 相機送出被擋下 | 目前是平行視角，切到透視視角再送 |

## 8. 規則

- 先讀回傳與腳本印出的文字，再說完成。
- 不要刪除或替換使用者自己接的材質與節點。
- 不要刪除或改名 `_LoopFlow_Config` 裡的檔案，也不要自己寫交換檔。
- 第一次載入用第 4 節的方法，之後更新一律用 `R2O_Update_Model.lua`，不要自己寫程式重新載入。從含中文的路徑載入會讓 Octane 2027.1 的腳本功能停住，要重開才會恢復。
- 開著 `ROCamera` 持續送出時，結束前問使用者要不要停止。
- 遇到這份說明沒寫的行為，直接說不確定，不要猜。

## 9. 使用者問怎麼用時

使用者可以直接問功能、觀念、注意事項，或請你教他。先讀對應的使用說明再回答：

- `ai.guide("overview")`：完整流程與檔案位置
- `ai.guide("commands")`：每個指令與 Octane 腳本的用途、熱鍵

只連上 Octane 時，用參數清單 `["guide", "overview"]` 或 `["guide", "commands"]` 執行第 3 節任一腳本，會印出同樣的說明，不會動到場景。

回答時：

- 先根據這些說明與本說明回答，它們和使用者安裝的版本一致。兩個軟體都連不到時，只用本說明回答。
- 還不夠時，可以上網查 R2O 的 GitHub：<https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-Octane-Sync>。網站寫的是最新版，和隨附說明不同時以隨附說明為準，並告訴使用者答案來自網站。
- 都沒寫到，或你不能上網，就說不確定，不要猜。請使用者到 <https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-Octane-Sync/discussions> 提問；像是錯誤的，到 <https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-Octane-Sync/issues> 回報。不要替他張貼。
- 給人的步驟用工具列、按鈕或指令名稱說明，不要叫使用者執行 `ai.run`。
- 只問問題時不修改檔案。可以用 `ai.status(doc)` 看目前的專案，用他自己的檔案舉例。

使用者想學整個流程時：先問他想做什麼、做到哪裡，再一次教一個步驟，說明為什麼要做、做完會看到什麼。每一步確認他完成後再往下教。要實際操作時，照第 1 節先確認是副本，並讓使用者選擇自己做或由你做。
