# LoopFlow R2O 指令說明

[使用說明總覽](./USER_GUIDE_zh-TW.md) · [安裝](../README_zh-TW.md)

先儲存 Rhino 的 .3dm。以下名稱可在 Rhino 命令列執行，也可使用 LoopFlow R2O 工具列，按鈕名稱就是指令拆開的英文，例如 `ROModels` 是 **R2O Models**。

## Rhino

| 指令 | 用途 |
|---|---|
| `ROOpen` | 開啟專案設定、交換檔資料夾與使用說明。 |
| `ROModels` | 選圖層匯出有材質的主模型 `R2O.usdz`。第一次在 Octane 載入並接材質；之後每次匯出，在 Octane 執行 `R2O_Update_Model.lua` 更新。 |
| `ROObjects` | 將目前選取的物件匯成獨立 USDZ，供 Octane 自行載入；在模型按鈕上按右鍵。 |
| `ROReMaterials` | 依圖層名稱重新命名材質。操作見下方。 |
| `ROCamera` | 開啟或關閉作用視角的持續寫出。 |
| `ROCameraPush` | 將目前視角寫出一次；在相機按鈕上按右鍵。 |
| `ROPoint` | 寫出 `R2O::` 子圖層中的 Point 與 Block，供 Octane 對齊燈具及家具。 |

### 材質接口名稱

Octane 裡的材質接口跟著 **Rhino 圖層的材質名稱**。名稱不變，接線就不會斷。

1. 在 Rhino 先替每個圖層建立材質，圖層名稱使用英文、數字與底線。執行 `ROReMaterials` 可以一次建立並命名好。
2. 執行 `ROModels`，在 Octane 載入 `R2O.usdz`，就會看到同名的接口。
3. 在接口接上你的材質。之後改形狀、增減物件或圖層，接線都會保留。

- 只有 Rhino 的材質改名時，才會變成新接口，需要重接一次。
- 不同圖層用同名的材質，會共用一個接口。
- 圖層沒有指定材質時，整個圖層共用一個以圖層路徑命名的接口，例如 `Model_Floor`。之後才指定材質或圖層改名，都要重接一次。
- Block 裡的每個零件，使用零件自己圖層的材質。零件的材質設成 By Parent 時，使用 Block 所在圖層的材質。
- 中文與符號在接口名稱裡會變成底線；整個名稱都是中文時會顯示成 `unnamed`。接線一樣會保留，但不容易辨認。

### 用 ROReMaterials 命名材質

1. 執行 `ROReMaterials`，勾選要處理的父圖層，可以勾選多個，再按 OK。底下所有層級都會處理。
2. 有名稱改變，或有圖層沒處理時，會列出清單。都沒有就不會出現視窗。
3. 下次更新 Octane 的模型後，依清單把改名的接口重接一次。

材質只改名稱，外觀不變。不滿意時，在 Rhino 執行一次 `Undo` 就會全部還原。每次的新舊名稱都記在 `_LoopFlow_Config/loopflow_R2O/r2o_materials.log`。

| 圖層 | 材質名稱 |
|---|---|
| 三層以上，例如 `M3D::Wall::Wood` | 去掉最上層：`Wall::Wood` |
| 兩層，例如 `Wall::Wood` | 完整名稱：`Wall::Wood` |
| 一層，例如 `Wood` | `Wood` |
| `M3D::20_DW`（LoopFlow Nexus 的門窗） | `20_DW` |

| 情況 | 結果 |
|---|---|
| 多個圖層共用一個材質 | 各自得到一份相同外觀的材質。 |
| 圖層沒有材質 | 用圖層顏色建立一個。 |
| 物件自己指定的材質 | 不改。 |
| 名稱已經被使用中的另一個材質占用 | 這個圖層不改，列在清單最前面。 |
| 沒有物件的父圖層、名稱含 `//` 的圖層、參考檔的圖層 | 略過。 |

點位請放在 `R2O::` 的子圖層，父層不放 Point 或 Block。

## Octane 腳本

