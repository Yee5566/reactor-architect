# Reactor Architect

**Reactor Architect（核反應器架構師）** 是一款以 **Godot 4.4.1-stable（GDScript + GL Compatibility）** 開發的 3D Q 版核反應器模擬與核工程教育遊戲。第一階段以 NuScale-inspired 輕水整合式小型模組化反應器（Integral PWR SMR）為概念原型，協助玩家以直覺互動方式理解臨界性、空間通量與功率分布、水慢化劑／反射層效應、功率尖峰因數（PPF）、控制棒與負溫度回饋、自然循環及停機後衰變熱等核心觀念。

> **重要聲明（Educational Disclaimer）**
> 本專案僅為核工程教育與策略模擬遊戲，採用獨立設計之無因次虛構材料與代理模型，**並非**工程級核反應器分析工具，不得用於真實反應器設計、燃料管理、安全分析或運轉決策。本專案與 NuScale Power **無任何官方合作或授權關係**。

## 正式版功能總覽（`v1.1.0` 網頁分享版與視覺精修版）

- **4 款可插拔 Q 版角色外觀**：支援即時切換 **人類工程師、柴犬工程師、橘貓工程師、水豚工程師** 與 4 種工作服配色。
- **NuScale-inspired 37 格位反應器模組**：完全資料驅動 `ReactorDefinition` 與非正方形 `CoreTopologyDefinition`（7×7 準圓形 37 有效格位），按 `V` 切換 **正常／剖面（含 3D 控制棒組、銅色螺旋蒸汽產生器與自然循環流體）／爐心分析** 三模式。
- **5 種無限供應教育燃料與高對比深色粗體標示**：`低濃縮度燃料 (2.0%)`、`中濃縮度燃料 (3.5%)`、`高濃縮度燃料 (4.9%)`、`含可燃毒物的燃料 (3.5%)`、`假燃料塊 (0% 無燃料)`；**無數量上限**（可全爐心 37 格皆放同一種燃料），每束自動配發唯一 `Assembly ID`，運轉／冷卻中自動鎖定裝卸。
- **純 GDScript 空間物理求解器（`ToyCoreSolver`）**：單群擴散啟發式二維求解器（Cholesky 預分解＋冪次反覆法，37 格位求解僅 `~3.4 ms`）；**無須填滿 37 格**，未裝載空格自動作為**水慢化劑（Water Moderator）**參與計算，並輸出模擬 `k-effective`、Assembly-level Radial PPF 與 `S/A/B/C` 爐心設計評分。
- **5 模式科學視覺化**：燃料種類、相對通量熱圖、相對功率熱圖、溫度代理熱圖、3D 功率柱狀圖，支援 Viridis／藍紅雙色階、固定／自動範圍與歷次版本 Δk / ΔPPF 比較。
- **暫態動力學、自然循環與控制室（`GameKinetics` & `ThermalModel`）**：控制棒插入度滑桿、二次側冷卻能力滑桿、負溫度回饋自動穩定、異常事件模擬（冷卻下降／控制棒滑出）、保護系統警告與超溫自動 `Auto-SCRAM`、急停後**衰變熱（Decay Heat）**持續冷卻，以及固定長度環狀緩衝即時趨勢圖 `TrendChart`。
- **7 關卡互動式教學（Tutorial Mode）與沙盒模式（Sandbox Mode）**：內建完整 7 步核工教學引導與觀念提示，並支援繁體中文（台灣核工慣用語）／英文即時切換。
- **本機存檔與設定保存（`SaveManager`）**：使用 `user://` JSON 儲存爐心配置、教學進度、語言與角色外觀（同時相容 Windows AppData 與瀏覽器 IndexedDB）。

## 快速執行與開發指令

### 直接遊玩與分享網頁給朋友
- **Windows x64 桌面版**：執行 `builds/windows/ReactorArchitect.exe`
- **本機／同 Wi-Fi 預覽網頁版**：雙擊專案目錄下的 `start_web_preview.bat`（或執行 `python -m http.server 8080 --directory builds/web`），開啟 `http://localhost:8080`。
- **30 秒免費產生公開網址丟給朋友玩（免設定 COOP/COEP 標頭）**：
  直接將已打包好的 **`builds/ReactorArchitect_Web_Share.zip`** 拖曳上傳至以下任一免費靜態網頁平台，即可立即獲得 `https://` 遊戲網址貼到 LINE / Discord：
  1. **Cloudflare Pages**（`dash.cloudflare.com` → Workers & Pages → Create → Pages → Upload assets → 上傳 `ReactorArchitect_Web_Share.zip`）
  2. **itch.io**（建立專案 → Kind of project 選 `HTML` → 上傳 `ReactorArchitect_Web_Share.zip` 並勾選 *This file will be played in the browser*）
  3. **Netlify Drop**（開啟 `https://app.netlify.com/drop` → 直接把 `builds/web` 資料夾或 `ReactorArchitect_Web_Share.zip` 拖進網頁）
  4. **GitHub Pages**：專案已內建 `.github/workflows/deploy-pages.yml`，推送至 GitHub 並於 Settings → Pages 選擇 `GitHub Actions` 即自動發布！

### 自動化測試與雙平台匯出
```powershell
Godot_v4.4.1-stable_win64_console.exe --headless --path . -s res://tests/test_runner.gd
Godot_v4.4.1-stable_win64_console.exe --headless --path . --export-release "Windows Desktop" builds/windows/ReactorArchitect.exe
Godot_v4.4.1-stable_win64_console.exe --headless --path . --export-release "Web" builds/web/index.html
```

## 操作說明

| 操作 | 按鍵 |
|---|---|
| 移動／跑步 | `W`、`A`、`S`、`D` ／ `Shift` |
| 拿取／互動／進入爐心／從爐心卸載 | `E` |
| 放置燃料至爐心／歸還至儲存架 | `F` |
| 退出爐心擺放視角 | `Q`（或 `Esc`） |
| 切換反應器顯示模式（正常／剖面／分析） | `V` |
| 開啟／切換爐心分析視角 | `Tab` |
| 旋轉／縮放攝影機 | 滑鼠右鍵拖曳 ／ 滾輪 |
| 爐心視角點選／裝載格位 | 滑鼠左鍵 |

## 已知限制與後續 P2 擴充方向

- 第一版聚焦單一 NuScale-inspired SMR 模組與二維組件層級穩態＋集總暫態教育模型；燃料燃耗演進、氙毒效應、Career 經濟科技樹與額外反應器（如 BWRX-300、HTR-PM、MYRRHA ADS）已預留資料層介面供後續版本擴充。
