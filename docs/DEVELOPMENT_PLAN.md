# Reactor Architect — 3D 核反應器模擬遊戲開發計畫

**文件版本：v1.0**  
**第一階段反應器：NuScale-inspired Light Water SMR**  
**開發引擎：Godot 4**  
**目標平台：Windows PC / Web Browser**  
**美術風格：Q 版 Low-poly 3D**  
**專案性質：核工程教育、策略及模擬遊戲**

---

# 1. 專案目標（Project Objective）

開發一款結合核工程、反應器物理、爐心裝載設計及電廠經營的 3D 互動式遊戲。

玩家將扮演一名 Q 版核電廠工程師，能夠在核電廠內自由移動、搬運燃料束、操作設備、配置反應器爐心、執行爐心分析，以及控制反應器運轉。

本遊戲不應只是單純的核電廠經營遊戲，而應具備一定程度的反應器物理教育價值，讓玩家能夠理解：

- 臨界、次臨界及超臨界的物理意義。
- 不同燃料特性對爐心行為的影響。
- 燃料空間配置與功率分布之間的關係。
- 功率尖峰因數（Power Peaking Factor, PPF）。
- 控制棒與反應度控制的基本概念。
- 反應器功率與溫度回饋。
- 冷卻系統及衰變熱的重要性。
- 反應器穩定運轉及保護系統的功能。

本專案必須兼顧以下四項需求：

1. 遊戲性。
2. 物理概念合理性。
3. 即時運算效能。
4. 未來反應器種類及功能的擴充性。

遊戲不是工程級核反應器分析工具，不應用於真實反應器設計、燃料管理、安全分析或運轉決策。

---

# 2. 核心開發原則

## 2.1 不使用外部粒子輸運程式

禁止將以下程式作為遊戲即時運算的必要元件：

- MCNP
- OpenMC
- Serpent
- SCALE
- PHITS
- 其他 Monte Carlo 粒子輸運程式

不要求玩家安裝 Python、核資料庫或額外的科學計算環境。

所有第一版遊戲運算應能在玩家本機或瀏覽器內完成，不需要遠端運算伺服器。

## 2.2 圖形與物理運算分離

遊戲使用完整 3D 場景，但物理計算不需要使用完整三維模型。

採用：

- 3D Rendering。
- 2D Assembly-level Core Representation。
- 輕量化空間代理模型。
- 簡化功率暫態模型。
- 集總參數熱流代理模型。

圖形顯示的解析度與物理求解網格必須彼此獨立。

## 2.3 模組化設計

不得將 NuScale 的設定直接寫死於主遊戲程式。

所有反應器應透過獨立 Reactor Module 載入。

未來新增其他反應器時，應能沿用現有角色、攝影機、燃料搬運、UI、存檔及任務系統。

## 2.4 優先完成可玩性

第一階段不得過度投入高精度物理模型、美術細節或大型電廠建設系統。

優先完成以下遊戲循環：

**拿取燃料 → 搬運燃料 → 配置爐心 → 執行分析 → 模擬起爐 → 觀察結果 → 修改配置。**

---

# 3. 第一款反應器：NuScale-inspired SMR

## 3.1 參考設計

第一款反應器以 NuScale US460 整合式壓水反應器（Integral PWR）作為概念原型。

保留以下主要設計特徵：

- 輕水冷卻。
- 輕水慢化。
- 整合式反應器壓力槽。
- 自然循環概念。
- 螺旋管式蒸汽產生器。
- 圓柱形圍阻容器。
- 反應器水池。
- 被動式安全系統概念。

第一版僅模擬單一反應器模組，不開發完整六模組電廠。

遊戲內的爐心採用獨立、虛構的教育用配置，不直接重建 NuScale 的實際燃料裝載設計、材料參數及控制系統。

## 3.2 爐心幾何

第一版使用二維正方形格位系統，每個有效格位代表一束燃料。

需求：

- 格位數量可由 Reactor Module 設定。
- 支援非正方形爐心外框。
- 支援無效格位。
- 支援空格位。
- 支援不同燃料種類。
- 支援燃料束裝載、卸載及交換。
- 支援以格位編號定位燃料束。
- 支援未來增加控制棒的視覺表示。

第一個測試場景使用虛構的 5×5 或 7×7 格位。

程式不得依賴特定格位數量，以便未來擴充不同爐心形狀。

---

# 4. 美術設計（Art Direction）

## 4.1 整體視覺風格

採用 Q 版 Low-poly 3D 美術風格。

參考方向：

- Overcooked：角色比例與互動方式。
- Satisfactory：工業設備及工廠配置。
- Two Point Hospital：Q 版建築及經營介面。
- Astroneer：圓潤、簡潔的科幻設備。

