# LoopFlow R2O 使用說明總覽

Rhino 把模型、相機與點位單向送到 Octane。各功能可以分開使用。安裝見 [專案主頁](../README_zh-TW.md)，操作見 [指令說明](./COMMANDS_zh-TW.md)。

先儲存 Rhino 的 .3dm；檔案所在資料夾就是專案的作業資料夾。

| 目的 | Rhino | Octane |
|---|---|---|
| 更新主模型 | `ROModels` | 第一次在 Octane 載入 `R2O.usdz` 並接材質。之後每次匯出，執行 `R2O_Model.lua` 換成新模型。 |
| 加入選取物件 | `ROObjects` | 把這次匯出的 USDZ 載入 Octane，當作獨立組件。 |
| 同步視角 | `ROCamera` 或 `ROCameraPush` | 執行 `R2O_Camera.lua` 套用一次 |
| 對齊燈具、家具 | `ROPoint` | 執行 `R2O_Point.lua` |
| 查看專案資料 | `ROOpen` | — |

主模型在 Octane 接好的材質會依 Rhino 材質名稱保留；改名後須重新接線。Octane 開著模型時也可以直接跑 `ROModels`；新模型會先存在旁邊，在 Octane 執行 `R2O_Model.lua` 才換上。不要用 Reload mesh 或 Load new mesh。

使用 OctaneRender 2027.1 時，請把專案放在英文路徑；這個版本無法從含中文的路徑載入 USDZ。

---

[LoopFlow R2O 導覽](./README.md) · 使用說明總覽 · [指令說明](./COMMANDS_zh-TW.md) · [Path Alias](https://github.com/ChihyuTsai-Oli/PathAlias/blob/main/README_zh-TW.md)
