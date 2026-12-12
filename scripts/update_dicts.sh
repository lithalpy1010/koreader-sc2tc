#!/usr/bin/env bash
set -euo pipefail

# 從 OpenCC 官方 GitHub 倉庫更新本插件內建的簡轉繁字典檔
# 用法：bash scripts/update_dicts.sh
# 可選環境變數：OPENCC_REF（預設 master，也可指定特定 tag，例如 ver.1.1.9）

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
DICT_DIR="${REPO_ROOT}/sc2tc.koplugin/dict"
OPENCC_REF="${OPENCC_REF:-master}"
BASE_URL="https://raw.githubusercontent.com/BYVoid/OpenCC/${OPENCC_REF}"

FILES=(
    "STCharacters.txt"
    "STPhrases.txt"
    "TWPhrases.txt"
    "TWVariants.txt"
)

mkdir -p "${DICT_DIR}"

download() {
    local url="$1"
    local dst="$2"
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL --retry 3 --retry-delay 2 -o "${dst}" "${url}"
    elif command -v wget >/dev/null 2>&1; then
        wget -q -O "${dst}" "${url}"
    else
        echo "錯誤：找不到 curl 或 wget，請先安裝其中之一，或改從瀏覽器手動下載字典檔。" >&2
        exit 1
    fi
}

echo "開始更新 OpenCC 字典檔（分支/標籤：${OPENCC_REF}）..."
for file in "${FILES[@]}"; do
    echo "  下載 ${file} ..."
    download "${BASE_URL}/data/dictionary/${file}" "${DICT_DIR}/${file}"
done

echo "  更新 OpenCC 授權檔 (LICENSE-OpenCC) ..."
download "${BASE_URL}/LICENSE" "${DICT_DIR}/LICENSE-OpenCC"

echo ""
echo "更新完成！字典檔已更新至：${DICT_DIR}"
