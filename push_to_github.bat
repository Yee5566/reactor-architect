@echo off
chcp 65001 >nul
title Reactor Architect - 上傳至 GitHub (Yee5566/reactor-architect)
echo ====================================================================
echo   Reactor Architect — 一鍵推送至 GitHub (Yee5566/reactor-architect)
echo ====================================================================
echo.
echo [前情確認] 請先確認您已在瀏覽器開啟 https://github.com/new
echo            建立名為 reactor-architect 的「空白 Public」倉庫！
echo.
echo 準備執行 git push -u origin main...
echo （若為第一次推送，Windows 會彈出瀏覽器請您登入 GitHub 帳號 Yee5566 授權）
echo.
cd /d "%~dp0"
git remote get-url origin >nul 2>&1
if errorlevel 1 (
    git remote add origin https://github.com/Yee5566/reactor-architect.git
) else (
    git remote set-url origin https://github.com/Yee5566/reactor-architect.git
)
git push -u origin main
if errorlevel 1 (
    echo.
    echo [推送未完成] 請確認：
    echo  1. 是否已在 https://github.com/new 建立名為 reactor-architect 的空白倉庫（不要勾選 README）
    echo  2. 是否已完成彈出視窗的 GitHub 帳號授權登入
    pause
    exit /b 1
)
echo.
echo ====================================================================
echo   上傳成功！
echo   程式碼網址：https://github.com/Yee5566/reactor-architect
echo   最後一步：到倉庫 Settings -^> Pages -^> Source 改選「GitHub Actions」
echo   約 1~2 分鐘後即可開啟線上遊玩網址：
echo     https://yee5566.github.io/reactor-architect/
echo ====================================================================
pause
