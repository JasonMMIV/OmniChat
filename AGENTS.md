# OmniChat 專案規則

Flutter 跨平台 LLM 聊天用戶端（Windows 桌面＋Android 為主發行目標，Fork 自 Kelivo，AGPL-3.0）。詳細架構、設計契約與平台避坑見 `OmniChat 專案開發與維護手冊.md`（按需查閱）。

## 維護與文件原則

- **手冊保持現行狀態，不寫流水帳**：`OmniChat 專案開發與維護手冊.md` 只記錄現行架構、不變式、設計契約、刻意不導入清單與跨平台避坑規則，不是更新日誌（修改歷程交由 `git log`）。
  - 新增／變更架構、平台陷阱、供應商相容規則或回撤方案時，**就地更新對應章節並刪除過時敘述**；一般 Bug fix、UI 微調、依賴升版、純視覺或 l10n 增補不必更新手冊。
  - 禁止在檔頭或內文堆疊版本歷程、事故故事、計畫階段編號（`P0`/`M5`/`PR 1`）、逐檔測試清單或本機計畫檔連結；不寫死易漂移計數（測試數、按鈕數、工具數），改指單一事實來源。
- **計畫文件僅限本機（local-only）**：
  - 檔名含「計畫」或 `plan` 的 Markdown 文件，一律視為本機工作文件。
  - 不得對這類文件執行 `git add`、commit、push，也不得包含在 PR 中；不得以 `git add -f`、`git commit --no-verify` 或 `git push --no-verify` 繞過。
  - 若已被追蹤，執行 `git rm --cached "<file>"` 移除追蹤並保留本機檔案；公開文件（`README.md`、`docs/`、隱私政策）不受此限。

## 跨模組紅線

- **Windows 禁止未守衛的 `SelectionArea`**：串流訊息流使用原生 `SelectionArea` 會觸發 `flutter_windows.dll` Semantics UAF 崩潰；桌面選取沿用既有 `SelectCopyDialog` 或唯讀 `SelectableText`。
- **裝置私有設定必入 `_localOnlyKeys`**：新增不應隨雲端備份同步的 SharedPreferences 鍵時，必須同步加入 `lib/core/services/backup/backup_preferences.dart` 的 `_localOnlyKeys`。
- **Drift codegen 防刪 legacy Hive 產生檔**：`hive_generator` 已移除，執行 `dart run build_runner build` 會刪除既有 `lib/core/models/*.g.dart`，跑完必執行 `git checkout -- lib/core/models/*.g.dart`。
- **l10n 與圖示契約**：文案變更須同步 `lib/l10n/app_{en,zh,zh_Hans,zh_Hant}.arb` 並跑 `flutter gen-l10n`；新增 Lucide 圖示先在 `lib/icons/lucide_adapter.dart` 註冊。
- **保留 vendored 補丁**：升級或觸及 `dependencies/`（尤以 `dependencies/mcp_client` 的 STDIO 樹清理／`handshakeTimeout`／`allowMalformed`／Streamable HTTP 錯誤轉發）時須保留既有補丁。

## 驗證與防護 hooks

```powershell
flutter gen-l10n                 # 修改 lib/l10n/*.arb 後執行
dart format --output=none --set-exit-if-changed lib test
flutter analyze                  # 全專案須 0 errors
flutter test                     # 執行測試（或指定 test/<file>_test.dart）
```

首次 clone 後啟用 local-only 計畫檔防護 hooks（`.gitignore` 另忽略 `*計畫*.md`）：

```sh
git config core.hooksPath .githooks
```
