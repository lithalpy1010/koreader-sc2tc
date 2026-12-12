# KOReader 簡轉繁 EPUB 外掛（`sc2tc.koplugin`）

在電子書閱讀器（如 Kindle、Kobo、Android 等）的 **KOReader** 中，直接將目前開啟的**簡體中文 EPUB** 轉換為**繁體中文（台灣慣用詞與異體字）**，並內建**閱讀時即時／批次修正誤轉字詞**功能。

不需要透過手機或電腦轉檔再傳回閱讀器，整個下載、轉繁、修字流程都能在裝置上獨立完成。

---

## 功能特色

- **開箱即用**：已內建 [OpenCC](https://github.com/BYVoid/OpenCC) 簡轉繁與台灣慣用詞／異體字詞庫，解壓放進 `koreader/plugins/` 重啟即可使用。
- **四階段精準轉換**：依序套用「簡→繁詞組與單字」→「台灣慣用詞」→「台灣異體字」→「使用者自訂修正詞庫」，並自動將 EPUB 內的語言標記由 `zh-CN`／`zh-SG`／`zh-Hans` 更新為 `zh-TW`／`zh-Hant`。
- **針對電子書閱讀器最佳化的轉換效能**：
  - **前兩字索引過濾**：詞組比對改以「前兩個字」建立索引，大多數位置直接略過，避免舊式逐字組字串查詢的效能瓶頸。
  - **C 層級單字替換**：單字轉換直接交由 Lua 內建 C 實作的 `string.gsub` 批次處理。
  - **略過純 ASCII 文字節點**：不含中文／非 ASCII 字元的標籤文字直接跳過。
  - **媒體檔不重複壓縮**：寫回 EPUB 時，JPG、PNG、GIF、WebP、MP3、MP4、WOFF/WOFF2 等已壓縮媒體檔改採 `store` 直接存入，不再重複 deflate，大幅縮短含圖大書的寫入時間且檔案大小幾乎不變。
- **彈性存檔與版面設定沿用**：
  - **刪除並取代**：直接覆蓋原檔（檔名不變），保留原本的閱讀進度、排版設定、書籤與劃線標註。
  - **保留簡體版**：另存為 `原檔名.tc.epub`，書名自動加上「`（繁）`」，並複製字型、字級、頁邊距、行距、字距、樣式微調等版面設定。
- **閱讀中即時／延後修正繁體字**：看書時發現轉錯的詞（例如「諺雲」→「諺云」、「頭發」→「頭髮」），長按選字即可修正整本書，並自動記入個人修正詞庫，往後轉換新書也會自動套用。

---

## 安裝方式

### 方法一：從 Releases 下載（推薦）

1. 前往本專案的 **Releases** 頁面，下載最新版本的 `sc2tc.koplugin-vX.Y.Z.zip`。
2. 解壓縮後，將整個 `sc2tc.koplugin` 資料夾複製到裝置的 `koreader/plugins/` 目錄下。
3. 重新啟動 KOReader，即可在「工具 → 更多工具」中看到 **簡轉繁 (EPUB)**。

### 方法二：從原始碼安裝

1. 下載本倉庫（點選右上角 **Code → Download ZIP** 或使用 `git clone`）。
2. 將專案內的 `sc2tc.koplugin` 資料夾整個複製到裝置的 `koreader/plugins/` 目錄下。
3. 重新啟動 KOReader。

> **目錄確認**：安裝完成後，裝置內的路徑結構應如下所示：
> ```text
> koreader/
> └── plugins/
>     └── sc2tc.koplugin/
>         ├── _meta.lua
>         ├── main.lua
>         └── dict/
>             ├── LICENSE-OpenCC
>             ├── README.txt
>             ├── STCharacters.txt
>             ├── STPhrases.txt
>             ├── TWPhrases.txt
>             └── TWVariants.txt
> ```

---

## 使用方式

### 一、簡體中文 EPUB 轉繁體

1. 在 KOReader 中開啟一本簡體中文 EPUB。
2. 點擊上方工具列（扳手與螺絲起子圖示）→ **更多工具（More tools）** → 點選 **簡轉繁 (EPUB)** → **轉換本書（簡→繁）**。

   <img src="docs/images/Fig1.jpg" alt="在工具選單中找到簡轉繁 (EPUB)" width="360" />

3. 等待轉換完成（大書可能需要幾十秒），畫面會跳出視窗詢問是否刪除原來的簡體版：
   - **刪除並取代**：關閉目前的書，用繁體版覆寫原檔（檔名不變）並自動重開。原有的閱讀進度、設定、書籤與標註都會完整保留；原簡體檔無法復原。若覆寫失敗，會保留原檔並提示。
   - **保留簡體版**：另存為 `原檔名.tc.epub`，書名（`dc:title`）自動加上「`（繁）`」，並複製目前這本書的版面設定（字型、字級、頁邊距、行距、字距、字體粗細、樣式微調等；閱讀進度不複製，從頭開始），完成後詢問是否立即開啟。

---

### 二、閱讀時修正轉錯的繁體字

簡轉繁偶爾仍會出現語境誤轉（例如古文「諺云」被轉成「諺雲」），可以直接在閱讀時修正：

1. **長按並拖曳選取轉錯的詞（至少 2 個字）**：
   - 長按第一個字約 1 秒直到文字被標示。
   - 手指不要放開，直接滑動到最後一個字的結尾再放開。
   - 在彈出的選單中點選 **修正繁體字**。

   <img src="docs/images/Fig2.jpg" alt="選取誤轉文字後點選修正繁體字" width="480" />

2. **輸入正確寫法並選擇套用時機**：
   - 在彈出的輸入框中直接把錯的字改對（例如將「諺雲」改為「諺云」），程式會自動擷取最小變動片段。
   - 選擇 **現在套用** 或 **稍後套用**：
     - **現在套用**：立即將整本書中所有相同寫法一次改掉、寫回 EPUB 並自動重開回到原本位置（大書重寫可能需要幾十秒）。
     - **稍後套用**：先記下來並繼續閱讀，之後可一次批次套用，只需重開一次書。

   <img src="docs/images/Fig3.jpg" alt="修正繁體字輸入對話框" width="380" />

3. **批次套用待修正項目**：
   - 累積多筆「稍後套用」後，打開上方工具選單 → **更多工具** → **簡轉繁 (EPUB)** → 點選 **套用待修正項目 (N)** 即可一次寫回整本書，完成後會顯示共修正幾處。

   <img src="docs/images/Fig4.jpg" alt="從選單套用待修正項目" width="460" />

4. **個人修正詞庫（`sc2tc_userfix.txt`）**：
   - 外掛安裝時**原本不會包含此檔案**；當你第一次使用「修正繁體字」功能時，程式會自動在 `koreader/plugins/sc2tc.koplugin/` 資料夾內建立 `sc2tc_userfix.txt`（格式為 `錯誤詞<Tab>正確詞`）。
   - 之後每次修正都會立刻附加寫入該檔，往後轉換新書時會在最後一輪自動套用。
   - 若想移除某筆修正，直接以純文字編輯器開啟 `sc2tc_userfix.txt` 刪除該行即可。
   - **提醒**：由於 `sc2tc_userfix.txt` 位於外掛資料夾內，更新或重新安裝外掛前，建議先備份此檔案。

   <img src="docs/images/Fig5.jpg" alt="外掛資料夾中的 sc2tc_userfix.txt" width="320" />

---

## 注意事項與限制

- 僅支援 **EPUB** 格式（轉換範圍包含 `.xhtml`、`.html`、`.htm`、`.ncx`、`.opf`）。
- 「修正繁體字」要求**至少選取 2 個字**（連同前後文一起修改），單字修正容易誤傷整本書，會被程式拒絕。
- 若某個詞在書中其他地方原本是正確的，請選取更長的前後文再修正，避免過度替換。
- 修正文字不可包含空白、換行或 `<`、`>`、`&` 符號。
- 若選取的文字剛好跨越 HTML 排版標籤（例如前半為一般字體、後半為粗體），可能會找不到匹配文字，請縮小或調整選取範圍。

---

## 更新 OpenCC 字典檔（選用）

本外掛已內建最新 OpenCC 字典檔。若日後希望手動更新至 OpenCC 上游最新詞庫，可在電腦上執行內附腳本：

- **macOS / Linux**：
  ```bash
  bash scripts/update_dicts.sh
  ```
- **Windows（PowerShell）**：
  ```powershell
  powershell -ExecutionPolicy Bypass -File scripts\update_dicts.ps1
  ```

腳本會從 [BYVoid/OpenCC](https://github.com/BYVoid/OpenCC/tree/master/data/dictionary) 下載以下四個字典檔至 `sc2tc.koplugin/dict/`：

| 字典檔案 | 用途 | 必要程度 |
| --- | --- | --- |
| `STCharacters.txt` | 簡體轉繁體單字 | 必要 |
| `STPhrases.txt` | 簡體轉繁體詞組 | 強烈建議 |
| `TWPhrases.txt` | 台灣慣用詞彙（亦相容舊版 `TWPhrasesIT/Name/Other.txt`） | 選用 |
| `TWVariants.txt` | 台灣標準異體字 | 選用 |

---

## 專案結構

```text
.
├── .github/
│   ├── ISSUE_TEMPLATE/         # 問題回報與功能建議範本
│   └── workflows/release.yml   # 推送 v* 標籤時自動打包 Release ZIP
├── docs/images/                # README 實機操作截圖
├── sc2tc.koplugin/             # KOReader 外掛本體（複製此資料夾即可安裝）
│   ├── _meta.lua
│   ├── main.lua
│   └── dict/                   # 內建 OpenCC 簡轉繁字典與 Apache-2.0 授權
├── scripts/                    # OpenCC 字典更新腳本（macOS/Linux/Windows）
├── CHANGELOG.md                # 版本更新紀錄
├── CONTRIBUTING.md             # 貢獻指南
├── LICENSE                     # MIT License
├── README.md                   # 專案說明文件
└── THIRD_PARTY_LICENSES.md     # 第三方開源詞庫授權聲明
```

---

## 致謝與授權

- 本外掛程式碼採用 [MIT License](LICENSE) 授權。
- 內建之簡轉繁詞庫檔案來自 [OpenCC（Open Chinese Convert）](https://github.com/BYVoid/OpenCC)，依 **Apache License 2.0** 授權使用，詳見 [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md) 與 [`sc2tc.koplugin/dict/LICENSE-OpenCC`](sc2tc.koplugin/dict/LICENSE-OpenCC)。
- 感謝 [KOReader](https://github.com/koreader/koreader) 開發團隊提供強大且開放的電子書閱讀器平台。
