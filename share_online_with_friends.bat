@echo off
chcp 65001 >nul
title Reactor Architect - 免註冊公開試玩網址分享器
echo ====================================================================
echo   Reactor Architect 核反應器架構師 — 免註冊公開試玩網址分享器
echo ====================================================================
echo.

if not exist "%~dp0builds\web\index.html" (
    echo [錯誤] 找不到 builds\web\index.html 網頁版檔案！
    pause
    exit /b 1
)

if not exist "%LOCALAPPDATA%\Programs\cloudflared\cloudflared.exe" (
    echo [提示] 正在下載 Cloudflare 官方通道工具 cloudflared...
    powershell -NoProfile -Command "New-Item -ItemType Directory -Force -Path \"$env:LOCALAPPDATA\Programs\cloudflared\" | Out-Null; Invoke-WebRequest -Uri 'https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-windows-amd64.exe' -OutFile \"$env:LOCALAPPDATA\Programs\cloudflared\cloudflared.exe\" -UseBasicParsing"
)

echo [1/2] 正在啟動 Gzip 高速壓縮遊戲網頁伺服器 (http://127.0.0.1:8088)...
start "ReactorArchitect-LocalWebServer" /MIN cmd /c "node ""%~dp0web\serve_web.mjs"""
timeout /t 2 /nobreak >nul

echo.
echo [2/2] 正在向 Cloudflare 申請免費公開 HTTPS 試玩網址...
echo --------------------------------------------------------------------
echo   請稍候 3~5 秒，將下方方框中出現的：
echo     https://xxxx-xxxx-xxxx-xxxx.trycloudflare.com
echo   整串網址複製起來貼到 LINE / Discord 給朋友，點開即可直接遊玩！
echo   （遊玩期間請保持此黑色視窗開啟；關閉視窗即停止公開連線）
echo --------------------------------------------------------------------
echo.

"%LOCALAPPDATA%\Programs\cloudflared\cloudflared.exe" tunnel --url http://127.0.0.1:8088 --no-autoupdate

echo.
echo 通道已結束。若需重新產生網址，請再次雙擊此檔案。
pause
