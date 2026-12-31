[English Version](./README.md)

An open-source workflow automation tool developed by [**蔡智聿 (Chihyu Tsai)**](https://intro.chihyu-tsai.com).

---

# LoopFlow｜Rhino to Octane Sync

> 把 Rhino 的模型、相機與點位，單向同步到 OctaneRender。

Rhino 端裝一份 `.yak`（內含 Octane Lua）。跑正式指令後，lua 會拷到「文件\LoopFlow\Rhino to OctaneRender Sync\lua」。

[在 ATLAS 參閱設計理念與應用情境](https://chihyu-tsai.com/loopflow/r2o/)

## 主要功能

- **模型同步** — 從作業中的 Rhino 檔匯出乾淨 USDZ；Octane 載入 USDZ 後接材質。之後改了模型，Rhino 再匯出一次，在 Octane 執行 `R2O_Update_Model.lua` 就會換成新模型，已接好的材質保留，不必關閉 Octane。
- **選取物件** — 把目前選取匯成另一份時戳 USDZ，自行載入當組件
- **相機同步** — 將 Rhino 作用視角寫出。Octane 套用一次到 Render Target 接上的相機；Thin Lens 在外面或包在裡面都可以
- **點位對齊** — 將 Rhino 的燈具與家具點位帶到 Octane，方便對齊場景；也可套用先前發布的點位。

各通道彼此獨立，不必照固定順序一次做完。Octane 裡另有 Authoring 輔助腳本，例如把一個方案的材質一次套到其他方案，不參與同步。

完整步驟與按鈕說明見 [LoopFlow R2O 導覽](./docs/README.md)。

## 快速開始

在 Rhino 9 的 `PackageManager` 安裝 **loopflow Rhino to OctaneRender Sync**，重新開啟 Rhino。執行一次 `ROOpen` 後，把 Octane 的 **Script directory** 指到「文件\LoopFlow\Rhino to OctaneRender Sync\lua」，重開 Octane，執行 `__Setup_Shortcuts.lua`。

也可從 [Releases](https://github.com/ChihyuTsai-Oli/LoopFlow_Rhino-to-Octane-Sync/releases/latest) 下載最新的 `.yak`，在 Package Manager 選擇從檔案安裝。

[使用說明總覽](./docs/USER_GUIDE_zh-TW.md) · [指令說明](./docs/COMMANDS_zh-TW.md) · [教學影片](https://www.youtube.com/playlist?list=PLiJmu8T_uzJKBQ9LUzSmd7_OHV5fYjzII)

## 透過 AI 使用

把「文件\LoopFlow\Rhino to OctaneRender Sync\AI_GUIDE_TW.md」交給你的 AI，就能詢問功能與觀念。AI 若能透過 MCP 連到 Rhino 與 Octane，也可以直接替你送出並更新模型、點位與相機。缺少資料時，AI 會先問你，不會自行決定。第一次請用專案副本。

安裝後先按一次工具列的任一按鈕，說明檔就會出現。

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
