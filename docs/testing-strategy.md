# 測試策略

> 目的：讓規則能放心修改、重構不會悄悄改變行為。架構規則見 `docs/architecture.md`。

## 1. 執行

```bash
flutter test                                                # 全部
flutter test test/application                               # 只跑規則，最快
flutter test test/application/session_scripts_test.dart     # 單檔
flutter test --plain-name "counts down"                     # 依名稱
flutter analyze
```

送出改動前，`flutter test` 與 `flutter analyze` 都要跑過全套。

## 2. 分層

| 層 | 位置 | 怎麼測 |
|----|------|--------|
| application | `test/application/` | 純單元測試，不 mock plugin。規則都在這層，**覆蓋率應該最高** |
| presentation | `test/presentation/` | widget 測試走完整流程（啟動 app → 點擊 → 看結果），只在 plugin 邊界換 fake |
| infrastructure | 只有 `SoundPack` 的純對應有單元測試 | JSON 存取由流程測試順帶涵蓋；計時、通知、音效要上實機 |

**自動化測不到、必須上實機確認的**（步驟見 `CLAUDE.md`「Verifying on a device/emulator」）：

- 螢幕關閉或 app 在背景時的計時。
- 通知按鈕與音效。
- 玻璃折射：`flutter test` 沒有 Impeller，玻璃會退回模糊，測試通過不代表畫面正確。

## 3. 原則

| # | 規則 |
|---|------|
| 1 | **新規則附測試**。修 bug 先寫一個會重現的失敗測試，再修到通過 |
| 2 | **重構不改斷言**。要改斷言才會過，代表行為變了；改行為要另外做，不和搬移混在一起 |
| 3 | **搬移前先有 characterization test**：對著未改動的程式碼寫、跑綠，再動手。不要在同一步裡補測試又改實作，否則錄到的是改完後的行為 |
| 4 | **既有缺陷照現況固定**，在測試旁用註解標明是已知問題。修它是另一個改動 |
| 5 | **在最外層邊界換 fake**，讓 widget → provider → script 的真實路徑都被跑到。在中間層 mock，重構時會出現假失敗 |
| 6 | **測行為，不測實作**：斷言回傳的 session / effect 或畫面上的文字，不斷言內部呼叫了哪個函式 |
| 7 | **測試要抓得到錯**：新測試寫完後，暫時弄壞那條規則確認它會變紅，再改回來 |
| 8 | **跑不起來就照實說**。不要為了通過而改寬斷言或略過測試 |

## 4. Fake

- 以手寫 fake 為主，不用 mock 套件。現有的：
  - `InMemoryPresetRepository`（`preset_scripts_test.dart`）：記憶體版的 port 實作。
  - `FakeWorkoutService`（`flow_test.dart`）：拿掉 plugin，但套用**同一組** control script，所以行為不會和正式版分歧。
- `SharedPreferences` 用官方的 `setMockInitialValues`。
- 依賴經 `ProviderScope(overrides: ...)` 替換，不要在正式碼加測試專用的分支。
- 第二個測試檔也需要同一個 fake 時，搬到 `test/support/`，不要各寫一份。

## 5. 寫法

- 用小型建構函式產生測試資料（如 `simple(work: 30, sets: 3)`），只寫出和該測試有關的欄位。
- 邊界優先：最後一段、第一段、0 秒休息、只有一組、暫停中、已完成。
- 時間靠呼叫 `tick` 推進，不要用真實等待。
