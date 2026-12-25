# 架構規範

> 本檔訂**規則與理由**：分層、依賴方向、該用什麼模式、不該做什麼。
> 這個 app 實際怎麼運作（計時、隔離區、主題、玻璃效果）在 `CLAUDE.md`；動手時的步驟在 `.claude/rules/development.md`。

採用 **DDD 分層 + Clean Architecture 的依賴方向**，領域邏輯以 **Transaction Script** 組織。
核心精神是關注點分離與依賴反轉：內層不知道外層的任何實作細節。

目標是單一 app 的可維護性與可測試性，不是套齊所有 DDD 戰術模式。§8 列出刻意不採用的部分。

---

## 1. 分層

```
presentation/  ──►  application/  ──►  domain/
                         ▲                ▲
infrastructure/  ────────┴────────────────┘
      （實作 port、執行 effect）

組裝點：main.dart、presentation/providers.dart
```

| 層 | 負責 | 不負責 | 可以 import |
|----|------|--------|-------------|
| `domain/` | 資料形狀、enum、不可變物件、`copyWith` / JSON | 規則、IO | Dart 標準庫、`json_annotation` |
| `application/` | 規則、狀態轉移、驗證、計算、port 定義 | 播音效、通知、儲存細節、Flutter | `domain/`、純 Dart 套件（如 `uuid`）|
| `infrastructure/` | port 實作、plugin 呼叫、isolate 通訊、執行 effect | 業務判斷 | `application/`、`domain/`、任何 plugin |
| `presentation/` | 畫面、手勢、導頁、UI 狀態 | 業務規則、直接呼叫 plugin 做業務操作 | 全部，但 infrastructure 的具體型別只在組裝點出現 |

**判斷分層有沒有守住**：`application/` 的測試要能只靠 `dart` 程式碼跑完，不需要 mock 任何 plugin。
做不到就代表有外部細節滲進來了。

---

## 2. 建模

### 2.1 Entity 與 Value Object

| | Entity | Value Object |
|---|--------|--------------|
| 身份 | 有唯一 ID，屬性相同也可能是不同物件 | 沒有 ID，值相同就是相同 |
| 生命週期 | 有建立、更新、刪除 | 依附在別的物件上 |
| 本專案 | `WorkoutPreset` | `Segment`、`IntervalBlock`、`SoundPack` |

- **一律不可變**：欄位 `final`、`const` 建構子，修改就是用 `copyWith` 產生新的。跨 isolate 傳遞與 UI 比對都依賴這一點。
- **不要給 Value Object 加 ID**：會產生「內容相同、ID 不同」的 bug。
- 需要用值比較的物件要同時覆寫 `==` 與 `hashCode`（見 `SoundPack`）。

### 2.2 減少自由度

系統的複雜度取決於**獨立**的狀態有幾個，不是欄位有幾個。

- **能推導的就不要存**：總秒數、進度、下一段都由 `segments` + `currentIndex` + `remainingSeconds` 算出來，放在 query，不存進 session。
- **收斂到單一形狀**：兩種模式在編譯時就攤平成同一種 `List<Segment>`，下游不必分支。
- 新增欄位前先問：它能不能從現有欄位算出來？它會不會和別的欄位互相矛盾？

### 2.3 Primitive obsession（適度處理）

同一個基本型別代表不同意義、容易傳錯，或同一段驗證散落多處時，才包成 Value Object 或 enum。
有限選項一律用 enum，不用字串。目前秒數都用 `int` 並以 `Seconds` 結尾命名，已經足夠清楚。

---

## 3. Script 與 Query

| 種類 | 形狀 | 範例 |
|------|------|------|
| **純 script** | 吃目前狀態，回傳下一個狀態（需要時加上 effect） | `tick()`、`skipSegment()` |
| **IO script** | 載入 → 計算 → 存回 → 回傳結果，只透過 port 碰外部 | `PresetScripts.create()` |
| **唯讀 query** | 吃狀態，回傳衍生值；不改狀態、不做 IO | `overallProgress()` |

- 一個使用者動作 = 一個 script，一眼看得出完整流程。
- 能寫成純函式就寫成純函式；IO 留在最外圈。
- **純函式可以互相組合**（`startWorkout` 呼叫 `compileWorkout`）。**IO script 不互相呼叫**，否則會重複載入 / 存回並形成隱式耦合；共用的計算抽成純函式。
- 讀取與寫入分開：為了顯示而算的東西放 query，不要混進會改狀態的 script。
- 時間、亂數、ID 這類不確定來源由外部傳入或注入，測試才能重現（`PresetScripts` 的 `uuid`）。

### 業務規則放哪

無狀態、只有一種實作的規則就是頂層純函式，直接呼叫，不建物件、不注入。
只有執行期真的要在多個可替換實作之間切換時，才抽介面注入。

---

## 4. 外部能力：port、adapter、plugin

先問：**script 需不需要這個能力？**

| 情況 | 做法 |
|------|------|
| script 需要（讀寫 preset） | 在 `application/` 定義 port，infrastructure 實作，script 只認 port |
| script 不需要，只是執行結果（播音效、更新通知） | script 回傳 `WorkoutEffect`，由 infrastructure 執行，不必建 port |
| 純粹是 plugin 的連線或設定細節 | 留在 adapter 內部，不建介面 |

port 的設計原則：

- **用這個 app 的語言描述**：`loadAll() → List<WorkoutPreset>`，不是 `getString(key) → String?`。
- **回傳 domain 型別**，不外漏 plugin 的型別或原始 JSON。
- **不要只為了測試建介面**：Dart 每個類別都有隱式介面，測試可以直接 `implements` 具體類別（見 `flow_test.dart` 的 `FakeWorkoutService`）。

