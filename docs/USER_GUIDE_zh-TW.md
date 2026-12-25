# LoopFlow R2O 使用說明總覽

Rhino 把模型、相機與點位單向送到 Octane。各功能可以分開使用。安裝見 [專案主頁](../README_zh-TW.md)，操作見 [指令說明](./COMMANDS_zh-TW.md)。

先儲存 Rhino 的 .3dm；檔案所在資料夾就是專案的作業資料夾。

| 目的 | Rhino | Octane |
|---|---|---|
| 更新主模型 | `ROModels` | 首次載入 `R2O.usdz`；更新後關閉再開 Octane |
| 加入選取物件 | `ROObjects` | 載入新匯出的 USDZ |
| 同步視角 | `ROCamera` 或 `ROCameraPush` | 執行 `R2O_Camera.lua` 套用一次 |
| 對齊燈具、家具 | `ROPoint` | 執行 `R2O_Point.lua` |
| 查看專案資料 | `ROOpen` | — |

主模型在 Octane 接好的材質會依 Rhino 材質名稱保留；改名後須重新接線。再次跑 `ROModels` 前，先在 Octane 關閉已開啟的 `R2O.usdz`，否則覆寫會失敗。更新主模型請關閉再開 Octane，避免以 Reload mesh 或 Load new mesh 取代。

---

[LoopFlow R2O 導覽](./README.md) · 使用說明總覽 · [指令說明](./COMMANDS_zh-TW.md)
