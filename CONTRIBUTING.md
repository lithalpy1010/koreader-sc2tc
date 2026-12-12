# 貢獻指南（Contributing）

歡迎任何形式的問題回報、詞彙討論與程式碼貢獻！

## 回報問題或提出建議

- 若遇到轉換失敗、異常或文字遺漏，請使用 GitHub **Issues** 的「問題回報」範本，並盡量附上裝置型號、KOReader 版本與 `crash.log` 相關訊息。
- 若為純粹的繁簡詞彙轉換建議（例如特定詞條應如何轉換），也歡迎同步回報給上游 [BYVoid/OpenCC](https://github.com/BYVoid/OpenCC)。

## 提交 Pull Request

1. Fork 本專案並從 `main` 建立新的功能分支（例如 `git checkout -b fix/your-fix`）。
2. 請確保變更符合 KOReader 的 Lua 5.1 / LuaJIT 語法規範。
3. 請勿將個人的 `sc2tc.koplugin/sc2tc_userfix.txt` 或測試用電子書檔案提交進倉庫。
4. 在實際裝置或 KOReader 模擬器測試確認無誤後，提交 Pull Request 並簡述修改動機與測試情境。
