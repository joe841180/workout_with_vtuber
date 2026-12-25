---
paths:
  - "lib/**"
  - "test/**"
description: 命名規則（權威）— 檔名、類別、provider、儲存 key、測試、commit，以及既存例外。編輯 lib 或 test 時載入。
---

# 命名規則

> 本檔是全專案命名的**單一權威**，對照實際程式碼撰寫。程式碼是最終事實來源，發現落差時修正本檔。
>
> 通則：**改既有檔跟隨該檔既有命名；新檔套用本檔規則。** §4 的既存例外沿用現況，勿擴散、勿順手改名。
> 領域名詞用哪個字，查 `docs/glossary.md`。

## 1. Dart 通用

- 檔名：`snake_case.dart`；類別 / enum：`PascalCase`；函式、變數、enum 值：`lowerCamelCase`。
- 常數用 `lowerCamelCase`，不用 `SCREAMING_SNAKE_CASE`。跨檔共用的頂層數值 / 字串常數加 `k` 前綴（`kTouchTarget`、`kDefaultThemeIdLight`）；物件與清單不加（`themeRegistry`、`appSnackBarTheme`）。
- 只在檔內使用的類別與函式加 `_` 前綴。
- 一個檔案聚焦一個主要匯出，檔名對應它。

## 2. 各層

| 對象 | 檔名 | 符號 | 範例 |
|------|------|------|------|
| Domain model | `<noun>.dart` | `PascalCase` | `workout_session.dart` → `WorkoutSession` |
| 單一 script | `<verb>_<noun>_script.dart` | 頂層函式 `<verb><Noun>()` | `start_workout_script.dart` → `startWorkout()` |
| 一組相關 script | `<topic>_scripts.dart` | 頂層函式，或共用注入依賴的 `<Noun>Scripts` | `control_scripts.dart`、`preset_scripts.dart` → `PresetScripts` |
| 唯讀查詢 | `<topic>_queries.dart` | 頂層純函式，名詞命名 | `session_queries.dart` → `overallProgress()` |
| Port | `<noun>_repository.dart` 等 | `<Noun>Repository`，**不加 `I` 前綴** | `PresetRepository` |
| Port 實作 | `<tech>_<noun>_repository.dart` | `<Tech><Noun>Repository` | `SharedPrefsPresetRepository` |
| 平台能力 adapter | `<noun>_adapter.dart` | `<Noun>Adapter` | `AudioAdapter` |
| 畫面 | `<name>_screen.dart` | `<Name>Screen` | `RunningScreen` |
| 可重用 widget | `widgets/<name>.dart` | `PascalCase` | `StepperField`、`TimelineStrip` |
| Riverpod provider | 就近放在 `providers.dart` 或該主題的檔案 | `<name>Provider`、`<Name>Notifier` | `presetListProvider` → `PresetListNotifier` |
| 測試 | `test/<layer>/<target>_test.dart` | 描述寫行為，用英文 | `session_scripts_test.dart` |

- 會丟失語意的泛用名（`utils.dart`、`helpers.dart`、`manager`）不要用。
- 測試描述寫「在什麼情況下會怎樣」，例如 `'skip on last segment finishes'`，不要寫函式名。

## 3. 跨領域

| 對象 | 規則 | 範例 |
|------|------|------|
| SharedPreferences key | `snake_case`；存結構化資料的加版本後綴 | `workout_presets_v1`、`selected_theme_id` |
| Theme id | `snake_case`，**已持久化，不可改名** | `demo_glass` |
| 通知按鈕 / 指令 id | 集中在 `WorkoutCommand`，兩條路徑共用同一組字串 | `pause`、`skip` |
| Asset 路徑 | 小寫 `snake_case`，依類型分目錄 | `sounds/countdown.wav` |
| Git commit | Conventional Commits：`<type>(<scope>)?: <english summary>`；type 用 `feat` / `fix` / `docs` / `refactor` / `test` / `chore` / `style` | `feat(session): add restart script` |
| 文件檔名 | `kebab-case.md`，主題導向 | `testing-strategy.md` |

JSON 欄位名由 `json_serializable` 依 Dart 欄位名產生，而且已經存在使用者手機裡：
**改 domain model 的欄位名等於改儲存格式**，需要相容處理（`@JsonKey(name: ...)` 或資料遷移）。

## 4. ⚠️ 既存例外（沿用勿擴散）

- `infrastructure/preset_repository_impl.dart`：檔名用 `_impl` 而非技術前綴，類別名 `SharedPrefsPresetRepository` 則符合規則。新實作請用技術前綴檔名。
