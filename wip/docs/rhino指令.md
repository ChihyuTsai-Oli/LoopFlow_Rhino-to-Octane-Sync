# R2O 2.0 — Rhino 指令與測試入口

本文件是**開發期 Rhino 測試按鈕**巨集與**全部 Rhino 指令名稱**的清單。方便在 Rhino 建立／核對按鈕。正式 command 契約仍以 `資料契約.md` 為準。

系統設定裡的「重構期間的 Rhino 測試入口」一節改為指向本檔；路徑或指令增減時**先改本檔**，再同步系統設定摘要與測試工具列。

## 規則

- 入口檔名＝開發期指令 ID。入口只轉交 command，不放業務邏輯。
- 巨集路徑指向**這台開發機**的 repo；換機只改路徑前綴，不改指令名稱。程式與契約不得寫死 Dropbox 或他機絕對路徑。
- 改程式或入口後須**完全關掉 Rhino 再開**。
- 同一 Rhino 可測 R2B 與 R2O：每個入口會清掉對方的 `rhino`／`foundation` 快取。仍須關再開才載入最新腳本。
- 不要用已發布 1.x 工具列與 2.0 開發按鈕混著測同一案。
- `ROCamera`／`ROCameraPush`／`ROPoint`／`ROModels`／`ROObjects`／`ROOpen` **已凍結**（2026-08-29 自 `R2O_*` 改連寫）。`ROReMaterials` 名稱由使用者於 2026-12-31 決定，發布後凍結。Octane Lua 檔名仍是 `R2O_*.lua`。

## 路徑前綴（本機）

```text
E:\_GitHub\LoopFlow_Rhino-to-Octane-Sync\wip\src\rhino\entrypoints\
```

## 全部 Rhino 指令

| 指令 ID（入口檔名） | 顯示用途 | 狀態 |
|---|---|---|
| `ROCamera` | 開／關相機持續發布 | **已凍結**；入口已接 |
| `ROCameraPush` | 手動推送 camera.json 一次 | **已凍結**；入口已接 |
| `ROModels` | 發布／更新模型 USDZ | **已凍結**；入口已接 |
| `ROObjects` | 發布選取組件 USDZ | **已凍結**；入口已接 |
| `ROReMaterials` | 依圖層路徑重新命名材質 | 2026-12-31 新增；`2.2.0` 已發布 |
| `ROPoint` | 發布點位（燈／代理對齊） | **已凍結**；入口已接 |
| `ROOpen` | Open / Health；Open Docs | **已接**；四顆等寬：Config／live／models／Docs |

## 開發按鈕巨集（ScriptEditor，可直接貼上）

**正式工具列不要用下面這段。** 正式左鍵請用下一節 `! _ROCamera` 等。

```text
ROCamera
_-ScriptEditor _Run "E:\_GitHub\LoopFlow_Rhino-to-Octane-Sync\wip\src\rhino\entrypoints\ROCamera.py"

ROCameraPush
_-ScriptEditor _Run "E:\_GitHub\LoopFlow_Rhino-to-Octane-Sync\wip\src\rhino\entrypoints\ROCameraPush.py"

ROModels
_-ScriptEditor _Run "E:\_GitHub\LoopFlow_Rhino-to-Octane-Sync\wip\src\rhino\entrypoints\ROModels.py"

ROObjects
_-ScriptEditor _Run "E:\_GitHub\LoopFlow_Rhino-to-Octane-Sync\wip\src\rhino\entrypoints\ROObjects.py"

ROReMaterials
_-ScriptEditor _Run "E:\_GitHub\LoopFlow_Rhino-to-Octane-Sync\wip\src\rhino\entrypoints\ROReMaterials.py"

ROPoint
_-ScriptEditor _Run "E:\_GitHub\LoopFlow_Rhino-to-Octane-Sync\wip\src\rhino\entrypoints\ROPoint.py"

ROOpen
_-ScriptEditor _Run "E:\_GitHub\LoopFlow_Rhino-to-Octane-Sync\wip\src\rhino\entrypoints\ROOpen.py"
```

## 正式工具列巨集（yak 裝上之後）

左鍵填這些；右鍵留空。指令尚未登錄前按了不會動。RUI 請 `ExportRuiFile` 存到 `wip/docs/toolbar/`。Authoring 不要做成 Rhino 按鈕。

```text
! _ROCamera
! _ROCameraPush
! _ROModels
! _ROObjects
! _ROReMaterials
! _ROPoint
! _ROOpen
```

## 相機實機（英文介面）

