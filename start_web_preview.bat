@echo off
chcp 65001 >nul
title Reactor Architect - Web 版預覽伺服器
echo ========================================================
echo   Reactor Architect 核反應器架構師 (3D Web 版預覽)
echo ========================================================
echo.
echo 正在啟動本機網頁伺服器：http://localhost:8080
echo 同一個 Wi-Fi / 區網內的朋友也可透過您的區網 IP:8080 連線遊玩！
echo （關閉此視窗即可停止伺服器）
echo.
start "" "http://localhost:8080"
python -m http.server 8080 --directory "%~dp0builds\web"
