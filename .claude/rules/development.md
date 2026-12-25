---
paths:
  - "lib/**"
  - "test/**"
description: 開發規範 — 分層落點、新增功能順序、重構紀律、UI 文案與錯誤訊息、文件維護。編輯 lib 或 test 時載入。
---

# 開發規範

> 規則的理由與完整禁止清單在 `docs/architecture.md`；命名在 `.claude/rules/naming.md`。
> 這個 app 的不變量（`tick` 為純函式、計時在 service isolate、音效在 main isolate 等）在 `CLAUDE.md`，本檔不重複。

## 1. 這段程式該放哪

| 要寫的東西 | 放哪 |
|------------|------|
| 資料形狀、enum | `domain/` |
| 規則、狀態轉移、驗證、計算 | `application/` 的 script 或 query |
| 讀寫儲存、播音效、通知、任何 plugin 呼叫 | `infrastructure/` |
| 畫面、手勢、導頁、對話框、組裝 provider | `presentation/` |

- 依賴只能往內：`presentation → application → domain`，`infrastructure → application / domain`。
- `domain/` 與 `application/` 不得 import Flutter 或任何 plugin，否則就失去免 mock 測試的能力。
- Widget 裡出現「如果剩餘秒數小於…就…」這類規則時，抽成 query 或 script 再呼叫。
- 副作用以回傳 `WorkoutEffect` 表達，由 infrastructure 執行；script 自己不執行。

## 2. 新增一個功能的順序（由內而外）

1. 需要新名詞時，先補 `docs/glossary.md`。
2. `domain/` 加資料欄位；改到 `@JsonSerializable` 就重跑 `build_runner`，並確認舊資料讀得回來（新欄位給預設值）。
3. `application/` 寫 script / query，同時寫單元測試。
4. 需要外部能力時，先定義 port 或擴充既有 adapter，再於 `infrastructure/` 實作。
5. `presentation/providers.dart` 接線。
6. 畫面。
7. `flutter analyze` 與 `flutter test` 都通過；牽涉背景計時、音效、玻璃效果的改動再上實機確認（見 `CLAUDE.md`）。

不需要的步驟就跳過，不要為了湊齊而建空的層。

## 3. 重構與搬移

- **搬移既有邏輯時只搬位置**：不順便改回傳形狀、文案或呼叫順序。看到想修的另外處理。
- 動手前先確認有測試守住現況；沒有就先對**未改動**的程式碼補 characterization test 並跑綠（見 `docs/testing-strategy.md` §3）。
- 判準是「全綠且斷言零修改」。要改斷言才會過，代表行為真的變了，先停下來確認。
- 不要照目錄或檔名推論「這段有在用」，用 import / 呼叫關係驗證。

## 4. 給使用者看的文字

適用於 SnackBar、對話框、通知、按鈕，凡是使用者看得到的都算。

- 用繁體中文，用詞依 `docs/glossary.md`。
- **不出現內部名稱**（isolate、foreground service、plugin、類別名、preset id）。
- **不直接顯示例外字串**（`$e`）。依情況對到固定文案，說明發生什麼、使用者可以怎麼做；原始錯誤用 `debugPrint` 留給開發時看。
- 例外：`PresetScripts` 驗證丟出的 `ArgumentError.message` 本來就是寫給使用者的中文，可以直接顯示。
- 從操作角度寫，例如「計時照常進行，但通知列不會有控制鈕」，而不是「notification permission denied」。

> ⚠️ 既有違規尚未清理：`preset_list_screen.dart` 的「載入失敗 / 無法開始 / 儲存失敗：$e」，以及
> `preset_edit_screen.dart` 遇到非 `ArgumentError` 時的「儲存失敗」。新寫或修改的訊息一律遵守本節。

## 5. 文件維護

- **程式碼是最終事實來源**：兩者不符時改文件，除非使用者要求改程式碼。
- 寫進文件的事實要是這次真的讀過的程式碼，不要沿用舊文件的說法而不驗證。
- 描述現況的內容（`CLAUDE.md`、`.claude/rules/`、`docs/glossary.md`）跟著程式碼更新；
  `docs/architecture.md` 的**規則**不因現況落差而改寫，落差登記在該檔 §9。要改規則先問使用者。
- 一件事只寫在一個地方，其他地方用連結。優先改既有檔，不要新增重複文件。
- 新增、改名或移除文件時，同步更新 `CLAUDE.md` §0 的表格與指向它的連結。
