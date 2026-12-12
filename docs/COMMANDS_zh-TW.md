# LoopFlow R2O 指令說明

[使用總覽](./USER_GUIDE_zh-TW.md) · [安裝](../README_zh-TW.md)

先儲存 Rhino 的 .3dm。以下名稱可在 Rhino 命令列執行，也可使用 LoopFlow R2O 工具列。

## Rhino

| 指令 | 用途 |
|---|---|
| `ROOpen` | 開啟專案設定、交換檔資料夾與使用說明。 |
| `ROModels` | 選圖層匯出有材質的主模型 `R2O.usdz`。Octane 首次載入並接材質；之後更新請關閉再開 Octane。 |
| `ROObjects` | 將目前選取的物件匯成獨立 USDZ，供 Octane 自行載入。 |
| `ROCamera` | 開啟或關閉作用視角的持續寫出。 |
| `ROCameraPush` | 將目前視角寫出一次；在相機按鈕上按右鍵。 |
| `ROPoint` | 寫出 `R2O::` 子圖層中的 Point 與 Block，供 Octane 對齊燈具及家具。 |

主模型的材質接口依 Rhino 材質名稱；改名後須在 Octane 重新接線。點位請放在 `R2O::` 的子圖層，父層不放 Point 或 Block。

## Octane 腳本

| 腳本 | 用途 |
|---|---|
| `R2O_Camera.lua` | 將 Rhino 視角套用到目前場景的相機一次。 |
| `R2O_Point.lua` | 將最新點位建立為 Scatter；把對應燈具或家具接到 Scatter，並將圖表輸出接入場景。 |
| `R2O_Point_Rollback.lua` | 選用先前發布的點位。 |

## Authoring 輔助腳本

這些腳本協助整理 Octane 節點，不參與 Rhino 同步。

| 腳本 | 用途 |
|---|---|
| `Auto_Align_Nodes` | 排列所選節點。 |
| `Auto_Convert_StdSurf_to_Universal` | 將所選材質轉為 Universal。 |
| `Auto_PBR_Universal` | 從貼圖資料夾建立 PBR 材質。 |
| `Auto_PBR_Switch_UV` | 切換 PBR 材質的 UV 模式。 |
| `BatchConnect` | 批次連接相符的節點接口。 |
| `PatternProbe` | 為材質建立或接上 PatternProbe 效果。 |
