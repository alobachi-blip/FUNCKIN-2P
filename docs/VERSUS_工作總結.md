# 雙人模式（Versus）主選單按鈕 — 工作總結

## 目標
在主選單加入「雙人模式」入口，並使用自製 VERSUS 按鈕圖。

---

## 已完成項目

### 1. 主選單入口
- **位置**：主選單第二項（Story Mode 下方）
- **程式**：`source/funkin/ui/mainmenu/MainMenuState.hx`
  - versus 按鈕使用圖檔 `mainmenu/versus`（不再共用 storymode）
  - 點擊後進入 Story 選單並預設開啟 versus 關卡

### 2. 按鈕圖資源
- **路徑**：`assets/preload/images/mainmenu/`
- **檔案**：
  - `versus.png` — 主圖（1024×1024，6 行：3 selected + 3 idle，已去背、黑邊加粗）
  - `versus.xml` — Sparrow 雪碧圖定義（對應 1024×1024 六行排版）
  - `versus_raw.png` — 原始生成圖備份

### 3. 腳本工具
- **`scripts/remove_versus_labels.py`**
  - 移除圖上座標數字（如 398,90）
  - 輸出 RGBA 並將黑色改為透明（去背）
  - 使用：`python scripts/remove_versus_labels.py [輸入.png] [輸出.png]`
- **`scripts/thicken_outline.py`**
  - 加粗圖中黑色描邊，讓黑底線更明顯
  - 使用：`python scripts/thicken_outline.py [versus.png]`

### 4. 還原點（Git）
- **主專案**：commit `216b7cc` — 「還原點: versus 按鈕去背與加粗黑邊」
- **assets 子模組**：commit `8a46d872` — 「versus 按鈕: 去背 + 加粗黑邊」  
  還原指令：`git checkout 216b7cc`，再 `cd assets && git checkout 8a46d872`

---

## 按鈕規格摘要
- **idle**：3 行，每行 615×122，白字無描邊，三行僅垂直微移做彈跳動畫
- **selected**：3 行，每行約 796×181，黑字白描邊
- **格式**：PNG、RGBA（透明背景）、黑邊已加粗

---

## 編譯與執行
- Windows debug：`lime build windows -debug`
- 輸出目錄：`export/debug/windows/bin/`

---

*最後更新：依本次工作內容整理*