1. 先存 `.3dm`（未存檔會停）。作用中視埠必須是 Perspective。
2. Rhino：`ROCamera` 開持續寫 `_LoopFlow_Config/loopflow_R2O/live/camera.json`。
3. OctaneRender 2027.1：跑測檔根 `lua\R2O_Camera.lua`（Ctrl+Q）。套用一次後腳本結束，視角接著更新。失敗才彈窗。
4. 場景用唯一 Render Target 接上的相機（Thin Lens 在外面或收回去都可以）。成功不彈窗。轉 Rhino 視角後再按一次 Ctrl+Q 才會跟上。
5. 熱鍵：跑 `__Open_Shortcuts.lua` 編輯 `R2O_Shortcuts.txt` → 跑 `__Setup_Shortcuts.lua` → 重掃 Octane 腳本資料夾。deploy Lua 後須再跑 Setup。

## 模型實機（英文介面）

1. 先存 `.3dm`。建築等實模放在要匯出的父圖層（含子圖層；例如 `R2O::MDL::Architecture`）。不想匯出的圖層名稱加 `//`。
2. 若 Rhino 已開著舊腳本：先關再開，再跑 `ROModels`。應連續出現三個視窗：Exclude Token → 圖層樹 → 幾何類別（Point／Curve 預設不勾）。Rhino 9 這三個視窗在畫面中央，按鈕高度與 Rhino 8 相同，圖層只列最上層。三個視窗之後不再出現 USD Export Options，直接開 Rhino 的 Detailed Mesh Settings。命令列不該停在 `USD Export Options`。取消網格視窗不會寫檔。寫 `_LoopFlow_Config/loopflow_R2O/models/R2O.usdz`。不自動存檔；隱藏／鎖定也會匯出。圖塊進 Octane 應留在原位，不堆在原點。
3. OctaneRender 2027.1：第一次把場景載入這份 `R2O.usdz` 並接材質。接口＝Rhino **材質名稱**：不同圖層／物件只要名稱相同就是同一個接口。
4. 再改幾何、再跑 `ROModels` 覆寫同一檔。Octane 不必關。應出現「The new model is ready」視窗，`models/` 多出 `R2O_waiting.usdz`。在 Octane 跑 `R2O_Update_Model.lua`：模型更新、外部材質仍接著、舊檔留時戳。**不要**按 Reload mesh／Load new mesh。接口是 Rhino 材質名稱（`material_`＋名稱）；圖層沒指定材質時是完整圖層路徑。材質名與末端圖層節點名只留英文、數字與底線，其餘字元改成 `_`；加完仍相同才加 `_2`。這套字元以外的名字會讓 Octane 不建立接口。從舊的長名稱改過來的第一次重匯要重接一次 Universal；之後名稱不變則接線應留著。失敗時舊 `R2O.usdz` 應仍在。Camera／Point 檔不該被刪。Rhino 裡的圖層名在匯出結束後會還原。

## 點位實機（英文介面）

1. 先存 `.3dm`。點或 Block 放在 `R2O::` 子圖層（例如 `R2O::LT_Points::Downlight`）。
2. Rhino：`ROPoint` 寫 `_LoopFlow_Config/loopflow_R2O/live/point.json`。再跑一次時，上一份留成同層 `point_YYMMDD_HHMMSS.json`，對照在設定根 `r2o_point.log`。
3. OctaneRender 2027.1：跑 `R2O_Point.lua`（無預設熱鍵）套用 `point.json` 一次後腳本結束。要舊點位時跑 `R2O_Point_Rollback.lua`，從 `live/` 選時戳檔。`point.json` 不該被這支改寫。再跑 `R2O_Point.lua` 回到最新。
   USD 放在 .ocs 旁的 `USD` 資料夾、檔名同圖層最後一層時，再跑 `R2O_Connect.lua` 會自動接上。放在別處時會請你選資料夾，存檔後下次自動使用。
4. Scatter 與 `R2O_Point_Geometry` 應在 node graph **`R2O_Point`** 內，前綴 `R2O_Point_`。場景接這個圖表的幾何輸出。各 Scatter 的幾何輸入仍在圖內手動接 USD／燈具。第二次跑腳本應出現 `[Update]`，已接上的不重複接。已接好的 Proxy 不該被拆掉。刪掉 Rhino 某類型後再跑一次，對應受管節點應被刪。
5. 不要與 1.x 舊節點名混用。deploy Lua 後若改過熱鍵表，再跑 Setup。

## 選取組件 Objects 實機（英文介面）

