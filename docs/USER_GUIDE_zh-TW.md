# LoopFlow R2O 使用說明總覽

> 同一專案不要混用舊版的工具列、套件或 Octane Lua。
>
> 一分鐘理解怎麼運作。按鈕與逐步操作見 [指令逐項說明](./COMMANDS_zh-TW.md)。產品介紹與安裝見 [專案主頁](../README_zh-TW.md)。

## 核心邏輯：單向、分通道

**Rhino 產出，Octane 讀取。** 不會從 Octane 改回 Rhino。

1. **先把 `.3dm` 存檔。** 未存檔就不能發布。設定與交換檔都放在這份檔案旁邊，不寫死某台電腦的路徑。
2. **各通道獨立。** 模型、選取物件、相機、點位可以分開跑，沒有必須一次做完的固定流水線。
3. **成對使用。** Rhino 的 `ROModels` 對 Octane 載入／關再開 `R2O.usdz`；`ROObjects` 對自行載入時戳 USDZ。不要交叉拿檔。

模型同步的重點是：不管更新幾次，Octane 裡已經接好的同名材質接口可以留下。有指定材質時，接口跟 **Rhino 材質名稱** 走；沒指定時用圖層完整路徑。

## 專案以資料夾為單位

已存檔的 `.3dm` 所在資料夾就是作業資料夾。LoopFlow 會在同一層建立：

```text
_LoopFlow_Config/loopflow_R2O/
  live/      ← 相機、點位、上一份留下的 point_YYMMDD_HHMMSS.json
  models/    ← R2O.usdz、上一份留下的 R2O_YYMMDD_HHMMSS.usdz、選取物件的時戳 USDZ
```

再次執行 `ROModels` 時，上一份 `R2O.usdz` 會改名留在同一層。Octane 仍讀沒有時戳的 `R2O.usdz`。時間對照在設定根的 `r2o_models.log`。再次執行 `ROPoint` 時，上一份 `point.json` 同樣留在 `live/`。對照在 `r2o_point.log`。

Octane Lua 不放在專案裡。預設在「文件\LoopFlow\Rhino to OctaneRender Sync\lua」，也可整包放到別處，再把 Octane Script directory 指過去。預設資料夾不見時，跑任一正式指令會再拷一份到這個位置。

換電腦時把整個專案資料夾一起搬即可。

## 兩端怎麼對

| 你要做的事 | Rhino | Octane |
|---|---|---|
| 主模型（有材質） | `ROModels` | 第一次載入 `R2O.usdz`；之後覆寫同一檔則**關再開** |
| 選取物件 | `ROObjects` | 自行載入時戳 USDZ |
| 相機 | `ROCamera` 開／關；右鍵 `ROCameraPush` 推一次 | 跑 `R2O_Camera.lua`（Ctrl+Q）套用一次 |
| 點位（燈／家具） | `ROPoint` | 跑 `R2O_Point.lua` 套用最新；`R2O_Point_Rollback.lua` 可選舊檔 |
| 看設定與說明 | `ROOpen` | （目前無對等面板） |

Rhino 工具列 **LoopFlow R2O** 有四顆鈕。左鍵懸停是 **R2O Config**、**R2O Model**（按鈕面是 **R2O Models**）、**R2O Camera**、**R2O Point**。右鍵懸停是 **R2O Objects**、**R2O Camera Push**。Authoring 不在這份工具列。

Rhino 8 與 Rhino 9 用同一份套件。Rhino 9 的圖層清單只列最上層，選到的子圖層仍一起匯出。`ROModels` 在 Rhino 9 接著開 Detailed Mesh Settings；取消就不會寫檔。`ROObjects` 不開這個網格視窗。

## 幾個要先懂的名詞

| 名詞 | 意思 |
|---|---|
| **作業資料夾** | 已存檔 `.3dm` 所在層。 |
| **關再開** | 主模型更新後關掉 Octane 再開，已連結的 USDZ 才會跟上。不要按 Reload mesh／Load new mesh。 |
| **材質接口** | Rhino 裡的**材質名稱**。不同圖層只要同名就是同一個接口。USD 裡寫成 `material_` 加上這個名稱。圖層沒指定材質時，接口是整條圖層路徑。材質名與節點名只留英文、數字與底線，其餘字元改成 `_`；洗成同名才加 `_2`。改成這個名稱的第一次重匯，要在 Octane 重接一次。 |
| **Scatter** | 點位套用後出現在 `R2O_Point` node graph 內；前綴 `R2O_Point_`。每次套用（含重新匯入）依名稱由左到右排列。自動接到 `R2O_Point_Geometry`。場景接這個圖表的幾何輸出。燈與家具 Proxy 仍接在各 Scatter 的輸入。 |
| **Health** | 設定根路徑，以及 Camera／Point／Models／Objects 上次成功寫出的時間。 |

## 失敗時會停在哪

- 未存檔：發布停止，並用英文說明。
- 匯出取消、失敗或中斷：仍在原來的工作檔；上次成功的輸出不會被半套檔蓋掉。
- 相機：套用唯一 Render Target 接上的相機。在節點裡或拉出來都可以。寫不進去會彈窗，不改其他節點。

系統不會自己往下一通道繼續跑。

## 想知道怎麼按

這一頁只講邏輯。指令列名稱、工具列左／右鍵、Octane 腳本與圖層怎麼擺，見 [指令逐項說明](./COMMANDS_zh-TW.md)。