上述作品僅供美術方向參考，不得直接複製其角色、模型、貼圖及其他受保護資產。

整體色彩應明亮、乾淨，避免過度寫實、陰暗或恐怖的工業場景。

## 4.2 玩家角色

玩家角色為 Q 版核電廠工程師。

外觀需求：

- 頭大身小。
- 安全帽。
- 工作服。
- 安全鞋。
- 可選擇不同工作服顏色。
- 簡化臉部表情。
- 可攜帶控制平板或搬運工具。

必要動畫：

| 動畫 | 優先級 |
|---|---|
| Idle | P0 |
| Walk | P0 |
| Run | P0 |
| Pick up | P0 |
| Carry | P0 |
| Place | P0 |
| Interact | P1 |
| Success | P1 |
| Warning reaction | P2 |
| Customize character | P2 |

初期允許使用程式生成的幾何模型作為 Placeholder。

## 4.3 燃料束模型

燃料束外觀應具有以下特徵：

- 長方柱形。
- 可辨認的燃料棒陣列。
- 上、下端部結構。
- 不同燃料類型使用不同識別色。
- 放入爐心時具有平滑下降動畫。
- 可在燃料識別模式與功率熱圖模式間切換。

不需要逐根燃料棒建立獨立物理物件。

應優先使用共用 Mesh、材質及模型實例化技術，降低 Draw Calls。

## 4.4 反應器模型

反應器應支援三種顯示模式：

1. **正常模式：**完整反應器壓力槽與外部結構。
2. **剖面模式：**可見內部爐心、蒸汽產生器及主要設備。
3. **分析模式：**隱藏遮蔽物件，專注顯示燃料束與功率分布。

可額外加入簡化冷卻劑流動粒子效果，以呈現自然循環概念。

---

# 5. 遊戲場景設計（World Design）

第一版電廠由下列區域組成。

## 5.1 燃料儲存區（Fuel Storage Area）

功能：

- 儲存不同種類的燃料束。
- 顯示燃料類型與剩餘數量。
- 允許玩家拿取燃料。
- 允許玩家歸還燃料。
- 提供燃料資訊面板。
- 未來支援燃料購買及庫存管理。

第一版不模擬實際新燃料或用過核燃料儲存設施的工程細節。

## 5.2 燃料搬運區（Fuel Handling Area）

功能：

- 燃料運輸。
- 簡化吊車設備。
- 搬運動畫。
- 燃料暫存位置。

為提升遊戲性，允許角色直接攜帶縮小比例的燃料束。

後續版本再加入可操控吊車。

## 5.3 反應器廠房（Reactor Hall）

此區域為主要遊戲場景。

包含：

- 反應器壓力槽。
- 反應器水池。
- 燃料裝載平台。
- 爐心格位。
- 工作走道。
- 安全護欄。
- 吊車。
- 燃料位置指示器。

玩家靠近可互動區域時，系統應提示可執行的操作。

## 5.4 控制室（Control Room）

控制室包含：

- 爐心分析電腦。
- 反應器狀態面板。
- 功率曲線。
- PPF 顯示。
- 簡化臨界狀態指標。
- 溫度指標。
- 冷卻系統狀態。
- 起爐按鈕。
- 停機及 SCRAM 按鈕。
- 警報設備。

玩家可以進入控制室操作，也可以透過快捷鍵開啟分析面板。

---

# 6. 玩家操作系統

## 6.1 鍵盤與滑鼠

| 操作 | 預設按鍵 |
|---|---|
| 移動 | W、A、S、D |
| 跑步 | Shift |
| 拿取／互動 | E |
| 放置燃料 | F |
| 取消／返回 | Esc |
| 開啟爐心分析 | Tab |
| 切換顯示模式 | V |
| 旋轉攝影機 | 滑鼠右鍵 |
| 縮放攝影機 | 滑鼠滾輪 |

所有按鍵應透過 Godot Input Map 管理，不得直接寫死於角色程式。

## 6.2 攝影機

第一版使用斜俯視第三人稱攝影機。

必要功能：

- 跟隨玩家。
- 平滑移動。
- 360 度旋轉。
- 縮放。
- 避免穿過牆壁。
- 可切換至爐心俯視分析模式。
- 可從分析模式返回角色視角。

## 6.3 燃料互動

每束燃料應具有唯一 Assembly ID。

燃料狀態至少包含：

- In Storage。
- Carried。
- Loaded。
- In Transfer。

系統必須防止：

- 同一燃料束出現在兩個位置。
- 已有燃料的格位被重複裝載。
- 無效格位被裝載。
- 玩家同時拿取超過允許數量的燃料。
- 運轉狀態下執行燃料裝載。

玩家選擇格位時，應顯示格位高亮及操作提示。

---

