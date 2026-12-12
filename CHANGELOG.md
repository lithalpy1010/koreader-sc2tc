# 更新紀錄（Changelog）

本專案版本號遵循 [語意化版本（Semantic Versioning）](https://semver.org/lang/zh-TW/)。

## [1.0.0] - 2026-12-12

### 新增功能
- 支援在 KOReader 內直接將目前開啟的簡體中文 EPUB 轉換為繁體中文（含台灣慣用詞與台灣異體字）。
- 內建 OpenCC 四份核心字典檔（`STCharacters.txt`、`STPhrases.txt`、`TWPhrases.txt`、`TWVariants.txt`），開箱即用。
- 轉換完成後支援「刪除並取代」（保留原閱讀進度、書籤與設定）或「保留簡體版」（另存為 `*.tc.epub`、書名加註「（繁）」並複製版面設定）。
- 閱讀器選字選單新增「修正繁體字」功能，支援「現在套用」與「稍後套用（批次套用待修正項目）」。
- 自動記錄使用者修正詞條至 `sc2tc_userfix.txt`，往後轉換新書自動套用。

### 效能最佳化
- 實作「詞組前兩字索引」過濾與 Lua C 層 `string.gsub` 單字批次替換，並跳過純 ASCII 文字節點。
- 寫入 EPUB 時，圖片、影音、字型等已壓縮媒體檔改採 `store` 直接封裝，大幅加快大書寫出速度。
