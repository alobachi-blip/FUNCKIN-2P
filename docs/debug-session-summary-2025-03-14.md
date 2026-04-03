# 除錯工作總結（2025-03-14）

## 一、已完成的工作

### 1. 判定拿不到分的修正（已實作並有 log 驗證）

- **原因**：`processInputQueue()` 比 `processNotes()` 先跑，`getNotesMayHit()` 用的是「上一幀」的 `note.mayHit`，本幀剛進判定窗的 note 還沒被設成可打，所以每次按鍵都走 **ghostMiss**，永遠沒有 goodNoteHit。
- **作法**：在 `PlayState.update()` 裡，在呼叫 `processInputQueue()` **之前**，先對玩家 strumline 的每個 note 呼叫 `GRhythmUtil.processWindow(note, !isBotPlayMode)`，讓本幀的 mayHit/hasMissed 先更新，再處理按鍵。
- **結果**：自動測試 log 顯示有 **goodNoteHit**、**judge**、**scoreable: true**，分數有正常計算；**沒有** ghostMiss。

### 2. 自動測試流程（無需人力操作）

- **CLI**：`Funkin.exe --auto-note-test`（在 `CLIUtil.hx` 新增 `--auto-note-test`、`CLIParams.autoNoteTest`）。
- **InitState**：若 `params.autoNoteTest` 為 true，設 `PlayState.autoNoteTestRequested = true` 並 `startSong('tutorial', 'normal')`，直接進 Tutorial。
- **PlayState**：
  - 每 3 幀若 `getNotesMayHit()` 有 note 就注入一筆合成按鍵。
  - 結束條件：**累積 5 筆 scoreable 的 goodNoteHit** 或 **播放時間 ≥ 90 秒**，然後 `endSong()`。
- **ResultState**：若 `PlayState._autoNoteTestExitRequested` 為 true，約 1 秒後 `Sys.exit(0)`。
- **Debug 手動注入**：在 `FEATURE_DEBUG_FUNCTIONS` 下，按 **0** 可注入一筆「當前第一個可打 note」的合成按鍵。

### 3. 還原點

- **Commit**：`710cb2e`（分支 `feature/versus-mode`）
- **訊息**：`還原點: 判定窗順序修正 + 自動測試 (--auto-note-test)`
- **包含檔案**：PlayState、CLIUtil、InitState、ResultState、GRhythmUtil、TutorialInputDebugLog、PreciseInputManager（共 7 個）。

### 4. 其他

- 說明：幾幀算成功、判定規則（Sick/Good/Bad、PBOT1、HIT_WINDOW_MS 160ms 等）。
- 在 `processInputQueue` 與 `goodNoteHit` 加了 **H6 notesInRange**、**judge（含 scoreable）** 等 debug log，寫入 `debug-3303b4.log`。

---

## 二、尚未解決／待釐清的問題

### 1. 手動測試時按鍵完全不參與判定（優先）

- **現象**：手動玩 Tutorial 時，log 有 **OS key (fallback)**、有 **note marked hasMissed**，但**完全沒有** processInputQueue 的 "entry" / "notesInRange" / "goodNoteHit" / "ghostMiss"。
- **推論**：`processInputQueue()` 開頭若 `isInCutscene || disableKeys` 為 true 會清空 queue 並 return，因此**手動測試時很可能整段都處於 cutscene 或 disableKeys**，按鍵被丟棄、全部變成 miss。
- **待做**：
  - 查 Tutorial / PlayState 中 **isInCutscene**、**disableKeys** 的設定時機，確認可玩段落是否應為 false。
  - 必要時在 `processInputQueue` 開頭加 log（例如僅在 `isInCutscene || disableKeys` 時寫一筆），方便下次手動測試時對照 log 確認。

### 2. Instrumentation 是否保留或移除

- 目前仍保留：H1/H3/H4/H5/H6、TutorialInputDebugLog.agentLog、goodNoteHit 的 judge log、ZERO 鍵注入、auto-note-test 等。
- 待決定：問題 1 解決且手動測試正常後，是否移除或縮減這些 debug 程式碼。

### 3. 其他未納入還原點的變更

- `git status` 裡還有其他已修改檔案（如 FunkinMemory、Preferences、LevelRegistry、FreeplayState、MainMenuState 等），未放進還原點 commit；若之後要一併整理或再建一個還原點，可再決定要 commit 哪些。

---

## 三、重要路徑與指令

| 項目 | 路徑／指令 |
|------|------------|
| 專案根目錄 | `d:\Funkin` |
| Debug 執行檔 | `d:\Funkin\export\debug\windows\bin\Funkin.exe` |
| 自動測試 | `.\Funkin.exe --auto-note-test`（在 bin 目錄執行） |
| Debug log | `debug-3303b4.log`（在 exe 所在目錄或專案根目錄） |
| 還原點 | `710cb2e` |
| Debug 建置 | `lime build windows -debug -DFEATURE_DEBUG_FUNCTIONS` |

---

## 四、建議的下一步

1. **優先**：查 `isInCutscene` / `disableKeys` 在 Tutorial 的設定，必要時加 log，再手動玩一次並看 log 是否出現 "entry" / goodNoteHit。
2. 手動測試通過後，再決定是否移除或精簡 instrumentation。
3. 若有需要，再補一次還原點或整理其他未 commit 的變更。
