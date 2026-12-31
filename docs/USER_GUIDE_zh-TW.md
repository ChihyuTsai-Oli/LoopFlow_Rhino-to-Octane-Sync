# LoopFlow R2O 使用說明總覽

Rhino 把模型、相機與點位單向送到 Octane。各功能可以分開使用。安裝見 [專案主頁](../README_zh-TW.md)，操作見 [指令說明](./COMMANDS_zh-TW.md)。

先儲存 Rhino 的 .3dm；檔案所在資料夾就是專案的作業資料夾。

| 目的 | Rhino | Octane |
|---|---|---|
| 更新主模型 | `ROModels` | 第一次在 Octane 載入 `R2O.usdz` 並接材質。之後每次匯出，執行 `R2O_Update_Model.lua` 換成新模型。 |
| 加入選取物件 | `ROObjects` | 把這次匯出的 USDZ 載入 Octane，當作獨立組件。 |
| 命名材質 | `ROReMaterials` | 更新模型後，依清單重接改名的接口。 |
| 同步視角 | `ROCamera` 或 `ROCameraPush` | 執行 `R2O_Camera.lua` 套用一次 |
| 對齊燈具、家具 | `ROPoint` | 執行 `R2O_Point.lua`，再執行 `R2O_Connect.lua` 自動接上 USD |
| 查看專案資料 | `ROOpen` | — |

建議先在 Rhino 執行 `ROReMaterials`，替每個圖層建立並命名材質，再匯出。Octane 的接口會用相同名稱，之後模型怎麼改，接線都會保留；只有材質改名才要重接。說明見[材質接口名稱](./COMMANDS_zh-TW.md#材質接口名稱)。Octane 開著模型時也可以直接跑 `ROModels`；新模型會先存在旁邊，在 Octane 執行 `R2O_Update_Model.lua` 才換上。不要用 Reload mesh 或 Load new mesh。

把 .ocs 存在 .3dm 的同一個資料夾，Octane 就會固定使用這個專案的點位與相機。

使用 OctaneRender 2027.1 時，請把專案放在英文路徑；這個版本無法從含中文的路徑載入 USDZ。

想用問答方式了解功能，或請 AI 代為操作，把「文件\LoopFlow\Rhino to OctaneRender Sync\AI_GUIDE_TW.md」交給 AI。

---

[LoopFlow R2O 導覽](./README.md) · 使用說明總覽 · [指令說明](./COMMANDS_zh-TW.md) · [Path Alias](https://github.com/ChihyuTsai-Oli/PathAlias/blob/main/README_zh-TW.md)