# 7. 燃料系統（Fuel System）

第一版至少提供五種遊戲物件。

| ID | 類型 | 識別色 | 教育概念 |
|---|---|---|---|
| FUEL_L | 低等級燃料 | 綠色 | 較低反應性 |
| FUEL_M | 中等級燃料 | 黃色 | 中等反應性 |
| FUEL_H | 高等級燃料 | 橘色 | 較高反應性 |
| FUEL_BA | 可燃吸收體燃料 | 藍色 | 中子吸收 |
| DUMMY | 非燃料格位物件 | 灰色 | 非分裂區域 |

以上等級僅代表虛構遊戲中的相對材料特性，不指定實際鈾濃縮度、核種組成或商用反應器材料參數。

每一燃料類型應透過獨立資料物件定義。

建議欄位：

- Fuel Type ID。
- Display Name。
- Description。
- Display Color。
- Mesh Reference。
- Game Material Category。
- Fictional Material Profile ID。
- Inventory Quantity。
- Purchase Cost。
- Burnup State（預留）。
- Reactor Compatibility。

第一版燃料不需要隨時間改變核種組成。

未來再加入簡化燃耗狀態及燃料成本系統。

---

# 8. 反應器物理模組（Reactor Physics Module）

## 8.1 物理模型定位

物理模組的主要目的是呈現中子增殖、空間通量及相對功率分布之間的概念關係。

必須能快速回應玩家操作，且不依賴 Monte Carlo。

第一版採用受單群中子擴散方程式啟發的二維空間模型。

數學概念參考：

−∇·(D∇φ) + Σaφ = (1/k)νΣfφ

其中：

- D：中子擴散概念。
- Σa：吸收概念。
- Σf：分裂概念。
- ν：中子產生概念。
- φ：中子通量概念。
- k：中子增殖特徵值。

遊戲實作採用獨立的無因次虛構係數及抽象格位模型，不使用上述真實反應器的工程材料參數。

遊戲結果必須標記為 Simulated / Educational。

## 8.2 空間求解器

設計獨立的 ToyCoreSolver 模組。

必要功能：

- 接收有效格位資料。
- 接收各格位的虛構材料類別。
- 建立抽象空間耦合關係。
- 求得遊戲用增殖特徵值。
- 求得正規化空間分布。
- 計算相對功率分布。
- 計算格位層級 PPF。
- 回傳收斂或失敗狀態。

概念上可採用小型線性代數特徵值問題及反覆求解方法。

求解器應與 3D Scene Tree 完全分離，不得直接讀取 Mesh、材質或玩家節點。

第一版不包含：

- 真實反應器群常數。
- 商用爐心材料資料。
- 核種截面折疊。
- Pin-level reconstruction。
- 真實爐心臨界裝載搜尋。
- 自動燃料裝載最佳化。
- 工程級安全限值分析。

## 8.3 模擬 k-effective

UI 可顯示教育用 k-effective 指標，並提供以下物理概念說明：

| 狀態 | 概念 |
|---|---|
| k < 1 | 次臨界 |
| k = 1 | 臨界 |
| k > 1 | 超臨界 |

此指標不得被解讀為 NuScale 實際爐心計算結果。

必須注意：

- 超臨界不等於反應器失控。
- 臨界不等於反應器已達額定功率。
- 穩態特徵值無法單獨判定暫態安全性。
- 顯示精度應反映遊戲模型限制，避免造成高精度工程計算的錯覺。

## 8.4 功率分布

各燃料區域的功率代理值應同時反映：

- 遊戲通量分布。
- 燃料的相對分裂特性。
- 空間耦合關係。

對所有有效燃料格位進行正規化，使其可用於熱圖呈現。

非燃料區域不得產生分裂功率代理值。

## 8.5 Power Peaking Factor（PPF）

第一版只計算 Assembly-level Radial PPF。

對等體積燃料格位：

PPF = Maximum Relative Power / Average Relative Power

實作要求：

- 平均值只包含指定的有效燃料格位。
- 無燃料或總功率為零時，PPF 顯示 N/A。
- 等功率配置的 PPF 為 1。
- 功率不均勻時 PPF 大於 1。
- 結果不得出現 NaN、Infinity 或負功率。
- 不得將此 PPF 稱為 pin-level 或完整三維 PPF。

## 8.6 反應度

可提供下列教學公式：

ρ = (k − 1) / k

但應清楚標註 k 為遊戲代理模型結果，而非真實反應器計算值。

## 8.7 計算觸發條件

不得在每一個 Rendering Frame 中重新計算爐心。

只在以下情況觸發：

- 裝載燃料。
- 移除燃料。
- 更換燃料。
- 玩家按下 Analyze。
- 遊戲狀態要求重新計算。
- 未來版本材料狀態更新。

