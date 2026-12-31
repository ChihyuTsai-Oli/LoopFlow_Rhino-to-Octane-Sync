# R2B、R2O 的 AI 協作：設計紀錄

R2B 3.2.0（含 ToolBox 1.3.0）、R2O 2.2.0 的 AI 協作為什麼這樣做。兩個產品共用這一份，放在 R2O。

功能與介面以各 repo 的 `資料契約.md`、`工作流程.md` 與 `ai/AI_GUIDE_TW.md` 為準，逐次驗證在各自的 `重構進度.md`。

## 目標

AI 可以透過 R2B、R2O 串起 Rhino、Blender、Octane。

- 只裝程式、沒有 repo 的使用者也能用。
- 可以請 AI 操作，也可以問功能怎麼用、請 AI 說明觀念。
- 不用 AI 的人，工具列、指令和視窗都照舊。

產品只負責「串接」：換檔、依名稱接 USD、認對專案、指定算圖設定。個別專案的生成器、構件目錄與共用材質不放進來。

| 流程 | 順序 |
|---|---|
| 改一個高模 | Blender 修改 → ToolBox 匯出 → Octane 換上新檔 |
| 新增一種構件 | Rhino 建低模 → R2B 送出 → Blender 更新參照、建高模 → ToolBox 匯出 → R2O 送點位 → Octane 套用並自動接 USD |

## 做法與理由

比照 LoopFlow 2.6.0：`ai.run`、`ai.status`、`ai.commands`、`ai.guide`，加上中英文說明檔。

| 考慮過的做法 | 採用 | 理由 |
|---|---|---|
| 每個指令新增免視窗版（例如 `-RBModels`） | `ai.run` | 一個入口，缺答案時回傳問題與選項，不寫入 |
| 每次執行都寫結果檔 | Rhino 直接回傳 | 不多留檔案 |
| 固定的程式入口路徑 | 說明裡附連線程式，自己找目前版本 | 升級後路徑會變 |
| 環境檢查另存檔 | 併入 `ai.status` | 只讀，隨時可查 |

和 LoopFlow 不同的地方：

- AI 可能只連到 Blender 或 Octane，所以說明要能單獨看懂，三個軟體都會在 AI 直接執行功能時先給說明。
- R2B 與 R2O 的內部模組同名，每次呼叫前要換回自己的模組。
- ToolBox 與 R2B 共用一份說明，不論執行哪一個都拿得到。
- Rhino 8 與 9 共用「文件\LoopFlow」，任一邊是舊版，就可能把說明換回舊版。

## 決定（2026-12-31）

| 項目 | 決定 |
|---|---|
| ToolBox | 隨 R2B 安裝，另附一份供手動安裝 |
| 電腦有多個 Blender | 不自動寫進 Blender。在要用的那一個（5.2.1 以上）安裝，每個版本各一次 |
| 驗收範圍 | 只驗收 Rhino 9 |
| 沒有材質的圖層 | 整層一個接口，以圖層路徑命名 |
| Block 的材質接口 | 依零件自己的圖層分開。零件設成 By Parent 時看 Block 所在圖層 |
| Octane 腳本找專案的順序 | 先用 `.ocs` 旁邊的專案，沒有才用最近從 Rhino 送出的 |
| 自動接 USD 的資料夾 | 先找 `.ocs` 旁的 `USD` 與場景既有 USD 的資料夾，找不到才問 |
| 某種構件數量變 0 | 刪除 Scatter，加回來後用 `R2O_Connect.lua` 接回 |
| 改材質名稱後的 Octane 接線 | 不自動接回，見 `ReMaterials_規格.md` |
| R2M | 不做 AI 功能 |

## 實測結果

使用 Rhino 9、Blender 5.2.1、OctaneRender 2027.1。

| 測試 | 結果 |
|---|---|
| 新增構件、改高模兩個流程 | 走通，外接材質保留 |
| 沒看過程式的 AI，只靠安裝後的說明檔操作 | 五項工作完成，觀念問題答對 |
| Octane 開著模型時換檔，連續三次 | 都成功，不用關場景 |
| 換到一半新檔被別的程式占用 | 舊檔還原，解除後再執行就成功 |
| 1300 個物件、300 萬面、341 MB | R2O 匯出 33 秒、Octane 換檔 16 秒、Blender 更新約 100 秒 |

## 已知限制

- Octane 2027.1 的腳本無法從含中文的路徑載入 USDZ。腳本會先停下並說明原因。
- 材質從模型消失後又回來，接口會變回內嵌材質，要重接。原本的外部材質節點還在場景裡。
- Octane 的畫面範圍比 Rhino 視窗窄，屬既有契約。
- Blender 更新大型模型很慢，是否改善未決定。
- 還沒在另一台只裝程式的電腦測過。

## 測試檔

放在 Dropbox 測檔根的 `ai_test`（`<LOOPFLOW_R2O_WORKFILES_ROOT>\ai_test`），不進 Git。使用者同意 AI 可以編輯與存檔。Octane 要從英文路徑開啟。

| 檔案 | 用途 |
|---|---|
| `ai_use.3dm`、`ai_use.blend`、`ai_use.ocs` | 三個軟體串接的主要測試檔 |
| `test_flow.ocs`、`USD`、`flow_result.png` | 兩個流程走完的場景與算圖 |
| `block_materials`、`layer_materials` | Block 與圖層材質接口 |
| `rematerials` | `ROReMaterials` 的測試模型、清單、log 與 Octane 換檔結果 |
| `rename` | 動工前的改名試作 |
