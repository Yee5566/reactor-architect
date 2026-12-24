# 協作與修改指南（Contributing Guide）

歡迎朋友、核工同好與 AI 開發工具一起參與修改 **Reactor Architect 核反應器架構師**！

## 1. 參與修改的兩種方式

### 方式 A：受邀協作者（Collaborator）
專案擁有者（`Yee5566`）可於 GitHub 倉庫的 **`Settings → Collaborators`** 將您的帳號加入，即可直接 clone 與 push 分支。

### 方式 B：一般公開貢獻（Fork + Pull Request）
1. 在 GitHub 右上角點擊 **Fork** 複製一份到自己的帳號。
2. 在本機修改程式碼（使用 Godot `4.4.1-stable` 或任何 AI 程式工具；建議先閱讀 [AGENTS.md](AGENTS.md)）。
3. 提交變更並發起 **Pull Request (PR)** 至 `main`。
4. GitHub Actions 會自動執行全套 **21 項 Headless 自動化測試**（`ci-test.yml`），確認無語法錯誤與物理／庫存不變量毀損。
5. 專案擁有者審核並點擊 **Merge** 後，GitHub Pages 會於 1～2 分鐘內自動重新打包並更新線上網頁版！

## 2. 本機驗證指令

修改後請務必先跑完自動化測試（需 `0 Failed`）：

```bash
godot --headless --path . --import --quit
godot --headless --path . -s res://tests/test_runner.gd
```

## 3. 核心規範

- 維持 **Godot 4.4.1-stable (`GL Compatibility`)** 與單執行緒 WebGL 2.0 相容性（`variant/thread_support=false`）。
- 物理求解模組（`scripts/simulation/`）保持純 `RefCounted`，不可相依任何 3D/UI `Node`。
- 本專案為教育用虛構代理模型，與 NuScale Power 無官方關聯，請勿引入真實商業燃料參數或外掛 MCNP/OpenMC。
