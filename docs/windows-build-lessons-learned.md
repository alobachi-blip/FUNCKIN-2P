# Windows 建置經驗總結（避免重犯）

本文件記錄一次 **VS 2019 + FunkinCrew Lime** 環境下成功完成 `lime build windows -debug -DFEATURE_DEBUG_FUNCTIONS` 的關鍵點與常見錯因，方便之後對照排查。

---

## 1. 必須在「有 MSVC 的 shell」裡建置

- **現象**：一般 PowerShell 裡 `cl.exe` 不在 PATH、`VCINSTALLDIR` 空，Lime 重編或遊戲 C++ 建置會失敗或行為異常。
- **做法**：先執行對應的 **x64** 環境腳本再建置，例如：
  - VS 2019 Community：  
    `"C:\Program Files (x86)\Microsoft Visual Studio\2019\Community\VC\Auxiliary\Build\vcvars64.bat"`
  - VS 2022（專案文件建議）：對應路徑下的 `vcvars64.bat`
- **建議**：從「x64 Native Tools Command Prompt」開 cmd，或在自己腳本裡 `call vcvars64.bat && ...`。

---

## 2. `Primitive not found : lime@lime_...`＝Neko 用的 `lime.ndll` 與 Haxe 端 CFFI 不一致

- **成因**：Lime **原始碼**（`NativeCFFI` 等）已更新，但 `ndll/Windows(64)/lime.ndll` 仍是舊版預編譯檔，或與目前 `haxelib dev lime` 指向的 tree 不符。
- **做法**（在已載入 MSVC 的 shell 中、專案根目錄）：
  1. `haxelib dev lime "<你的 .haxelib\lime\git 路徑>"`（若尚未 dev）
  2. `haxelib run lime rebuild windows -clean`
- **避免**：不要只改 Lime 的 `.hx` 卻不重編 ndll；不要中斷 `hmm reinstall -f lime` 這類「先刪後裝」流程（文件 `COMPILING.md` 亦有提醒）。

---

## 3. MSVC C1001（OpenAL `sdl2.cpp` 等）與 C++ 標準／編譯器世代

- **現象**：`lime rebuild` 在編譯 OpenAL Soft 時，MSVC 回報 **internal compiler error (C1001)**，常出現在 `alc/backends/sdl2.cpp` 等檔。
- **與文件差異**：`docs/COMPILING.md` 建議 **VS 2022、MSVC v143**；若機器上只有 **VS 2019**，在 **預設 `/std:c++20`** 下較容易觸發上述問題。
- **本機採用做法**（僅限 Windows、僅改 Lime 的 `project/Build.xml`）：在 `include BuildCommon.xml` **之後** 對 Windows 目標：
  - `unset HXCPP_CPP20`
  - `set HXCPP_CPP17`
  讓 **Lime 原生庫**以 C++17 編譯，重編通過。
- **長期建議**：安裝 **VS 2022 Build Tools** 後，可評估 **移除此覆寫**，回到官方建議的 C++20 路線，減少與上游分叉。

---

## 4. Haxe 端 `Type not found : lime.ui.FileDialogFilter`＝函式庫 commit 與 `hmm.json` 不一致

- **成因**：`flixel-addons`（等）版本 **新於** `hmm.json` 鎖定的 commit 時，會依賴較新 Lime API，但 Funkin 鎖定的 Lime 版本尚未提供該型別。
- **做法**：將相關 git 依賴 **checkout 到 `hmm.json` 的 `ref`**（例如 `flixel`、`flixel-addons`）。正式流程應使用專案提供的 **`hmm install`**（需先安裝 `hmm` haxelib），避免手動漂移。
- **避免**：長期在 `development` 分支上混用「自己升級的 flixel」與「未升級的 lime」。

---

## 5. 檢查清單（下次建置前快速掃一眼）

| 項目 | 預期 |
|------|------|
| Shell | 已 `vcvars64` 或 Developer Prompt |
| `haxelib path lime` | 指向預期的 Lime git（常為 `.haxelib/lime/git`） |
| `hmm.json` vs `.haxelib/*/git` | 重要庫的 **HEAD = ref**（或刻意記錄偏差原因） |
| 僅 VS 2019 | 確認是否仍保留 Lime `Build.xml` 的 Windows **C++17** 覆寫 |
| 改過 Lime / 換過分支 | 考慮再跑一次 `lime rebuild windows` |

---

## 6. 還原與「還原點」說明

- **本倉庫 Git**：`.haxelib/` 在 `.gitignore` 內，**Git 標籤無法**自動保存 haxelib 目錄內容；還原 Lime/Flixel 狀態需依 **`hmm.json` + `git checkout <ref>`** 或專案腳本。
- **Windows 系統還原點**：可在安裝/大改工具鏈前用「建立還原點」；與 Haxe 專案無直接關係，但可救作業系統層級誤操作。
- **建議**：在專案內用 **annotated tag** 標記「已知可編譯的遊戲原始碼 commit」，並把當時 **Lime `Build.xml` 是否含 C++17 覆寫**、**關鍵 haxelib ref** 寫進 tag 訊息或本文件日期欄。

---

*最後更新：對應一次成功建置與上述環境整理（2026-04-04）。*

---

## 附錄：本機已建立的還原參考

- **Git（遊戲原始碼）**：annotated tag **`restore/windows-build-ok-2026-04-04`**，指向包含本文件的 commit。還原範例：  
  `git checkout restore/windows-build-ok-2026-04-04`
- **Windows 系統還原點**：需在**以系統管理員身分執行**的 PowerShell 中建立，例如：  
  `Checkpoint-Computer -Description "Funkin build OK 2026-04-04" -RestorePointType MODIFY_SETTINGS`  
  一般權限會出現 Access denied，屬正常。
