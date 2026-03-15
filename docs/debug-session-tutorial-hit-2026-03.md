# Debug 工作總結：Tutorial 手動打 note 無反應

**日期：** 2026-03  
**Session：** f20087  
**Branch：** feature/versus-mode  

**本篇摘要：** Tutorial 手動按鍵無反應 — 根因是依賴 `justPressed` 在 key-down 時已為 false；改為用 `_keysHeldFromOs` 以 OS 事件判斷「新按下」並 dispatch，修正後手動打 note 正常。另：debug display 關閉、log 改寫至 exe 同目錄。

---

## 1. 問題

- **Tutorial 手動按 WASD 打 note 時**：沒有 Strum/音符視覺、沒有計分與判定 popup。
- **用 `--auto-note-test` 自動注入時**：流程正常（計分與動畫都有）。

---

## 2. 根因（有 log 證據）

- 手動按鍵時 **`getInputByKey(key)?.justPressed` 始終為 false**。
- Flixel 鍵盤輪詢會先把該鍵設為 pressed，我們的 key-down 回調裡再呼叫 `updateKeyStates(key, true)` → `FlxInput.press()` 時，因已是 pressed，會設成 `PRESSED` 而非 `JUST_PRESSED`，故 `justPressed` 永遠 false。
- 因此從未執行 `onInputPressed.dispatch()`，輸入沒進佇列，`processInputQueue` 不會對這些按鍵跑 goodNoteHit。

---

## 3. 修正

### PreciseInputManager.hx

- **`_keysHeldFromOs:Map<Int, Bool>`**：以 OS key 事件為準，記錄「目前按下的鍵」。
- **Key down**：若 `!_keysHeldFromOs.exists(key)` 視為新按下 → `_keysHeldFromOs.set(key, true)` 並 **dispatch**；不再依賴 `justPressed`。
- **Key up**：`_keysHeldFromOs.remove(key)`。
- 在 `handleKeyDown` 與 `onKeyDownFallback` 皆套用上述邏輯。

### Preferences.hx

- `Preferences.init()` 改為一律呼叫 `setDebugDisplayMode(DebugDisplayMode.Off)`，左上角 FPS/RAM 除錯 overlay 不再顯示。

### TutorialInputDebugLog.hx

- Debug log 改為寫入 **執行檔所在目錄** 的 `debug-f20087.log`（`getDebugSessionLogPath()` 使用 `Sys.executablePath()` 取目錄），手動開遊戲與 `lime test` 寫入同一檔案。

---

## 4. 還原點（commits）

| Commit   | 說明 |
|----------|------|
| **c3ac9ad** | Restore point: tutorial manual hit fix (_keysHeldFromOs) + debug display off |
| **01c6bff** | Restore point: debug log path next to exe (manual launch = same log file) |

---

## 5. 驗證方式

1. 編譯：`lime build windows -debug`（只編譯不執行）。
2. 手動執行：`d:\Funkin\export\debug\windows\bin\Funkin.exe`。
3. 進入 Tutorial，用 WASD 手動打 note。
4. 確認：有 Strum/計分/判定 popup；log 出現 `isNewPress: true`、`dispatched`、`push_to_queue`、`branch_goodNoteHit`。

**Log 路徑：** `d:\Funkin\export\debug\windows\bin\debug-f20087.log`

---

## 6. Instrumentation

- Debug session log 仍保留在 `PreciseInputManager.hx`、`PlayState.hx`、`TutorialInputDebugLog.hx`。
- 驗證通過後可依需求移除。

---

*文件已儲存於 repo，還原點見上方 §4。*