多次快速操作應合併處理，避免產生重複求解任務。

每次分析應保留對應的爐心配置版本編號，防止舊計算結果覆蓋新配置。

## 8.8 數值穩定性

求解器必須具有：

- 最大運算步數。
- 收斂狀態。
- 錯誤狀態。
- 輸入驗證。
- 零值處理。
- 運算時間紀錄。
- 可取消或分批執行機制。

求解失敗時，不得將未收斂結果標記為有效分析結果。

---

# 9. 反應器暫態及熱流模組

本功能於完成基本爐心分析後再開發。

## 9.1 功率動態模組

建立獨立的 GameKinetics 模組。

目標是以遊戲時間呈現：

- 功率上升。
- 功率下降。
- 穩定功率。
- 控制棒操作概念。
- 延遲反應概念。
- 溫度回饋概念。
- 緊急停機。

可以參考 Point Kinetics 的教育概念，但實際遊戲採用經限制的無因次動態模型。

不得以穩態 k-effective 直接指定瞬時絕對功率。

## 9.2 熱流代理模組

建立 ThermalModel 模組，初期採用集總參數概念。

遊戲狀態包含：

- 相對燃料溫度指標。
- 相對冷卻劑溫度指標。
- 相對熱功率。
- 相對熱移除能力。
- 自然循環狀態。
- 衰變熱指標。

應呈現以下定性關係：

- 熱功率增加可能造成溫度上升。
- 熱移除能力增加有助於降低溫度。
- 溫度變化具有時間延遲。
- 停機後仍存在剩餘熱量。
- 自然循環具有不同於強制循環的概念特性。

不使用真實 NuScale 熱流係數、操作曲線及安全系統設定值。

## 9.3 事故及異常事件

事故模組以虛構情境與遊戲狀態機實作。

可加入：

- 冷卻能力下降。
- 溫度偏高。
- 功率分布不均。
- 設備故障。
- 感測器異常。
- 電網負載變化。
- 保護系統啟動。

視覺效果包含：

- 警報音效。
- 紅色警示燈。
- 設備震動。
- 蒸氣粒子效果。
- 停機動畫。
- 事件結果面板。

不得只以 k-effective 大於 1 作為事故判定條件。

事故的觸發及結果為獨立的遊戲機制，不代表真實核事故預測。

---

# 10. 反應器狀態機（Reactor State Machine）

所有反應器操作應由統一狀態機管理。

| 狀態 | 說明 |
|---|---|
| SHUTDOWN | 停機 |
| REFUELING | 燃料裝載 |
| ANALYZING | 執行爐心分析 |
| READY | 完成分析，等待遊戲起爐 |
| STARTUP | 起爐動畫與功率上升 |
| OPERATING | 模擬運轉 |
| WARNING | 出現遊戲警告 |
| SCRAM | 緊急停機 |
| COOLDOWN | 停機後冷卻 |
| GAME_FAILURE | 遊戲任務失敗 |

狀態切換必須透過 ReactorController 管理。

UI 不得直接修改反應器內部狀態。

第一版以簡化且明確的狀態轉換為主，避免加入複雜的真實電廠運轉程序。

---

# 11. 資料視覺化（Scientific Visualization）

## 11.1 爐心顯示模式

提供以下五種模式：

1. Fuel Type：燃料種類。
2. Relative Flux：相對通量。
3. Relative Power：相對功率。
4. Temperature：溫度代理指標。
5. Assembly ID：格位編號。

## 11.2 Heatmap

相對功率與通量使用連續色階。

建議提供：

- 藍色至紅色的直覺色階。
- Viridis 或其他色覺友善色階。
- Color Legend。
- 最小值與最大值。
- 固定色階與自動色階切換。

不同配置結果比較時，應允許固定色階範圍，避免因自動縮放造成錯誤視覺判斷。

## 11.3 3D 功率分布圖

可在每個燃料格位上方顯示一根柱狀物件。

柱狀高度代表相對功率。

應能：

- 旋轉。
- 縮放。
- 點選指定燃料。
- 顯示格位數據。
- 切換為平面熱圖。

此顯示是二維分析結果的三維視覺化，不代表已計算軸向功率分布。

## 11.4 即時曲線

後續版本加入：

- Relative Power vs. Time。
- Temperature Index vs. Time。
- Coolant Condition vs. Time。
- Game Reactivity vs. Time。

曲線使用固定長度的資料緩衝區，避免長時間運轉造成記憶體持續增加。

---

# 12. UI / UX 設計

## 12.1 主遊戲 HUD

左上角：

- 目前反應器名稱。
- 遊戲時間。
- 任務目標。

右上角：

- 反應器狀態。
- 分析狀態。
- 模擬 k-effective。
- PPF。
- 相對功率。
- 警告指示。