| 腳本 | 用途 |
|---|---|
| `R2O_Camera.lua` | 將 Rhino 視角套用到場景相機一次；若有多個 Render Target，先選要使用的那一個。 |
| `R2O_Update_Model.lua` | 把場景裡的模型換成最新匯出的版本，已接好的材質保留。操作見下方。 |
| `R2O_Point.lua` | 將最新點位建立為 Scatter；把對應燈具或家具接到 Scatter，並將圖表輸出接入場景。 |
| `R2O_Connect.lua` | 依名稱把 USD 接到還沒接的 Scatter。操作見下方。 |
| `R2O_Point_Rollback.lua` | 選用先前發布的點位。 |

點位與相機腳本會先使用 .ocs 旁邊的專案；旁邊沒有 `_LoopFlow_Config` 時，才使用這台電腦最近從 Rhino 送出的專案。

### 用 R2O_Connect 接上 USD

1. 把 USDZ 放進 .ocs 旁邊的 `USD` 資料夾，檔名與 Rhino 圖層的最後一層相同。例如 `R2O::Furniture::Chair` 對應 `Chair.usdz`。
2. 執行 `R2O_Point.lua`，再執行 `R2O_Connect.lua`。

檔案也可以放在別的地方。腳本依下面的順序找，全部找得到就不會出現選擇視窗：

1. .ocs 旁邊的 `USD` 資料夾。
2. 這個場景已接上的 USD 所在的資料夾。選過一次並儲存場景後，下次會自動使用。

兩種資料夾都沒有時，會直接開視窗讓你選。只缺部分檔案時，結果視窗會問要不要選別的資料夾，按 Enter 就略過。

已經接好的 Scatter 不會更動。某種構件在 Rhino 全部刪除後又加回來時，再執行一次就會接回原本的 USD，材質也還在。缺少的檔案會列在結果裡。圖層名稱若有中文或空白，檔名中的這些字元改成 `_`。沒有預設熱鍵。

### 用 R2O_Update_Model 更新模型

1. 在 Rhino 執行 `ROModels`。Octane 不必關閉；模型正在使用時，Rhino 會提示新模型已準備好。
2. 在 Octane 執行 `R2O_Update_Model.lua`。
3. 完成後會列出新增的材質接口，以及需要重新接線的材質。
4. 儲存 Octane 場景。

| 情況 | 結果 |
|---|---|
| 材質名稱沒變 | 接好的材質保留。 |
| Rhino 新增了材質 | 模型多出一個材質接口，先使用匯出時的材質。 |
| Rhino 的材質改名或刪除 | 舊接口消失。接在外面的材質仍留在場景，可以重新接線。 |

舊模型會留在同一個資料夾，檔名帶有匯出時間。換不成功時場景維持舊模型，並顯示原因。

用 LoopFlow ToolBox 從 Blender 匯出的 USDZ 也可以用這支腳本更新。預設熱鍵是 `Ctrl+U`。

---

## Authoring 輔助腳本

這些腳本協助整理 Octane 節點，不參與 Rhino 同步。

| 腳本 | 用途 |
|---|---|
| `Auto_Align_Nodes` | 先選至少兩個節點，再排列並設定間距。 |
| `Auto_Convert_StdSurf_to_Universal` | 先選一個或多個 USDZ 節點，將其中的 Standard Surface 材質轉為 Universal。 |
| `Auto_PBR_Universal` | 選貼圖資料夾建立 PBR 材質；若先選節點，新材質會建立在該節點附近。 |
| `Auto_PBR_Switch_UV` | 選取 PBR 材質圖表或其中任一節點，切換 UV 模式；已開啟圖表時也可直接執行。 |
| `BatchConnect` | 把選取的來源節點一次接到多個同類型節點。操作見下方。 |
| `MatchMaterials` | 把一個模型的材質套到其他方案。操作見下方。 |
| `PatternProbe` | 為 Auto PBR 材質加上可調接縫與錯位的磁磚或板材分割。操作見下方。 |

---

### 用 BatchConnect 一次接好多個節點

1. 在同一個 Node Graph 裡，同時選取來源節點和所有要接的目標節點。
2. 按 `Shift+C`，或執行 `BatchConnect`。