### 防腐層檢查

plugin 改版、改名或換掉時，需要改的檔案是否**只落在 `infrastructure/`**？
若 script 或 widget 也要跟著改，就是外部模型已經滲進來了。

---

## 5. 錯誤

| 產生點 | 用什麼 | 誰處理 |
|--------|--------|--------|
| 使用者輸入不合法（`PresetScripts` 的驗證） | `ArgumentError`，message 是給使用者看的中文 | 畫面直接顯示 message |
| 不該發生的狀態（找不到 id、沒有任何段可播） | `StateError`，message 給開發者看 | 畫面顯示固定文案 |
| plugin / 平台失敗 | 在 infrastructure 接住：能降級就降級，不能就往外拋 | 畫面顯示固定文案 |

- 內層不知道錯誤會怎麼呈現；怎麼顯示由 presentation 決定（文案規則見 `.claude/rules/development.md` §4）。
- **非核心功能失敗不可以擋住計時**：shader 載不到就退回模糊、沒有通知權限照常開始。
- 吞掉例外時要在註解寫明為什麼可以忽略。

---

## 6. 並發與單一寫入者

本專案不做鎖，前提是每份狀態**只有一個寫入者**：

| 狀態 | 唯一寫入者 |
|------|-----------|
| 進行中的 `WorkoutSession` | service isolate 的 `WorkoutTaskHandler`；UI 只在開始 / 再做一次時交出初始 session，之後只送指令 |
| preset 清單 | 主 isolate，經 `PresetScripts`（首次啟動的 seed 除外） |

preset 是整份讀出、修改、整份寫回。若哪天出現第二個寫入者（雲端同步、桌面小工具），這個前提就不成立，
必須先處理並發再加功能。

---

## 7. 禁止事項

| ❌ | 💡 | 原因 |
|----|----|------|
| `domain/`、`application/` import Flutter 或 plugin | 定義 port，或回傳 effect | 失去純 Dart 可測試性 |
| script 直接播音效、更新通知、讀時鐘 | 回傳 effect；時間由外部餵入 | `tick` 必須是純函式 |
| widget 裡寫業務規則或重算進度 | 抽成 script / query | 規則會散落且測不到 |
| infrastructure 做業務判斷 | 交給 script，adapter 只負責執行 | 換 plugin 時規則會跟著消失 |
| UI 自己改 session 或另開 `Timer` 計時 | 送指令給 service，訂閱回傳的 session | 兩份事實來源會分歧 |
| 就地修改 model 或傳入的 `List` | `copyWith`、`[...list]` | 不可變是跨 isolate 與 UI 更新的前提 |
| 除了編譯與編輯畫面，其他地方依 `WorkoutMode` 分支 | 改 `compileWorkout` | 下游只認 `Segment` |
| repository 裡做驗證或業務判斷 | 放 script | repository 只負責存取 |

清單上顯示 preset 摘要（「8 組」或「3 個動作」）這類純文字差異，依 `WorkoutMode` 分支是可以的。

**常見反模式**

- **什麼都做的 script**：一個函式處理好幾種使用者動作。拆開。
- **跨層穿透**：畫面為了省事直接呼叫 plugin 或 SharedPreferences。
- **萬用工具檔**：`utils.dart` 收容各種無關函式。放回它所屬的主題。
- **預先抽象**：只有一個實作、也沒有第二個在計畫中，就先建介面、工廠或設定項。

---

## 8. 刻意不採用的 DDD 模式

這些在大型後端很有價值，但對這個 app 是額外成本。**不要主動引入**；出現右欄的訊號時，先提出來討論。

| 模式 | 為什麼不用 | 什麼時候重新考慮 |
|------|-----------|-----------------|
| 把行為放進 Entity（豐富領域模型） | 規則少且多半是狀態轉移，寫成純函式更好讀好測；session 還要能序列化跨 isolate。因此「model 只有資料」在這裡**不算**反模式 | 同一條不變量需要在很多 script 重複檢查 |
| Aggregate 與交易邊界 | 沒有資料庫交易，preset 之間也沒有關聯 | 出現必須一起保持一致的多個物件（如訓練計畫 + 歷史紀錄） |
| Domain Event / Event Bus | 反應都在同一條流程內，`WorkoutEffect` 已足夠 | 多個互不相識的功能要對同一件事反應 |
| Domain Service、Factory 目錄 | 頂層純函式就能表達 | 建構或計算需要協調多個來源 |
| 一個 use case 一個類別 | Dart 有頂層函式，包成類別只是樣板 | — |
| 各層之間的 DTO | 沒有對外 API，domain 型別已不可變 | 接上後端或匯入 / 匯出外部格式 |

---

## 9. 已知偏離

沿用現況，**勿擴散**；改到相關程式時不要順手重構。

- `presentation/theme/theme_provider.dart` 直接讀寫 `SharedPreferences`，沒有經過 port。目前只有一個字串設定。
- `presentation/theme/app_theme.dart` import `infrastructure/sound_pack.dart`，因為主題要綁定音效。`SoundPack` 是純資料，不含 plugin。
- `WorkoutTaskHandler._landingEffects`（`infrastructure/workout_service.dart`）決定手動跳段後要播哪個音效，屬於規則卻放在 infrastructure，因此沒有單元測試。
- `startWorkout` 在沒有任何段可播時丟的是 `ArgumentError`，message 是英文，不適合直接顯示給使用者。
