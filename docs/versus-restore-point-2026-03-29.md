# Versus 模式里程碑 — 還原點說明（2026-03-29）

## 如何還原到此狀態（Git）

在儲存庫根目錄 `D:\Funkin`：

```powershell
git fetch --tags
git checkout restore-point/versus-2026-03-29
```

若要在目前分支上只「對齊」此標籤（小心覆蓋工作區）：

```powershell
git reset --hard restore-point/versus-2026-03-29
```

子模組 `assets` 在此提交時會指向對應 commit；若切換標籤後 assets 不一致：

```powershell
git submodule update --init --recursive
```

**Windows「系統還原點」**：需在本機「建立還原點」手動操作；本文件僅記錄 **Git 標籤** 作為開發還原點。

---

## 功能整理

### Story / Versus 入口分離（資料驅動）

- `LevelData.versusLobbyOnly`（預設 `false`）；`assets/preload/data/levels/versus.json` 設為 `true`。
- `Level.isVersusLobbyOnly()`。
- `StoryMenuState`：`isVersusLobby`、週列表過濾、`rememberSelection` 與靜態記憶 fallback；`selectLevel` 以 `isVersusLobbyOnly()` 開 Versus 流程與日誌。

### Versus 大廳固定雙人（1P vs 2P）

- 移除 `VersusOpponentSelectSubState`（不再 VS CPU / VS 2P 選單）。
- 進 Versus 週後直接 `openVersusCharacterSelect(..., true)`，並記錄 `versus_lobby_force_2p`。

### 週內下一首保留雙人

- `PlayState` 內接關 `LoadingState.loadPlayState` 補上 `versusMode: versusMode`（含 `eggnog` 分支）。

### 建置版本戳記

- `project.hxp`：`meta.version = VERSION + "+" + 本機時間戳 `YYYYMMDD-HHMMSS`（`formatBuildTimestamp()`）。

### 日誌（`logs/versus-flow.log`）

- `VersusFlowLog`：選單與載入流程事件。
- `#if FEATURE_DEBUG_FUNCTIONS` 且 `versusMode` 時：`versus_p1_note_hit`、`versus_p2_note_hit`、`versus_p2_ghost_press`。

---

## 主要變更檔案（參考）

| 區域 | 路徑 |
|------|------|
| 建置 | `project.hxp` |
| 資料 | `source/.../LevelData.hx`、`assets/preload/data/levels/versus.json` |
| UI | `StoryMenuState.hx`、`Level.hx`、`VersusCharacterSelectSubState.hx`；刪除 `VersusOpponentSelectSubState.hx` |
| 玩法 | `PlayState.hx` |
| 載入 | `LoadingState.hx` |
| 日誌 | `source/funkin/util/logging/VersusFlowLog.hx` |

---

## 驗收備忘

- Story 列表不含 `versusLobbyOnly` 週；Versus 入口僅顯示此類週。
- Versus：`versusMode` 貫穿週內多首；debug log 可見雙人命中與 ghost（若有誤觸發可再調整順序）。
- 每次 `lime build` 後 `meta.version` 時間戳應更新。
