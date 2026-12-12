#Requires -Version 5.1
<#
.SYNOPSIS
    從 OpenCC 官方 GitHub 倉庫更新 sc2tc.koplugin 內建的簡轉繁字典檔。
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts\update_dicts.ps1
#>

param(
    [string]$OpenCCRef = "master"
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot  = Split-Path -Parent $ScriptDir
$DictDir   = Join-Path $RepoRoot "sc2tc.koplugin\dict"
$BaseUrl   = "https://raw.githubusercontent.com/BYVoid/OpenCC/$OpenCCRef"

$Files = @(
    "STCharacters.txt",
    "STPhrases.txt",
    "TWPhrases.txt",
    "TWVariants.txt"
)

if (-not (Test-Path $DictDir)) {
    New-Item -ItemType Directory -Path $DictDir -Force | Out-Null
}

Write-Host "開始更新 OpenCC 字典檔（分支/標籤：$OpenCCRef）..." -ForegroundColor Cyan

foreach ($File in $Files) {
    $Url = "$BaseUrl/data/dictionary/$File"
    $Dst = Join-Path $DictDir $File
    Write-Host "  下載 $File ..."
    Invoke-WebRequest -Uri $Url -OutFile $Dst -UseBasicParsing
}

Write-Host "  更新 OpenCC 授權檔 (LICENSE-OpenCC) ..."
Invoke-WebRequest -Uri "$BaseUrl/LICENSE" -OutFile (Join-Path $DictDir "LICENSE-OpenCC") -UseBasicParsing

Write-Host ""
Write-Host "更新完成！字典檔已更新至：$DictDir" -ForegroundColor Green
