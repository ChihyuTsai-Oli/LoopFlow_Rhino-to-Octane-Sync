[English Version](./README.md)

An open-source workflow automation tool developed by [**蔡智聿 (Chihyu Tsai)**](https://intro.chihyu-tsai.com).

---

# LoopFlow｜Rhino to Octane Sync

> 把 Rhino 的模型、相機與點位，單向同步到 OctaneRender。

Rhino 端裝一份 `.yak`（內含 Octane Lua）。跑正式指令後，lua 會拷到「文件\LoopFlow\Rhino to OctaneRender Sync\lua」。

[在 ATLAS 參閱設計理念與應用情境](https://chihyu-tsai.com/loopflow/r2o/)

## 主要功能

- **模型同步** — 從作業中的 Rhino 檔匯出乾淨 USDZ；Octane 載入 USDZ 後接材質。之後改了模型，Rhino 再匯出一次，在 Octane 執行 `R2O_Update_Model.lua` 就會換成新模型，已接好的材質保留，不必關閉 Octane。
- **材質命名** — `ROReMaterials` 依 Rhino 圖層名稱一次建立並命名材質，外觀不變；Octane 的材質接口會用相同名稱
- **選取物件** — 把目前選取匯成另一份時戳 USDZ，自行載入當組件
- **相機同步** — 將 Rhino 作用視角寫出。Octane 套用一次到 Render Target 接上的相機；Thin Lens 在外面或包在裡面都可以
- **點位對齊** — 將 Rhino 的燈具與家具點位帶到 Octane，方便對齊場景；`R2O_Connect.lua` 會依名稱自動接上 USD。也可套用先前發布的點位。

各通道彼此獨立，不必照固定順序一次做完。Octane 裡另有 Authoring 輔助腳本，例如把一個方案的材質一次套到其他方案，不參與同步。

完整步驟與按鈕說明見 [LoopFlow R2O 導覽](./docs/README.md)。

## 快速開始

在 Rhino 9 的 `PackageManager` 安裝 **loopflow Rhino to OctaneRender Sync**，重新開啟 Rhino。執行一次 `ROOpen` 後，把 Octane 的 **Script directory** 指到「文件\LoopFlow\Rhino to OctaneRender Sync\lua」，重開 Octane，執行 `__Setup_Shortcuts.lua`。

也可從 [Releases](https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-Octane-Sync/releases/latest) 下載最新的 `.yak`，在 Package Manager 選擇從檔案安裝。

[使用說明總覽](./docs/USER_GUIDE_zh-TW.md) · [指令說明](./docs/COMMANDS_zh-TW.md) · [教學影片](https://www.youtube.com/playlist?list=PLiJmu8T_uzJKBQ9LUzSmd7_OHV5fYjzII)

## 可與 AI 協作

從 2.2.0 起，AI 可以透過 MCP 在 Rhino 9 執行 R2O 的功能，也能回答問題。連上 Octane 後，AI 還能替你把模型、點位與相機更新到 Octane。

- **操作**：缺少資料時 AI 會先問你，不會跳出視窗，也不會自行決定
- **問答與教學**：直接問功能怎麼用、要注意什麼，或請 AI 用你的檔案一步一步教

開始使用：

1. 在 Rhino 9 的 `PackageManager` 安裝 McNeel 的 `Rhino-MCP-Platform`，依 [官方說明](https://mcneel.github.io/RhinoAI/) 連上你使用的 AI。要讓 AI 操作 Octane，也把 Octane 的 MCP 連上同一個 AI
2. 第一次請開啟專案副本，在 Rhino 執行 `MCPStart`
3. 對 AI 說下面這句

**每次開新的 AI 對話，都要先請 AI 執行任何一個 R2O 指令，或任一支 Octane 腳本。** AI 連上 MCP 時不會自動讀到說明，執行後才會拿到。這時不會真的執行功能，也不會動到檔案。拿到說明後，就可以直接問問題，或請 AI 操作。你自己操作時不受影響。

> 請用 MCP 在我開著的 Rhino 執行 `ROOpen`，取得 LoopFlow R2O 的 AI 操作說明並照著做。先告訴我目前的專案狀態，不要修改任何東西。

只連上 Octane 時，把這句的「Rhino 執行 `ROOpen`」改成「Octane 執行 `R2O_Open.lua`」（在「文件\LoopFlow\Rhino to OctaneRender Sync\lua」）。

AI 不能連線時，把「文件\LoopFlow\Rhino to OctaneRender Sync\AI_GUIDE_TW.md」交給它，也能問功能。檔案不在時，按一次工具列的任一按鈕就會出現。

接著可以說：

- 「把 `Model` 圖層更新到 Octane，先告訴我會改到什麼」
- 「我在 Rhino 改了模型，為什麼 Octane 沒有變？」
- 「`ROModels` 和 `ROObjects` 差在哪裡？」
- 「我第一次用 R2O，請從送出第一個模型開始教我」

## 系統需求

- **Rhino 9**（Windows）。Rhino 8 可以安裝同一份套件，但不再測試；遇到問題請到 Issues 回報。檔名裡的 `rh8_0` 是套件標記，Rhino 9 也裝這個檔。
- **OctaneRender 2027.1**（目前驗收）

Rhino 對話框為英文；本說明為正體中文。

## 與舊版的差異

同一專案不要混用舊版的工具列、套件或 Octane Lua。

## 支援與回報

- [Discussions](https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-Octane-Sync/discussions)：提問與分享使用經驗
- [Issues](https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-Octane-Sync/issues)：回報錯誤或提出建議
- [Changelog](./CHANGELOG.md)：查看已發布版本內容

LoopFlow 是由建築及室內設計師從實際工作中發展的單人專案。程式開發與文件整理使用 AI 協助；工作流程需求、設計決策與實務驗證仍以作者本人的專業經驗為基礎。

維護與回覆速度會依工作狀況調整。

## 相關專案

- [LoopFlow｜Semi-automated Design](https://github.com/ChihyuTsai-Oli/LoopFlow/blob/main/README_zh-TW.md)
- [LoopFlow｜Rhino to Blender Sync](https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-Blender-Sync/blob/main/README_zh-TW.md)
- [LoopFlow｜Rhino to MEP Sync](https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-MEP-Sync/blob/main/README_zh-TW.md)
- [LoopFlow｜R2X Toolbar](https://github.com/ChihyuTsai-Oli/LoopFlow_R2X/blob/main/README_zh-TW.md)
- [Path Alias](https://github.com/ChihyuTsai-Oli/PathAlias/blob/main/README_zh-TW.md)（選配；路徑不是純英文時，改走一條純英文路徑。說明與下載在該頁）

## 授權與致謝

本專案採用 [MIT License](./LICENSE) 發布。開發背景與致謝請參考 [CREDITS](./CREDITS.md)。