1. 先存 `.3dm`。資產 Block 建議在 `USD::`。
2. **先選物件**，再跑 `ROObjects`。沒選就應擋住。寫 `_LoopFlow_Config/loopflow_R2O/models/R2O_Objects_YYMMDD_時分秒.usdz`。不覆蓋舊檔。跑完物件應仍在原位，檔案不該被自動存檔。
3. Octane：**沒有** Objects 腳本。自己載入這份新 USDZ。不要 Reload／Load new mesh。

## 重新命名材質實機（英文介面）

1. 先存 `.3dm`。跑 `ROReMaterials`，視窗列出最上層圖層，以及底下還有子圖層的圖層（縮排）。勾選後按 OK。
2. 有名稱改變或沒處理的圖層才出現清單視窗，沒處理的在最前面；**Open Log** 開 `r2o_materials.log`。都沒有就只在命令列印一行。
3. 外觀、隱藏與鎖定都不變。`Undo` 一次全部還原。
4. 再跑 `ROModels`，在 Octane 跑 `R2O_Update_Model.lua`，列出的新舊接口應與清單相同。

## Authoring 實機（英文介面；不擴功能）

1. 跑 `wip/tools/deploy_dev_lua.ps1` 把 Git Lua 拷到測檔根 `lua\`。**已存在的 `R2O_Shortcuts.txt` 不會被覆蓋**；若該表沒有 Auto 四行，用編輯器補上（見 `資料契約.md`）或刪掉該表再 deploy。
2. OctaneRender 2027.1：跑 `__Setup_Shortcuts.lua`，再重掃腳本資料夾。
3. 四支操作（家中 **已通過**）：
   - `Auto_Align_Nodes`（Alt+A）：選取要對齊的 nodes 後執行，並設定間距。
   - `Auto_Convert_StdSurf_to_Universal`（Shift+M）：選取 USDZ node 後執行，將所有材質轉換為 Universal。
   - `Auto_PBR_Universal`（Ctrl+Shift+T）：執行後彈窗選擇 PBR 貼圖資料夾，自動建立打包好的材質球。albedo 前加 Color correction。
   - `Auto_PBR_Switch_UV`（Ctrl+T）：在 `Auto_PBR_Universal` 材質球內，任選一個 node 後執行，切換 UV 模式。
   - `MatchMaterials`（無預設熱鍵）：選接收材質的 USDZ 後執行，視窗單選來源模型，同名材質 Pin 套上來源材質。
   - `PatternProbe`（無預設熱鍵）：選還沒分割的材料會複製成 `名稱_PT_01` 並接上新的 PatternProbe。

## Open／Health 實機（英文介面）

1. 先存 `.3dm`。關再開 Rhino 後跑 `ROOpen`。
2. 應出現英文對話框：摘要含 Config 路徑、Camera／Point／Models／Objects 時間。四顆等寬按鈕 **Open Config → Open live → Open models → Open Docs**。
3. 未存檔應擋住。不該改來源 `.3dm`、不該寫交換檔。
4. **Open Docs** 開 GitHub `docs/README.md`（開發期 `v2-development`）。合入整合分支前該頁可能還不在遠端。

## 不經 Rhino 按鈕

- Octane 測試入口：工作檔  
  `<LOOPFLOW_R2O_WORKFILES_ROOT>\_LoopFlow_Config\loopflow_R2O\lua\`  
  （家中：`E:\Dropbox (個人)\LoopFlow_Series\Workfiles\WIP_R2O\_LoopFlow_Config\loopflow_R2O\lua`）。  
  Git：`wip/src/octane/entrypoints\`；拷貝腳本 `wip/tools/deploy_dev_lua.ps1`。  
  檔：`R2O_Camera.lua`、`R2O_Point.lua`（已接功能）、`R2O_Update_Model.lua`、`R2O_Connect.lua`、`R2O_Point_Rollback.lua`、`R2O_Open.lua`、`__Open_Shortcuts.lua`、`__Setup_Shortcuts.lua`、`R2O_Shortcuts.txt`、Authoring 四支 `Auto_*.lua`（1.x 原樣）。不要蓋 1.x AppData。

## 變更紀錄

| 日期 | 說明 |
|---|---|
| 2026-12-31 | 新增 `ROReMaterials`。版號 `2.2.0` |
| 2026-12-31 | `R2O_Model.lua` 改名 `R2O_Update_Model.lua`（未發布過舊名）；`R2O_Connect.lua` 可選資料夾。版號 `2.2.0` |
| 2026-12-31 | 新增 AI 入口與 `R2O_Connect.lua`（依名稱把 USD 接到 Scatter）；Octane 腳本先認 .ocs 旁的專案。版號 `2.2.0` |
| 2026-11-09 | 材質名與節點名只留英文、數字與底線，其餘字元改成 `_`。進版 `2.0.15` |
| 2026-11-08 | 相機：套用唯一 Render Target 接上的相機。Thin Lens 在外面或包在裡面都可以。成功不彈窗。進版 `2.0.14` |
| 2026-11-07 | 點位：每次套用（含重新匯入）受管 Scatter 依名稱由左到右重排。進版 `2.0.13` |
| 2026-11-07 | Models／Objects：同名子圖層節點帶父層名；每個末端圖層自己一個接口並保留 shader。匯出後寫回各層自己的可見／鎖定。進版 `2.0.12` |
| 2026-11-06 | Models：材質接口跟 Rhino 材質名稱走；圖層節點只用 ASCII，撞名加 `_2`。Rhino 8 與 OctaneRender Studio+ 2026.6 通過（匯出、新增、刪除、新圖層）。進版 `2.0.11` |
| 2026-11-04 | 點位：Scatter 與 `R2O_Point_Geometry` 包進有幾何輸出的 `R2O_Point`。Package Manager `2.0.10` 升版拷 Lua、Rhino 圖層新增／刪除後再同步通過。現行驗收 Octane 為 Studio+ 2026.6 |
| 2026-11-03 | 點位：Scatter 輸出接到 `R2O_Point_Geometry`。現行驗收 Octane 為 Studio+ 2026.6。關再開重讀 USD、Lua 鎖畫面仍是 2026.4 的確認 |
| 2026-08-30 | G02：正式工具列巨集 `! _ROCamera` 等；開發 ScriptEditor 巨集分開寫 |
| 2026-08-29 | Authoring 四支 Auto 家中實機通過；操作說明寫入工作流程／契約 |
| 2026-08-30 | G02 `0.1.1`：yak 含 Octane Lua；第一次跑指令拷到「文件\LoopFlow」；Lua 不再每案一份 |
| 2026-08-29 | `ROOpen`：Health 摘要＋四顆等寬 Config／live／models／Docs（GitHub `docs/README.md`） |
| 2026-08-29 | Rhino 指令改連寫：`ROCamera`／`ROCameraPush`／`ROModels`／`ROObjects`／`ROPoint`／`ROOpen`（Lua 檔名不變） |
| 2026-08-29 | `_-Export` 一律 TEMP `R2O.usdz` 再拷 pending（不再用 8.3 原地寫） |
| 2026-08-29 | 入口隔離 R2B／R2O；USDZ 內檔改 `R2O.usda`（勿留 `_pending`） |
| 2026-08-29 | Objects：`ROObjects`／`models/R2O_Objects_時戳.usdz`；Models 曾用 `R2O_Models.usdz` |
| 2026-08-29 | Models 合入 `v2-development` |
| 2026-08-29 | Models 更新：關再開 Octane；不要 Reload／Load new mesh（2026.4 限制） |
| 2026-08-29 | Models 三步視窗＋`_-Export` 走 8.3／TEMP（修括號路徑寫不出） |
| 2026-08-29 | Models：`ROModels`／`models/models.usdz`；Octane 手動置換 |
| 2026-08-29 | 相機＋點位合入 `v2-development` |
| 2026-08-29 | 點位實機通過：場景根 Scatter；第二次套用有更新 |
| 2026-08-29 | Point Scatter 改放場景根（有接腳、不必炸開）；受管＝前綴 |
| 2026-08-29 | 第二次套用改從整場找 Scatter 再 Update（對齊 1.x） |
| 2026-08-29 | Point 兩端：`ROPoint`／`live/point.json`；Octane 套用一次 |
| 2026-08-29 | 熱鍵實機通過；新增功能先填 1.x 預設鍵 |
| 2026-08-29 | LiveLink 熱鍵：`__Open_Shortcuts.lua`／`__Setup_Shortcuts.lua`；相機中文路徑已通過 |
| 2026-08-29 | Octane 相機改回 Ctrl+Q 套用一次（realtime 會鎖 UI） |
| 2026-08-29 | Octane 測試 Lua：工作檔 `_LoopFlow_Config/loopflow_R2O/lua`（Git 空殼＋deploy 腳本） |
| 2026-08-29 | 發布契約：Rhino yak 只含指令／RUI；Octane Lua 不進包 |
| 2026-08-28 | 註明 Octane stub Lua 入口測法（對齊 Rhino entrypoints） |
| 2026-08-27 | 初版：自系統設定抽出完整指令清單與巨集 |
