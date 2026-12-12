本資料夾已內建 OpenCC 簡轉繁字典檔，開箱即用：

- STCharacters.txt（必要：簡體轉繁體單字）
- STPhrases.txt（詞組：例如「头发」→「頭髮」）
- TWPhrases.txt（台灣慣用詞彙：例如「软件」→「軟體」）
- TWVariants.txt（台灣標準異體字）
- LICENSE-OpenCC（OpenCC Apache-2.0 授權條款）

如需更新至 OpenCC 最新字典版本，可執行專案根目錄的：
- macOS / Linux：bash scripts/update_dicts.sh
- Windows PowerShell：powershell -ExecutionPolicy Bypass -File scripts\update_dicts.ps1

字典來源：https://github.com/BYVoid/OpenCC/tree/master/data/dictionary
OpenCC 字典檔案採用 Apache License 2.0 授權，詳見同目錄下的 LICENSE-OpenCC。