左下角：

- 玩家操作提示。
- 目前攜帶的燃料類型。

右下角：

- Analyze。
- Core View。
- Fuel Inventory。
- Control Panel。

## 12.2 爐心分析視窗

應包含：

- 爐心配置圖。
- 功率熱圖。
- 相對通量熱圖。
- 模擬 k-effective。
- Assembly-level PPF。
- 分析完成時間。
- 求解狀態。
- 配置版本。
- 與前一次配置的結果比較。

## 12.3 燃料資訊視窗

玩家點選燃料束後，顯示：

- Assembly ID。
- Fuel Type。
- Core Position。
- Relative Flux。
- Relative Power。
- Temperature Index（後續版本）。
- Burnup State（後續版本）。

## 12.4 語言

第一版至少支援：

- 繁體中文（zh-TW）。
- 英文（en）。

所有 UI 文字應透過翻譯字串管理，不得將文字直接散落於程式碼中。

專業名詞應使用台灣核工程慣用語。

---

# 13. 遊戲模式

## 13.1 Sandbox Mode

玩家可以：

- 自由配置虛構爐心。
- 使用各種類型的遊戲燃料。
- 執行爐心分析。
- 觀察相對功率分布。
- 操作模擬控制室。
- 重置反應器。
- 儲存及載入遊戲配置。

此模式沒有經濟限制。

## 13.2 Tutorial Mode

第一版教學任務：

| 任務 | 教學目標 |
|---|---|
| 01 | 學會控制角色及攝影機 |
| 02 | 拿取及放置燃料束 |
| 03 | 完成爐心配置 |
| 04 | 閱讀分析結果 |
| 05 | 理解臨界與功率的差異 |
| 06 | 觀察功率分布及 PPF |
| 07 | 理解停機後仍需冷卻 |

## 13.3 Career Mode（未來版本）

加入：

- 燃料購買成本。
- 發電收益。
- 設備維修費用。
- 電網需求。
- 電廠聲譽。
- 科技樹。
- 反應器解鎖。
- 多模組電廠經營。
- 隨機任務及異常事件。

此模式不列入第一版 MVP。

---

# 14. 技術架構（Technical Architecture）

## 14.1 開發工具

| 項目 | 技術選擇 |
|---|---|
| Game Engine | Godot 4 穩定版 |
| Language | GDScript |
| Renderer | Compatibility |
| 3D Modeling | Blender |
| Asset Format | glTF / GLB |
| Configuration | JSON / Godot Resource |
| Version Control | Git |
| Repository | GitHub |
| Desktop Build | Windows x64 |
| Web Build | WebAssembly / WebGL 2.0 |
| Hosting | GitHub Pages 或 Cloudflare Pages |
| Save System | Local Save |

選定 Godot 穩定版本後，應在整個開發週期固定版本與 Export Templates，避免無預警升級造成相容性問題。

## 14.2 系統架構

Game Application

- Presentation Layer
  - 3D Scene
  - Player Character
  - Camera
  - Animation
  - UI
  - Heatmap
- Gameplay Layer
  - Player Interaction
  - Fuel Handling
  - Inventory
  - Mission System
  - Scoring
- Reactor Layer
  - Reactor Controller
  - Core State
  - Reactor State Machine
  - Reactor Module Interface
- Simulation Layer
  - Toy Core Solver
  - Power Distribution
  - Game Kinetics
  - Thermal Model
- Data Layer
  - Reactor Definitions
  - Fuel Definitions
  - Save Data
  - Settings

## 14.3 建議專案目錄

- reactor_architect/
  - project.godot
  - README.md
  - CHANGELOG.md
  - LICENSE
  - docs/
    - DEVELOPMENT_PLAN.md
    - GAME_DESIGN.md
    - PHYSICS_MODEL.md
    - TEST_REPORT.md
    - ASSET_LICENSES.md
  - assets/
    - characters/
    - reactors/
    - fuels/
    - buildings/
    - equipment/
    - materials/
    - textures/
    - animations/
    - audio/
    - fonts/
  - scenes/
    - main/
    - player/
    - world/
    - reactor/
    - fuel/
    - equipment/
    - ui/
  - scripts/
    - core/
    - player/
    - interaction/
    - inventory/
    - reactor/
    - simulation/
    - visualization/
    - ui/
    - save/
    - missions/
  - data/
    - reactors/
    - fuels/
    - missions/
  - localization/
  - tests/
    - unit/
    - integration/
    - performance/
  - builds/
    - windows/
    - web/

## 14.4 主要程式模組

