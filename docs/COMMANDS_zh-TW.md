# LoopFlow R2O 指令說明

[使用說明總覽](./USER_GUIDE_zh-TW.md) · [安裝](../README_zh-TW.md)

先儲存 Rhino 的 .3dm。以下名稱可在 Rhino 命令列執行，也可使用 LoopFlow R2O 工具列。

## Rhino

| 指令 | 用途 |
|---|---|
| `ROOpen` | 開啟專案設定、交換檔資料夾與使用說明。 |
| `ROModels` | 選圖層匯出有材質的主模型 `R2O.usdz`。第一次在 Octane 載入並接材質。再次匯出前先關閉已開啟的 `R2O.usdz`；匯出完成後重新開啟這份檔，模型就會更新。關閉再開 Octane 也可以。 |
| `ROObjects` | 將目前選取的物件匯成獨立 USDZ，供 Octane 自行載入。 |
| `ROCamera` | 開啟或關閉作用視角的持續寫出。 |
| `ROCameraPush` | 將目前視角寫出一次；在相機按鈕上按右鍵。 |
| `ROPoint` | 寫出 `R2O::` 子圖層中的 Point 與 Block，供 Octane 對齊燈具及家具。 |

主模型的材質接口依 Rhino 材質名稱；改名後須在 Octane 重新接線。再次匯出前先關閉 Octane 已開啟的 `R2O.usdz`。匯出完成後重新開啟這份檔即可看到新模型；關閉再開 Octane 也可以。點位請放在 `R2O::` 的子圖層，父層不放 Point 或 Block。

## Octane 腳本

| 腳本 | 用途 |
|---|---|
| `R2O_Camera.lua` | 將 Rhino 視角套用到場景相機一次；若有多個 Render Target，先選要使用的那一個。 |
| `R2O_Point.lua` | 將最新點位建立為 Scatter；把對應燈具或家具接到 Scatter，並將圖表輸出接入場景。 |
| `R2O_Point_Rollback.lua` | 選用先前發布的點位。 |

## Authoring 輔助腳本

這些腳本協助整理 Octane 節點，不參與 Rhino 同步。

| 腳本 | 用途 |
|---|---|
| `Auto_Align_Nodes` | 先選至少兩個節點，再排列並設定間距。 |
| `Auto_Convert_StdSurf_to_Universal` | 先選一個或多個 USDZ 節點，將其中的 Standard Surface 材質轉為 Universal。 |
| `Auto_PBR_Universal` | 選貼圖資料夾建立 PBR 材質；若先選節點，新材質會建立在該節點附近。 |
| `Auto_PBR_Switch_UV` | 選取 PBR 材質圖表或其中任一節點，切換 UV 模式；已開啟圖表時也可直接執行。 |
| `BatchConnect` | 同時選來源與目標節點；選多個同類型目標可一次接上相符接口。 |
| `MatchMaterials` | 把一個模型的材質套到其他方案。先選要接收材質的 USDZ 模型（可多選），執行後選一個來源模型，材質名稱相同的就會套上。 |
| `PatternProbe` | 先選一個 Auto PBR 材質，建立可調接縫與錯位的鋪排效果；若同時選一顆 PatternProbe，會接到該節點。 |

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

[LoopFlow R2O 導覽](./README.md) · [使用說明總覽](./USER_GUIDE_zh-TW.md) · 指令說明
