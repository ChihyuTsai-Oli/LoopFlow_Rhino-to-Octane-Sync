# 產品工具列與 Package Manager 圖示

把 `ExportRuiFile` 匯出的 `.rui` 與清單圖示 `icon.png` 放在這裡，建置時由 `wip/packaging/g02-spike/build.ps1` 複製進 yak。

正式工具列分頁是 **LoopFlow R2O**。五顆鈕（左鍵＋右鍵）：R2O Open／R2O ReMaterials／R2O Models＋R2O Objects／R2O Camera＋R2O Camera Push／R2O Point。Authoring 不進這份 Rhino 工具列。

命名規則：Button Editor 的 Name、Menu、Tooltip 三格相同，用產品代號加上指令名稱拆開的英文，例如 `ROCameraPush` 是 **R2O Camera Push**。

RUI 需要一個 `tool_bar_group`。分頁與工具列清單顯示 **LoopFlow R2O**。不要寫入 `SelectedToolbarSet`。不要改 GUID。Package Manager 圖示檔名 `icon.png`。

按鈕圖示只存在 `.rui` 裡，不另存 SVG。要換圖示時，先備齊五顆按鈕的淺色與深色 SVG，再執行 `inject_theme_svgs.py`。