| Script | 職責 |
|---|---|
| GameManager.gd | 遊戲生命週期 |
| PlayerController.gd | 角色移動 |
| CameraController.gd | 攝影機操作 |
| InteractionManager.gd | 互動偵測 |
| FuelAssembly.gd | 燃料束遊戲物件 |
| FuelDefinition.gd | 燃料資料定義 |
| FuelInventory.gd | 燃料庫存 |
| FuelHandling.gd | 拿取、放置、搬運 |
| CoreGrid.gd | 爐心格位及配置 |
| CoreState.gd | 爐心資料狀態 |
| ReactorDefinition.gd | 反應器模組設定 |
| ReactorController.gd | 反應器控制 |
| ReactorStateMachine.gd | 狀態管理 |
| ToyCoreSolver.gd | 遊戲空間模型求解 |
| PowerDistribution.gd | 相對功率與 PPF |
| GameKinetics.gd | 功率暫態代理模型 |
| ThermalModel.gd | 熱流代理模型 |
| HeatmapRenderer.gd | 熱圖材質與色階 |
| AnalysisPanel.gd | 分析結果 UI |
| ControlPanel.gd | 控制室 UI |
| SaveManager.gd | 存檔及讀檔 |
| MissionManager.gd | 教學及任務 |
| PerformanceMonitor.gd | 效能紀錄 |

## 14.5 資料流

玩家操作完成後，依以下架構更新：

1. PlayerController 接收玩家輸入。
2. InteractionManager 判斷互動對象。
3. FuelHandling 驗證並執行操作。
4. CoreState 更新燃料配置。
5. ReactorController 標記分析結果已過期。
6. 玩家啟動分析，或系統觸發自動分析。
7. Simulation Layer 讀取不可變的配置快照。
8. 求解器回傳 SimulationResult。
9. 驗證配置版本與結果有效性。
10. HeatmapRenderer 更新視覺化。
11. AnalysisPanel 更新顯示數據。

模擬結果物件至少包含：

- Configuration Revision。
- Simulation Status。
- Educational Multiplication Index。
- Relative Flux Array。
- Relative Power Array。
- Assembly-level PPF。
- Solver Diagnostics。
- Calculation Time。
- Model Version。

---

# 15. 未來反應器擴充架構

每一反應器均以獨立 Reactor Definition 管理。

未來新增反應器時，應只需要新增或替換：

- Reactor Metadata。
- Core Topology。
- Fuel Catalog。
- Reactor Scene。
- Physics Adapter。
- Thermal Adapter。
- Control Panel Configuration。
- Mission Definitions。

預定擴充方向：

| 反應器 | 類型 | 開發階段 |
|---|---|---|
| NuScale-inspired SMR | Integral PWR | 第一版 |
| BWRX-300-inspired | BWR | 未來 |
| AP1000-inspired | PWR | 未來 |
| HTR-PM-inspired | HTGR | 未來 |
| Natrium-inspired | SFR | 未來 |
| MYRRHA-inspired | ADS | 未來 |
| EFIT-inspired | ADS | 未來 |

所有反應器均採用教育用途的虛構物理設定。

不同反應器不得被強制套用完全相同的物理代理模型。

架構應預留不同格位形狀、能譜概念、熱流模型及外部中子源概念的介面。

---

# 16. 效能需求（Performance Requirements）

本遊戲最終必須能在一般電腦瀏覽器上執行。

以下為初期設計目標，而非已實測結果。

| 項目 | 目標 |
|---|---|
| Windows FPS | 60 FPS |
| Web FPS | 至少 30 FPS |
| 小型爐心分析 | 100 ms 以內 |
| 分析期間 | 角色操作不應明顯卡頓 |
| 初次網頁載入 | 目標 15 秒內，依網速調整 |
| Web 初始下載量 | 優先控制於 30 MB 內 |
| 長時間運轉 | 不應持續增加記憶體使用量 |
| 後端伺服器 | MVP 不需要 |

效能改善原則：

- 使用共用材質。
- 使用 Mesh Instancing 或 MultiMesh。
- 降低模型面數。
- 限制即時光源及陰影數量。
- 避免大量透明物件。
- 避免每幀重建爐心模型。
- 僅於必要時更新數值模型。
- 使用固定長度資料緩衝區。
- Web 版本優先支援單執行緒。
- 若分析較耗時，採分批執行或受控背景計算。

第一版不可依賴 Web 多執行緒或特殊伺服器標頭才能啟動。

---

# 17. 測試及驗證計畫（V&V）

## 17.1 功能測試

至少包含：

- 角色可正常移動。
- 攝影機可旋轉及縮放。
- 玩家可取得燃料。
- 玩家可放置燃料。
- 玩家可移除燃料。
- 空格位可被正確辨識。
- 不允許重複裝載。
- 燃料庫存正確更新。
- 爐心配置資料與畫面一致。
- 分析後可更新熱圖。
- 運轉時禁止重新裝載。
- SCRAM 可切換遊戲狀態。
- 存檔及讀檔正常運作。

