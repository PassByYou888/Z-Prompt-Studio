# Capture UI screenshots (client area of a single window via built-in CaptureClientToPng).
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File scripts\capture_shots.ps1
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$Exe = Join-Path $Root 'build\bin\laz\ZPromptStudio.exe'
$Data = Join-Path $Root 'build\demo_data'
$Img = Join-Path $Root 'docs\images'
New-Item -ItemType Directory -Force -Path $Img | Out-Null

function Invoke-Shot {
    param([string[]]$AppArgs, [string]$OutPng)
    if (Test-Path $OutPng) { Remove-Item $OutPng -Force }
    if (Test-Path ($OutPng + '.status.txt')) { Remove-Item ($OutPng + '.status.txt') -Force }
    & $Exe @AppArgs
    $t0 = Get-Date
    while (-not (Test-Path ($OutPng + '.status.txt')) -and ((Get-Date) - $t0).TotalSeconds -lt 25) {
        Start-Sleep -Milliseconds 300
    }
    Start-Sleep -Milliseconds 600
    Get-Process ZPromptStudio -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    if (Test-Path $OutPng) {
        Write-Host ("OK   " + (Split-Path -Leaf $OutPng))
    } else {
        Write-Host ("FAIL " + (Split-Path -Leaf $OutPng))
    }
}

# 01 main window, light theme, demo data
Invoke-Shot @("--data=$Data", "--shot=$Img\01_main_light.png") "$Img\01_main_light.png"
# 02 polish compare (structured template, rule engine, no LLM needed)
Invoke-Shot @("--data=$Data", "--demo=polish", "--shot=$Img\02_polish.png") "$Img\02_polish.png"
# 03 apply polished result back to body
Invoke-Shot @("--data=$Data", "--demo=polished-applied", "--shot=$Img\03_polished_applied.png") "$Img\03_polished_applied.png"
# 04 dark theme main window
Invoke-Shot @("--data=$Data", "--theme=dark", "--shot=$Img\04_main_dark.png") "$Img\04_main_dark.png"
# 05 settings dialog
Invoke-Shot @("--data=$Data", "--demo=settings", "--shot-dialog=settings", "--shot=$Img\05_settings.png") "$Img\05_settings.png"
# 06 variables dialog
Invoke-Shot @("--data=$Data", "--demo=vars", "--shot-dialog=vars", "--shot=$Img\06_vars.png") "$Img\06_vars.png"
# 07 first launch with empty data dir
$EmptyData = Join-Path $Root 'build\empty_data'
if (Test-Path $EmptyData) { Remove-Item $EmptyData -Recurse -Force }
Invoke-Shot @("--data=$EmptyData", "--shot=$Img\07_empty.png") "$Img\07_empty.png"
Write-Host 'DONE'