| 選取時 | 說明 |
|---|---|
| 目標節點 | 必須是同一種類型，而且是選取中數量最多的類型。 |
| 來源節點 | 可以同時選多個，會各自接到對應的接口。 |

如果來源可以接到目標的多個接口，例如一張貼圖同時能接顏色與粗糙度，請先手動把它接到其中一個目標，再選取全部執行，其他目標就會接到相同的接口。

目標接口原本接著別的節點時，會換成這次的來源。完成後不會跳出視窗；無法判斷怎麼接時會顯示原因，場景不變。

USDZ 模型與打包好的材質圖表不適用；要在模型之間套用材質，請用 `MatchMaterials`。

---

### 用 MatchMaterials 套用材質到其他方案

1. 在 Octane 選取要接收材質的 USDZ 模型，一個或多個。來源模型不要選。
2. 執行 `MatchMaterials`，在視窗選一個來源模型，按 OK。
3. 完成後會顯示共用、複製與保留的材質數量。

| 來源的材質 | 套用後 |
|---|---|
| 已展開、接在模型外面 | 所有模型共用同一個材質，改一次全部一起變。 |
| 沒有展開 | 各模型得到自己的一份，之後可以分別調整。 |

再次執行時，接收模型裡沒有展開的材質會重新換成來源的版本，先前的調整會被蓋掉。想保留某個方案專屬的材質，先在 Octane 把它展開；已展開的材質不會被更動。名稱對不上的材質也不會更動。

這支腳本沒有預設熱鍵。需要時執行 `__Open_Shortcuts.lua` 填入熱鍵，再執行 `__Setup_Shortcuts.lua` 並重新掃描腳本資料夾。

---

### 用 PatternProbe 建立磁磚與板材分割

1. 先用 `Auto_PBR_Universal` 建立材質。
2. 選取一個材質，執行 `PatternProbe`。
3. 把新的材質接到模型，再選取 `PatternProbe` 節點調整參數，不必進入節點。

| 選取的內容 | 結果 |
|---|---|
| 還沒分割的材質 | 複製成 `名稱_PT_01`，並接上新的 PatternProbe。原本的材質不變。 |
| 已經分割過的材質 | 不再複製，直接改接新的 PatternProbe。 |
| 材質加上一個 PatternProbe | 接到選取的 PatternProbe，多個材質可以共用同一組分割設定。 |

每次只能選一個材質，最多再加一個 PatternProbe。

| 參數 | 用途 |
|---|---|
| Pattern | 排列方式：0 直縫、1 二分之一錯縫、2 三分之一錯縫、3 四分之一錯縫。 |
| Width cm、Height cm | 單片的寬與高。 |
| Joint cm、Depth cm、Bevel cm | 接縫的寬度、深度與倒角。 |
| Texture | 0 貼圖連續，1 每片隨機位移。 |
| Texture scale | 貼圖大小，不影響單片尺寸。 |
| Brightness | 每片之間的明暗差異，0 為沒有差異。 |
| Seed | 更換隨機結果。 |
| Texture groups、Group 1～3 | 把各片隨機分成 2 或 3 組，分別調整貼圖大小、位移與旋轉。 |

尺寸以公分計算，適用以公分建模的模型。轉角兩側的分割不會自動對齊。這支腳本沒有預設熱鍵，完成後不會跳出視窗。

## 由 AI 操作

AI 不會按這些按鈕，而是依隨附的 AI 操作說明執行同樣的功能。AI 用 MCP 直接執行任一 `RO` 指令，或任一支 Octane 腳本時，不會開視窗，也不會動到檔案，只會取得這份說明；你自己執行時不受影響。也可以直接問 AI 這頁的指令怎麼用。連線方式與提示句見 [可與 AI 協作](../README_zh-TW.md#可與-ai-協作)。

---

[LoopFlow R2O 導覽](./README.md) · [使用說明總覽](./USER_GUIDE_zh-TW.md) · 指令說明 · [Path Alias](https://github.com/ChihyuTsai-Oli/PathAlias/blob/main/README_zh-TW.md)