## 17.2 數學模型測試

僅使用人工製造的數學問題與虛構材料資料。

必要測試：

- 單一格位測試。
- 均勻分布測試。
- 對稱性測試。
- 正規化測試。
- 非燃料格位測試。
- 零功率測試。
- 無效輸入測試。
- 不收斂測試。
- 重複執行一致性測試。
- 配置版本更新測試。

PPF 測試範例：

當四個格位的相對功率均為 1 時，PPF 應等於 1。

當四個格位的相對功率分別為 0.5、1.0、1.0、1.5 時，PPF 應等於 1.5。

## 17.3 物理概念驗證

確認遊戲不會傳達下列錯誤概念：

- 臨界等於額定功率。
- 超臨界必然造成事故。
- 急停後熱功率立即完全消失。
- 相對通量等於相對功率。
- 二維功率熱圖等於三維完整功率分布。
- 遊戲數值可直接應用於商用反應器。

必須由具核工程背景的人員審查教學文字、模型假設及結果呈現方式。

## 17.4 平台測試

至少測試：

- Windows 原生版本。
- Chrome。
- Edge。
- Firefox。

Web 版本必須實際透過 HTTP 或 HTTPS 網站測試，不應只以 Godot Editor 的執行結果判定網頁相容性。

---

# 18. 開發階段與 Milestones

## Phase 0：專案初始化

版本：v0.0.1

工作內容：

- 建立 Git Repository。
- 建立 Godot 專案。
- 設定 Compatibility Renderer。
- 建立專案目錄。
- 建立 Input Map。
- 建立基本測試框架。
- 建立 README。
- 建立第一個 Web Export。

驗收條件：

- Godot 專案可正常開啟。
- Windows 可執行。
- Web 測試頁面可正常載入。
- 無重大 Runtime Error。

## Phase 1：Q 版 3D 場景與角色

版本：v0.1

工作內容：

- 建立基本反應器廠房。
- 建立 Q 版工程師。
- 角色移動及碰撞。
- 攝影機控制。
- 基本光照及陰影。
- 建立燃料儲存區、反應器區與控制室。
- 建立基本互動提示。

驗收條件：

- 玩家可自由移動。
- 攝影機可旋轉及縮放。
- 角色不會穿越主要設備。
- Windows 與 Web 均可執行。

## Phase 2：NuScale-inspired 反應器

版本：v0.2

工作內容：

- 建立整合式反應器外觀。
- 建立簡化反應器水池。
- 建立可拆卸或隱藏外殼。
- 建立虛構爐心格位。
- 建立燃料束模型。
- 建立剖面模式及俯視模式。

驗收條件：

- 反應器模型可正常顯示。
- 可切換正常、剖面及爐心模式。
- 所有有效格位均可被辨識及選取。

## Phase 3：燃料裝載系統

版本：v0.3

工作內容：

- 建立五種遊戲燃料物件。
- 建立燃料庫存。
- 建立拿取、搬運及放置功能。
- 建立卸載功能。
- 建立格位驗證。
- 建立燃料識別 UI。

驗收條件：

- 玩家可以完成整個虛構爐心配置。
- 燃料物件與庫存數量一致。
- 不會發生重複燃料及無效裝載。
- 可以修改已完成的配置。

## Phase 4：爐心分析模組

版本：v0.4

工作內容：

- 建立 ToyCoreSolver。
- 建立相對通量分布。
- 建立模擬增殖指標。
- 建立相對功率分布。
- 建立 PPF。
- 建立分析結果物件。
- 建立數值測試。

驗收條件：

- 不同虛構燃料配置可產生不同分析結果。
- 結果可重複。
- PPF 通過人工測試案例。
- 無 NaN 或 Infinity。
- 求解失敗能正確提示。
- 不依賴外部輸運程式及核資料庫。

## Phase 5：科學視覺化與 UI

版本：v0.5

工作內容：

- 建立燃料種類熱圖。
- 建立相對通量熱圖。
- 建立相對功率熱圖。
- 建立 3D 柱狀功率圖。
- 建立爐心分析面板。
- 建立燃料資訊視窗。
- 建立歷次配置比較。

驗收條件：

- 熱圖與模擬結果一致。
- 點選燃料可顯示數值。
- 可比較不同配置。
- UI 明確標示教育模型結果。

完成此階段，即具有基本可玩性。

## Phase 6：模擬起爐與控制室

版本：v0.6

工作內容：

- 建立反應器狀態機。
- 建立起爐動畫。
- 建立遊戲功率動態。
- 建立簡化控制棒互動。
- 建立熱流代理模型。
- 建立 SCRAM。
- 建立即時曲線。
- 建立警報。

驗收條件：

- 可完成裝載、分析、起爐、運轉及停機的完整遊戲循環。
- 不同反應器狀態具有正確的操作限制。
- 停機後仍存在簡化剩餘熱量及冷卻狀態。

## Phase 7：遊戲化與教學

版本：v0.7

工作內容：

- 建立 Tutorial。
- 建立 Sandbox Mode。
- 建立評分系統。
- 建立異常事件。
- 加入音效及動畫。
- 加入繁體中文及英文。
- 改善操作提示。

驗收條件：

- 新玩家不需閱讀外部說明即可完成基本操作。
- 遊戲具有完整任務流程。
- 所有科學概念經審查。

## Phase 8：存檔、效能及公開測試

版本：v0.8

工作內容：

- 建立本機存檔。
- 建立設定儲存。
- 改善模型效能。
- 壓縮資產。
- 修正跨瀏覽器問題。
- 建立 Web 部署流程。
- 建立 Windows Release。

驗收條件：

- 可重新載入先前的遊戲配置。
- 主要瀏覽器可執行。
- 效能達到基本目標。
- 沒有阻止玩家完成核心循環的重大 Bug。

## Phase 9：正式版本

版本：v1.0

發布內容：

- Q 版 3D 工程師。
- NuScale-inspired SMR。
- 完整燃料搬運與裝載。
- 爬心分析及功率視覺化。
- 遊戲起爐及運轉。
- 簡化控制室。
- Sandbox Mode。
- Tutorial。
- 存檔。
- Windows 版本。
- Web 版本。

---

# 19. 功能優先級

## P0：必要功能

- 3D 角色移動。
- 攝影機。
- 燃料拿取。
- 燃料放置。
- 爐心格位。
- 虛構增殖指標。
- 相對功率。
- PPF。
- Heatmap。
- Web Export。

## P1：第一版正式功能

- 反應器剖面。
- 控制室。
- 起爐及停機。
- 功率暫態。
- 熱流代理模型。
- 警報。
- 教學。
- 存檔。
- 多語言。

## P2：後續功能

- 燃料燃耗。
- 氙毒效應。
- 科技樹。
- 電廠經營。
- 自動化設備。
- 多反應器模組。
- 多人遊戲。
- 雲端存檔。
- 排行榜。
- 玩家自訂場景。

P0 尚未完成前，不應大量開發 P2 功能。

---

# 20. 開發交付要求

每一階段必須交付：

1. 完整且可執行的 Godot 專案。
2. 所有新增或修改的原始碼。
3. 可開啟的場景檔。
4. 必要的測試案例。
5. 更新後的 README。
6. 更新後的 CHANGELOG。
7. 已知問題清單。
8. Windows 或 Web 測試結果。
9. 本階段驗收結果。

不得只提供架構說明、偽程式碼或尚未整合的零散 Script 作為完成品。

所有外部美術資產、字型、音效及程式庫均應記錄授權來源。

正式公開時，應標明本遊戲與 NuScale Power 無官方合作或授權關係，避免使用其商標作為遊戲品牌。

---

# 21. Coding Agent 執行指令

接手本專案的開發者或 AI Coding Agent 必須遵守：

1. 先檢查目前 Repository 與開發環境。
2. 依照本文件建立可執行的開發計畫。
3. 從 Phase 0 開始執行。
4. 優先完成可執行的垂直切片（Vertical Slice）。
5. 每完成一項功能，立即進行測試。
6. 不得在尚未完成前一階段時任意擴大開發範圍。
7. 不得使用 MCNP、OpenMC 或其他外部輸運程式。
8. 不得引入真實商用反應器燃料裝載與材料設計參數。
9. 不得將物理模型、UI 及 3D 模型寫在同一個 Script。
10. 不得為了通過測試而停用原有功能或隱藏錯誤。
11. 所有數值模型均需有獨立測試。
12. 所有遊戲功能均需考慮 Web 相容性。
13. 優先使用免費、可合法再分發的開發工具與美術資產。
14. 不得任意更換遊戲引擎。
15. 不得宣稱尚未執行的測試已通過。
16. 每個 Milestone 結束時建立 Git Commit。
17. 所有重大技術決策應記錄原因。
18. 若缺少美術資產，先使用 Placeholder，不應因此停止開發。
19. 持續維護專案開發進度及待辦事項。
20. 最終交付可供其他開發者繼續維護及擴充的完整專案。

初次執行時，請先完成 Phase 0 至 Phase 3 的可玩原型，確認角色移動與燃料裝載正常後，再開始整合物理分析模組。

最終目標不是產出一個技術展示畫面，而是一款具有實際遊戲操作、可重複遊玩的 3D 核工程教育遊戲。