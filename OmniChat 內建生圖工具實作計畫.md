# OmniChat 內建生圖工具實作計畫

> 版本：v1.5（草案；2026-12-14 第六輪 review：一致性修正，見 §28）
> 日期：2026-12-14
> 範圍：P0 主對話的本地 `generate_image` 工具（text-to-image ＋ 以 `images` 進行的 image-to-image／reference mode）；子代理逐 profile opt-in
> 依據：`OmniChat 專案開發與維護手冊.md` v1.34.0、現有 Images API／工具／圖片管線、OpenCode／Roo Code／Kelivo 的實作
> 狀態：只定計畫，尚未修改程式碼

---

## 0. 摘要

OmniChat 現在已經能把「image-output 聊天模型」路由到 OpenAI Images API，但這是**把目前聊天模型本身當成生圖模型**。它沒有一個獨立的「生圖模型」設定，也沒有讓文字 agent 呼叫本地生圖／改圖工具的能力。

v1.3 依第四輪回饋再做兩個核心簡化：

1. **工具開關放在 Add-ons → Built-in Tools。** 與 Write Todos、Ask User 同一層；預設開啟，關閉後工具不再廣告。**「沒有選 image model」不會關閉這個開關**——這時工具仍存在，呼叫時引導使用者選模型。
2. **不新增獨立的 `edit_image` 工具。** 改用單一 `generate_image` 工具，加上 optional `images`：
   - `images` 省略或空陣列 → text-to-image（`/images/generations`）。
   - `images` 有 1–4 個本地路徑 → image-to-image／edit（`/images/edits`；Agnes 走 generations＋`extra_body.image`）。
   這與 OpenCode、Roo Code／Zoo Code、Kelivo 的做法一致，也讓 Add-ons 只需要一個開關、工具清單少一個項目、prompt cache 更穩定。

v1.4 依第五輪回饋只改 UI 語意：`images` 非空不改卡片標題（一律 `Generate image`），result `mode` 改為 `text_to_image`／`image_to_image`。v1.5 只修文件一致性（§28），沒有新增功能。

其餘 v1.2 的決策保留：

- 沒有 image model 時，工具仍存在；呼叫回 `image_model_not_configured`＋`requires_user_action`，工具卡顯示 **Select model**；選好後可 Retry。
- 子代理預設不取得，profile 可 opt-in；read-only 不可用；ad-hoc 與 `spawn_subagent` 的 caller allowlist 不能升級。
- 生成圖與 image-to-image 結果都寫入 ledger，沿用既有圖片回送模型管線；模型可以「生成 → 檢視 → 以 `images` 再生成／修正 → 再檢視」。
- 每回合 4 張成功圖、8 次嘗試；不自動 retry；AI Team P0 不開放。

一句話：**一個常駐的 `generate_image` 工具、一個 Add-ons 開關、一個 Default Models 設定；沒有模型時引導選，不把功能藏起來；有來源圖時同一個工具就是 image-to-image／reference mode，但 UI 仍然叫 Generate image。**

---

## 1. 現況確認

### 1.1 已有的能力

| 能力 | 位置 | 現況 |
|---|---|---|
| 判斷 image-output 模型 | `lib/core/services/api/chat_api_service.dart` 的 `isOpenAIImageOutputModel` | 已有 |
| 是否走 Images API | 同檔 `shouldUseOpenAIImagesApi`、`useImagesApi` | 已有；per-model override，預設 true |
| 是否支援圖片編輯 | 同檔 `isOpenAIImageEditModel` | 已有；input＋output 都含 image 才算 |
| 非串流生圖 | 同檔 `_sendOpenAIImagesStream`、`_sendOpenAIImageGeneration` | 已有；`POST /images/generations` |
| 圖片編輯 | 同檔 `_sendOpenAIImageEdit`、`_sendAgnesImageEdit` | 已有；`POST /images/edits`（Agnes 走 generations＋`extra_body.image`）；**P0 會使用** |
| b64／URL 結果轉 Markdown | 同檔 `_openAIImagesResponseToMarkdown` | 已有；b64 存檔、URL 直接放 Markdown |
| 圖片落地 | 同檔 `_saveInlineImageToFile` | 存到 `AppDirectories.getImagesDirectory()`，檔名 `img_<microseconds>.<ext>` |
| 圖片預覽 extras | `ToolHandlerService._persistImagePreviewExtras` | 工具事件寫入 `imagePath`，UI 顯示縮圖 |
| 工具結果圖片送回模型 | `lib/core/services/api/tool_result_images.dart` 的 `ToolImagePolicy`／`ToolImagePlan` | 只接受 workspace、session outputs、MCP screenshot cache、`ToolImageAccessLedger` 內的精確路徑 |
| 模型是否真的收到圖 | `lib/core/services/api/tool_image_send_status.dart`、`tool_image_send_badge.dart` | 已有；卡片會顯示 settingOff／modelUnsupported／transportUnsupported／limitReached 等原因 |
| 工具 schema／分派 | `ToolHandlerService.buildToolDefinitions`、`buildToolCallHandler` | 已有；新工具需同時加入 schema、handler、`tool_presentation`、l10n |
| Add-ons 內建工具開關 | `lib/features/home/widgets/addons_menu.dart`、`SettingsProvider.isWorkspaceToolEnabled` | 已有；Write Todos／Ask User 共用 `workspace_tools_disabled_v1` |
| 預設模型卡 | `lib/features/model/pages/default_model_page.dart` | 已有 chat/title/summary/compress/translate/OCR/greeting/answer review，尚無 image model |
| 模型選擇器 | `lib/features/model/widgets/model_select_sheet.dart` 的 `showModelSelector` | 只支援 `limitProviderKey`，沒有 capability filter；模型清單在 `compute` 建立 |
| 子代理 profile | `lib/core/services/agent/subagent_profiles.dart` | 已有 `allowedTools`／`readOnly`／`scopedToolPrefixes`，尚無生圖 opt-in |
| 子代理圖片 marker | `subagent.dart` 的 `replaceSubagentImageMarkers` | 子代理的 `[image:…]` 會改成 inert `[image-ref: …]`，避免父層 transport 自動附圖 |

### 1.2 現在沒有的東西

- **沒有獨立 image model 設定**：`SettingsProvider` 沒有 `imageModelProvider`／`imageModelId`。
- **沒有本地生圖／改圖工具**：`BuiltInToolNames.imageGeneration` 是 OpenAI Responses 的 **provider-side built-in**，不是客戶端工具。
- **`illustrate` 不是生圖**：它是內建圖片搜尋 MCP，回傳 URL 並嵌入 Markdown，不能生成或編輯圖片。
- **沒有 image model 選擇器 filter**：目前只能按 provider 限制，不能只列 image-output／image-edit 模型。
- **沒有子代理生圖開關**：目前子代理只能透過 `allowedTools` 做白名單；沒有「預設關閉、profile 可開啟」的語意。
- **Add-ons 的 Built-in Tools 還沒有 image generation 列**：目前只有 Write Todos／Ask User，summary 是 `x/2`。

### 1.3 為什麼不能直接重用現在的行為

現在的使用者流程是：

```text
使用者選一個 image-output 模型
→ 這個模型同時是聊天模型
→ 每次送訊息都走 /images/generations
→ 回傳圖片，沒有文字 agent 的工具呼叫
```

這有三個限制：

1. 使用者不能「用便宜的 text model 對話，用另一個 image model 生圖／改圖」。
2. 文字模型不能自己決定何時生圖、如何根據結果再修圖。
3. image-output 模型通常不支援工具，無法與檔案、搜尋、shell 等工具協作。

### 1.4 現有「圖片送回模型」管線（第 4 點的基礎）

這一節是 v1.2 新增、v1.3 保留的，因為使用者問「模型看不到自己生的圖嗎？」答案是**做得到，而且管線已經存在**。

```text
工具 handler 寫檔成功
→ ToolImageAccessLedger.allow(path)          // exact-path 信任
→ tool result content 含 [image:<path>]
→ 下一輪 API 請求建立 ToolImagePolicy：
     workspaceRoot
     + session outputs / MCP screenshot cache
     + ToolImageAccessLedger.snapshot()
→ ToolImagePlan.build() 從 role:'tool' 訊息抽出 marker
→ ToolImageCodec.normalize() 解碼、校正 EXIF、縮放、重新編碼
→ 依 transport 放進：
     Claude       native tool_result image block
     Responses    native input_image
     OpenAI Chat  最後一個連續 tool group 之後的 synthetic user image
     Gemini 3+    native functionResponse image
→ ChatStreamChunk 帶回 ToolImageSendStatus
→ 工具卡以 ToolImageSendBadge 顯示「已附圖」或「未附圖的原因」
```

已確認的限制：

- 只有聊天模型的 `input` 含 `Modality.image` 才會送圖；否則狀態是 `modelUnsupported`。
- `sendToolImages` 關閉時不送圖；狀態是 `settingOff`。
- Gemini 2.x 目前沒有 tool-result image target（`isGemini3OrNewer` 才啟用）；狀態是 `transportUnsupported`。
- OpenAI Chat 只把**最後一個連續 tool group** 當 synthetic user image；較早的 tool group 只保留文字 marker。原生 transport 每請求最多 8 張，OpenAI Chat 最多 4 張；每個 tool message 最多 4 張。
- Ledger 是 process-local，重開 App 後清空；歷史訊息仍顯示 UI 預覽，但不會自動再把舊圖送給模型。這是刻意的信任邊界。

因此 P0 不需要新增 transport 或圖片協議；生圖／改圖工具只要正確寫入 ledger、產生 marker、寫入 `imagePath` extras，就能沿用這條管線。P0 要補的是**測試、狀態提示與模型-facing note**，讓模型知道自己到底有沒有看到圖。

### 1.5 Add-ons → Built-in Tools 的現況

`addons_menu.dart` 目前有三個 group：

```text
MCP Servers
Built-in Tools
  Write Todos         [switch]
  Ask User            [switch]
  summary: x/2
Advanced Features
  Subagents
  Self-Review
```

- 每個 built-in tool 的 kill switch 都存在 `SettingsProvider._workspaceToolsDisabled`（key `workspace_tools_disabled_v1`）。
- `isWorkspaceToolEnabled(name)` 預設 true；`setWorkspaceToolEnabled(name, false)` 會把 name 放進 disabled 清單。
- `buildPlanningToolDefinitions`／`buildDecisionToolDefinitions`／`buildSubagentToolDefinitions` 都直接用這個 predicate。
- 因此 `generate_image` 不需要新的 settings key；只要使用同一個 predicate，`Add-ons → Built-in Tools` 就能沿用現有模式。

### 1.6 工具設計的業界對照

| 產品 | 生成 vs 圖生圖 | 工具介面 |
|---|---|---|
| **OpenCode** | 同一個 `generate_image` | `prompt`＋optional `images`（可編輯或作為參考）＋optional `model`／`path`；文件明說「creates a new image from a prompt, or edits existing ones」 |
| **Roo Code／Zoo Code** | 同一個 `generate_image` | `prompt`、`path`、optional `image`；有 `image` 時走 image-to-image 路徑，沒有時走 text-to-image |
| **Kelivo** | 同一個 media creation composer／request | `MediaRequest` 有 optional `references`；`MediaCapabilities` 用 `usesReferenceImages`／`referenceLimits`／`formatsFor(editing:)` 區分能力，沒有獨立 edit tool |
| **Freebuff** | 公開文件沒有把生圖／改圖拆成兩個工具 | Buffy 的 image 能力是 artifact／雲端電腦流程的一部分；沒有可對照的公開 tool schema |

> 結論：**agent-facing 介面用「一個 generate_image＋optional images」是主流**；兩個工具不是不可能，但沒有足夠理由增加工具清單與模型選錯工具的風險。

---

## 2. 目標與非目標

### 2.1 P0 目標

- 使用者可在 Default Models 明確選擇一個 image generation model；**沒有選擇時不回退** chat/title/OCR model。
- **Add-ons → Built-in Tools 新增 `Image generation` 開關**，預設開啟，與 Write Todos／Ask User 同一層；summary 從 `x/2` 變成 `x/3`。
- 開關關閉時，`generate_image` 不廣告、handler 也拒絕 stale call。
- **開關開啟但沒有 image model 時，`generate_image` 仍然會被廣告**；呼叫時回 `image_model_not_configured`＋`requires_user_action: select_image_model`，工具卡顯示 Select model。
- 目前聊天模型支援 tools 時，可呼叫 `generate_image`：
  - `images` 省略或空 → 生成 1 張圖。
  - `images` 有 1–4 個合法本地路徑 → 以那些圖為來源生成 1 張圖（image-to-image／reference）。
- 來源可以是：
  - 本次 App session 內由 `generate_image` 產生的精確路徑（ledger）；
  - workspace 內的圖片；
  - 使用者在目前這則訊息附上的圖片（模型從 `[image:<path>]` 取得路徑，明確放進 `images`）。
- 一次工具呼叫只產生 1 張圖；每回合（每個 handler）最多 4 張成功圖、8 次嘗試。
- 圖片存到 app images 目錄，聊天中以既有圖片卡預覽；text-to-image 用 `gen_`，有來源圖的 image-to-image 用 `edit_`（內部檔名，代表使用了 `/images/edits`，不代表使用者一定是在「編輯」）。
- 若目前聊天模型支援圖像輸入且 `sendToolImages` 開啟，生成圖與 image-to-image 結果可在同一回合送回模型查看；模型可據此再呼叫 `generate_image({images:[path]})` 修正。
- 圖片路徑只透過 `ToolImageAccessLedger` 精確信任，不把整個 images 目錄加入允許根。
- **子代理預設不取得生圖工具**；使用者可在子代理 profile 開啟 `imageGenerationEnabled`，建立專職生圖的子代理。Read-only profile 不可使用；ad-hoc 子代理與 `spawn_subagent` 的 caller allowlist 不能自行升級。
- 子代理產生的圖片會回傳父層：`subagent_result.generated_images`、最多 4 個 `[image:path]` marker、spawn／delegate 卡片第一張縮圖。
- AI Team P0 不註冊生圖工具（成本歸屬與 proposer 沒有可靠預覽卡）。
- 不新增第三方依賴；使用現有 `package:image`、`http`、`dio`、`SsrfGuard`。
- 所有新 UI 字串同步加入 4 份 ARB。

### 2.2 非目標（P0 不做）

- **不新增獨立的 `edit_image` 工具**；edit 是 `generate_image` 的 `images` 模式。
- 不自動選擇 image model，也不依價格／能力排序。
- 不支援非 OpenAI-compatible images endpoint（Gemini／Claude 原生生圖先不納入）。
- 不把 provider-side `image_generation` built-in 當成本地工具。
- 不做多圖輸出（`n > 1`）、背景生成、佇列、排程。
- 不做 mask／inpainting（P1 再評估）；P0 只做 prompt-based image editing／reference-based generation。
- 不做自動 retry、自動改寫 prompt、自動重試安全政策錯誤。
- 不新增 image gallery／歷史管理頁；P0 只顯示在對話中。
- 不改現有「image-output 聊天模型直接走 Images API」的行為。
- 不讓 AI Team 使用生圖工具；P1 再設計成本歸屬與預覽卡。
- 不讓子代理取得任意本機圖片讀取權；`images` 來源仍受 §8.6 的 source policy 約束。

---

## 3. 使用者流程

### 3.1 第一次設定

```text
Settings
→ Default Models
→ Image generation model
→ 只列出 OpenAI-compatible、output 含 image、useImagesApi != false 的模型
→ 選擇 gpt-image-1（或使用者自己的相容模型）
→ 回到聊天

Add-ons
→ Built-in Tools
→ Image generation [on]     // 預設開啟；關閉才會隱藏工具
```

若沒有可選模型，Default Models 卡片顯示「No compatible image model」，並提示先到 Provider 設定加入模型。**這不會讓工具消失**；Add-ons 開關仍是 on，工具仍存在，使用時會引導回這個卡片。

### 3.2 主對話生圖（text-to-image）

```text
使用者：幫我畫一張貓在窗邊曬太陽的圖，正方形。

Assistant（text model，支援 tools）
→ 呼叫 generate_image({
     "prompt": "a cat napping by a sunny window, warm light, ...",
     "aspect_ratio": "1:1"
   })
   // images 省略 → text-to-image
→ 工具呼叫 image provider 的 /images/generations
→ 回傳 1 張圖，存到 app images（gen_ 前綴）
→ 工具結果：{"type":"image_generation","mode":"text_to_image","path":"...","mime":"image/png",...}
              [image:<absolute-path>]
→ UI 顯示圖片卡片
→ 若目前模型支援圖像輸入且 sendToolImages 開啟：
     同一回合的下一輪把圖片送給模型，模型可描述／檢查
   否則：
     模型只看到路徑與「已生成並顯示給使用者」，不得假裝看過圖片
→ Assistant 回覆使用者
```

### 3.3 沒有選擇生圖模型（v1.2 行為，v1.3 保留）

```text
Assistant（支援 tools）
→ 呼叫 generate_image({...})
→ Handler 發現 settings.imageModelKey == null
→ 回傳：
   {
     "type":"tool_error",
     "error":"image_model_not_configured",
     "message":"No image generation model is selected. Ask the user to choose one.",
     "tool":"generate_image",
     "requires_user_action":"select_image_model",
     "action":{"type":"select_image_model","filter":"image_generation"}
   }
→ 工具卡顯示「Generate image / Choose an image model」與 [Select model] 按鈕
→ 使用者點擊，開啟只列 image-output 模型的選擇器
→ 選好後寫入 image_model_v1
→ 卡片顯示已選模型與 [Retry]（呼叫既有 onRegenerate）
→ 模型以同一個 prompt 再試一次
```

要點：

- 工具**不會**因為沒有模型而從工具清單消失；只有 Add-ons 開關關閉才會消失。
- 不會自動挑模型、不會回退 chat/title/OCR model。
- 模型被明確告知「這是使用者要去選模型，不是你要自己想辦法」；它不應該偽造圖片或假裝成功。
- 選擇器可在同一個工具卡內完成，不必強迫使用者先離開聊天去 Settings；Settings 的卡片仍是主要設定入口。
- 若使用者按 Retry，會重新執行整個 assistant 回覆（既有 `onRegenerate`），因此會重新計費；不自動重試，避免選完模型就 silently 花錢。

### 3.4 圖生圖／參考圖（P0，同一個工具）

```text
使用者：把這張圖改成水彩風格，其他不要動。
（附上一張圖，訊息內容含 [image:C:/.../cat.png]）

Assistant
→ 呼叫 generate_image({
     "prompt": "repaint in watercolor style, keep composition and subject",
     "images": ["C:/.../cat.png"],
     "aspect_ratio": "auto"
   })
→ Handler 驗證來源（workspace／ledger／本回合附件）
→ images 非空 → 呼叫 image provider 的 /images/edits
   （Agnes 走 generations + extra_body.image）
→ 回傳 1 張圖，存到 app images（edit_ 前綴）
→ 工具結果含 mode:"image_to_image"、source_paths
→ 同一回合送回模型（若模型支援視覺）
→ 模型可再 generate_image({images:[image-to-image 結果的路徑]}) 修正
```

另一個常見流程：

```text
使用者：用這張角色圖，生成三視圖。
→ generate_image({
     "prompt": "character turnaround sheet, front/side/back views, ...",
     "images": ["C:/.../character.png"],
     "aspect_ratio": "16:9"
   })
→ 這是 reference-based generation，不是「只改幾筆」；同一個工具、同一個 endpoint。
```

要點：

- `images` 省略＝text-to-image；**不會自動拿目前附件當來源圖**，避免使用者只是附圖問問題卻被誤判成 image-to-image。
- 模型要用附件當來源圖時，從使用者訊息的 `[image:<path>]` 取得路徑，明確放進 `images`。這個路徑會在 `currentUserImagePaths` 內，source policy 會允許。
- `images` 可以是上一個 `generate_image` 結果的 `path`；生成圖已在 ledger 內。
- `aspect_ratio` 省略時：text-to-image 用全域 `imageAspectRatio`；有 `images` 時用 `auto`，盡量保留來源比例。
- 不接受 remote URL 作為 `images`；若 provider 回傳 URL，工具會先下載、驗證、存成本地檔，之後的 image-to-image 用本地路徑。

### 3.5 生成 → 檢視 → 修正 → 再生成（第 4 點）

```text
第 1 輪：generate_image（images 省略）
→ 圖片寫檔＋ledger
→ tool result 含 [image:path]

第 2 輪（同一回合，agent loop 自動繼續）：
→ ToolImagePlan 把圖片送進模型（若模型有 vision）
→ 模型真的看到圖，發現「貓的尾巴太長、背景有雜物」
→ 呼叫 generate_image({
     "prompt": "shorten the tail, remove the clutter behind the cat",
     "images": ["<第 1 輪的 path>"],
     "aspect_ratio": "auto"
   })

第 3 輪：
→ image-to-image 結果寫檔＋ledger
→ 模型看到新圖，確認或再修一次
```

若模型沒有 vision：

```text
→ 工具結果仍含 path 與 note：
   "You did not receive the image. Do not claim visual details."
→ 工具卡顯示「Model cannot receive images」badge
→ 模型只能根據 prompt 描述，不得假裝看過圖
```

### 3.6 子代理生圖（v1.2 行為，v1.3 保留）

```text
Settings → 子代理設定檔 → 建立／編輯 profile
→ Tools: All tools / Only selected tools / No tools
→ [x] Image generation
   使用 Default Models 選的生圖模型；子代理自己的 chat model 可以是便宜的 text model
→ 儲存

使用者：@imagegen 畫三張不同風格的咖啡店 Logo，存到 workspace
→ 主模型以該 profile 啟動子代理
→ 子代理呼叫 generate_image ×3（受自己的每回合 4/8 預算限制）
→ 子代理把圖片存到 app images，必要時用 file_write 複製到 workspace
→ subagent_result 含 generated_images 與 [image:path] markers
→ 父層 spawn／delegate 卡片顯示第一張縮圖與張數
→ 父層模型若支援 vision，也能看到這些圖並繼續以來源圖修正
```

預設與邊界：

- 所有 built-in profile（general／explore／reviewer／researcher／coder／browser_use）預設 `imageGenerationEnabled = false`。
- Ad-hoc 子代理（沒有 profile）預設也不取得；`spawn_subagent` 的 `allowed_tools` 只能縮小，不能開啟。
- Read-only profile 即使開啟開關也不能用：生圖／改圖會寫入 app images，歸類為 write tool。
- 子代理不能再 `spawn_subagent`（既有排除），所以不會有遞迴生圖。
- AI Team P0 不註冊這個工具。

### 3.7 Add-ons 開關關閉時

```text
Add-ons → Built-in Tools → Image generation [off]
→ buildToolDefinitions 不加入 generate_image
→ 模型看不到這個工具
→ 即使 stale／hallucinated call 進來，handler 也回 tool_not_allowed
→ Default Models 的 image model 設定仍保留
→ 要重新啟用，回到 Add-ons 打開開關
```

這是「使用者主動關閉」與「使用者還沒選模型」的關鍵差別：

- **沒選模型**：工具存在，呼叫時引導選模型。
- **Add-ons 關閉**：工具不存在，模型不應該嘗試；這是使用者的明確選擇。

### 3.8 生成／image-to-image 失敗

```text
→ 工具回傳結構化錯誤（不拋出例外中斷整個回合）
→ 模型可選擇：
   - 向使用者說明錯誤
   - 修改 prompt／images 後再試一次（仍受 8 次嘗試上限）
   - 不再重試
```

P0 不在工具內自動 retry。這可避免重複計費，也讓 agent 自己決定是否值得重試。

### 3.9 使用者按 Stop

```text
Stop
→ 關閉進行中的生圖／改圖 HTTP client
→ 工具回傳 cancelled
→ 已寫入的暫存檔刪除
→ 已成功寫入的圖片保留（若有）
```

---

## 4. 架構決策

| 編號 | 決策 | 理由 |
|---|---|---|
| ADR-1 | Image model 是獨立設定，不回退 | 生圖模型與聊天模型職責不同；回退會造成意外費用與錯誤模型 |
| ADR-2 | 用本地工具，不用 provider built-in | built-in 只在特定 provider／API 有效，且不能使用獨立 image model |
| ADR-3 | 重用 `ChatApiService` 的 Images API 路徑 | 既有認證、base URL、size 映射、Agnes 相容、錯誤格式都已驗證 |
| ADR-4 | 圖片存既有 `images/`，但只信任精確檔案路徑 | 備份、storage 統計、既有預覽都相容；不把整個 images 目錄開放給工具輸出 |
| ADR-5 | 每回合 4 張成功圖、8 次嘗試；不在工具內 retry | 控制成本；失敗也計入嘗試，避免無限重試 |
| ADR-6 | **Add-ons 開關開啟但沒有 image model 時仍廣告工具**，呼叫時回 `requires_user_action` 並由工具卡引導選模型 | 符合 Kelivo 式「入口常駐」；使用者不必先知道要去 Settings 才能發現功能；同時避免自動選模型 |
| ADR-7 | 生成圖用 `[image:path]` ＋ ledger 送回模型 | 沿用既有 `ToolImagePolicy`，不新增傳輸格式 |
| ADR-8 | **單一 `generate_image` 工具＋optional `images`**；`images` 空＝text-to-image，非空＝image-to-image／reference | OpenCode、Roo／Zoo Code、Kelivo 都是同一個入口；少一個工具、少一個開關、模型不用猜哪個工具 |
| ADR-9 | **`images` 來源只接受 workspace、ledger exact path、目前訊息附件** | 不把整個 `images/` 或任意本機路徑開放給模型；與既有 tool image 信任邊界一致 |
| ADR-10 | **子代理預設不取得，profile 可 opt-in**；read-only 永遠不可用 | 保留「專職生圖子代理」的使用者情境，同時維持最小暴露面與成本控制 |
| ADR-11 | 不在工具內改寫 prompt 或自動加料 | 保留 agent／使用者的原意；避免模型偷偷改變需求 |
| ADR-12 | 不新增依賴，使用現有 `package:image` 驗證與讀尺寸 | 降低維護成本與授權風險 |
| ADR-13 | AI Team P0 不註冊 | proposer 的 `messageId` 是 null，沒有可靠預覽卡；成本歸屬也不清楚 |
| ADR-14 | **模型看圖沿用既有管線，不新增 transport** | `ToolImagePlan` 已支援 Claude／Responses／OpenAI Chat／Gemini 3+；P0 只需正確寫 ledger、marker、status 與測試 |
| ADR-15 | **選模型 filter 用可序列化的 allowedModelKeys**，不用 closure | `model_select_sheet` 的模型清單在背景 `compute` 建立，closure 不能跨 isolate |
| ADR-16 | **Add-ons → Built-in Tools 是使用者的 kill switch，預設開啟**；與「沒選模型」分開 | 使用者要能主動關閉；但沒選模型不應該讓功能消失，否則不可發現 |
| ADR-17 | **不在 `images` 省略時自動使用附件** | 避免「附圖問問題」被誤判成 edit；模型必須明確把 `[image:path]` 放進 `images` |

### 4.1 與現有 image-output 聊天模型的關係

- 若目前聊天模型本身是 image-output，且 `shouldUseOpenAIImagesApi(...) == true`：**不註冊** `generate_image`，避免「模型直接生圖」與「工具生圖」同時發生。
- 若目前聊天模型是 image-output，但 `useImagesApi == false`，且支援 tools：可以使用工具；這種模型多半是混合模型，P0 允許。
- 若目前聊天模型不支援 tools：不註冊工具。
- 這條規則只影響「廣告工具」；handler 仍會在執行時重新驗證，避免 stale tool call。

### 4.2 與現有 `illustrate` 的關係

- `illustrate` 是圖片**搜尋**，不是生圖或改圖。
- 工具名稱、描述與 UI 必須明確區分：
  - `illustrate`：找現成圖片。
  - `generate_image`：產生新圖片；有 `images` 時以來源圖生成（image-to-image／reference）。
- 不在 `generate_image` 內呼叫 `illustrate`，也不把搜尋結果當成生成結果。

### 4.3 與子代理的關係

- 子代理預設不取得這個工具；profile 的 `imageGenerationEnabled` 是唯一 opt-in 入口。
- 子代理使用的 image model 是**全域 Default Models 的選擇**，不是子代理自己的 chat model。子代理的 chat model 只負責理解任務、寫 prompt、呼叫工具。
- 子代理產生的圖片會回傳父層（`generated_images`＋markers），但子代理不能讀取父層未授權的任意圖片。
- `spawn_subagent` 的 caller allowlist 只能縮小工具集，不能開啟 profile 沒開的生圖權限。

### 4.4 與 AI Team 的關係

- P0 在 `chat_actions._executeAiTeamGeneration` 過濾 `ctx.toolDefs`，不把 `generate_image` 傳給 proposer／aggregator。
- Handler 傳 `allowImageGeneration: false`，擋 stale／hallucinated call。
- P1 再評估：proposer 的圖片要掛在哪個 message、成本如何歸屬、aggregator 是否要看到圖。

### 4.5 為什麼不是兩個工具（v1.3 的核心決策）

| 比較 | 單一 `generate_image`＋`images` | 獨立 `generate_image`＋`edit_image` |
|---|---|---|
| 工具清單 | 少一個 | 多一個 |
| 開關 | Add-ons 一列 | 一列或兩列；summary 更複雜 |
| 模型選擇 | 先用同一個工具，出錯再引導 | 模型可能選錯工具；兩個描述要互相排除 |
| 能力 gating | `images` 非空時才檢查 edit 能力 | 兩個工具各自檢查 |
| Prompt cache | 工具列表較穩定 | 多一個 schema，變動時 cache 更易失效 |
| 業界對照 | OpenCode／Roo／Kelivo | 較少見（多見於把 generate/edit 當兩個明確能力的產品） |

**決策：單一工具。** 若未來發現模型經常把「附圖問問題」誤判成 edit，或 edit 需要完全不同的 approval／成本策略，再拆成兩個工具；P0 不先付這個複雜度。

---

## 5. Settings 設計

### 5.1 狀態與 key

在 `lib/core/providers/settings_provider.dart` 新增，模式完全照 `titleModel`／`ocrModel`：

```dart
static const String _imageModelKey = 'image_model_v1';

String? _imageModelProvider;
String? _imageModelId;

String? get imageModelProvider => _imageModelProvider;
String? get imageModelId => _imageModelId;
String? get imageModelKey =>
    (_imageModelProvider != null && _imageModelId != null)
        ? '${_imageModelProvider!}::${_imageModelId!}'
        : null;

Future<void> setImageModel(String providerKey, String modelId) async {
  _imageModelProvider = providerKey;
  _imageModelId = modelId;
  notifyListeners();
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_imageModelKey, '$providerKey::$modelId');
}

Future<void> resetImageModel() async {
  _imageModelProvider = null;
  _imageModelId = null;
  notifyListeners();
  final prefs = await SharedPreferences.getInstance();
  await prefs.remove(_imageModelKey);
}
```

### 5.2 載入

在 `SettingsProvider` 載入 title/OCR 模型的位置（約 `prefs.getString(_ocrModelKey)` 附近）加入：

```dart
final imageSel = prefs.getString(_imageModelKey);
if (imageSel != null) {
  final parts = imageSel.split('::');
  if (parts.length >= 2) {
    _imageModelProvider = parts[0];
    _imageModelId = parts.sublist(1).join('::');
  }
}
```

### 5.3 清理

以下三個位置都要加 image model，否則刪 provider／model 後會留下無效選擇：

1. `clearSelectionsForProvider(String providerKey)`
2. `clearSelectionsForModel(String providerKey, String modelId)`
3. `removeProviderConfig(String key)`（刪除 provider 的另一條路徑；目前沒有 `clearSelectionsForProviderKey`）

邏輯：

```dart
if (_imageModelProvider == providerKey) {
  _imageModelProvider = null;
  _imageModelId = null;
  await prefs.remove(_imageModelKey);
  changed = true;
}
```

以及 model 版本：

```dart
if (_imageModelProvider == providerKey && _imageModelId == modelId) {
  _imageModelProvider = null;
  _imageModelId = null;
  await prefs.remove(_imageModelKey);
  changed = true;
}
```

### 5.4 `copyWith`

在 `SettingsProvider.copyWith` 的 title/OCR 欄位旁加入：

```dart
copy._imageModelProvider = _imageModelProvider;
copy._imageModelId = _imageModelId;
```

### 5.5 可選模型判定

新增共用 helper，不要讓 UI、schema gating、handler 各寫一份判斷：

```dart
// 生圖：output 含 image 且會走 OpenAI Images API。
static bool isToolImageModel(ProviderConfig config, String modelId) {
  return ChatApiService.shouldUseOpenAIImagesApi(config, modelId);
}

// 有 images 時：input + output 都含 image，且會走 OpenAI Images API。
static bool isToolImageEditModel(ProviderConfig config, String modelId) {
  return ChatApiService.isOpenAIImageEditModel(config, modelId) &&
      ChatApiService.shouldUseOpenAIImagesApi(config, modelId);
}
```

規則：

- `output` 必須含 `Modality.image`。
- 必須是 OpenAI-compatible images API（`shouldUseOpenAIImagesApi` 內含 `isOpenAIImageOutputModel` 的 provider kind 判斷）。
- `useImagesApi != false`；注意它不是 `ProviderConfig` 的欄位，而是 `modelOverrides[modelId]['useImagesApi']`，只能透過 `shouldUseOpenAIImagesApi` 讀。
- 模型未被 disabled／hidden（由現有模型清單處理）。
- 有 `images` 時另外要求 `input` 含 image；text-to-image-only 模型（dall-e-3、sensenova-u1-fast 等）會回 `image_to_image_not_supported`。

### 5.6 沒有 fallback，但工具不關閉

Image model 卡片**不提供 fallback**：

- 未選擇：顯示「Not set — choose a model when needed」。
- 不顯示「Use current model」。
- 不自動使用 title／summary／OCR／chat model。
- 選擇的 provider 被刪除：卡片顯示「Unavailable」，使用者需重選；`SettingsProvider` 清理後自然回到未設定。
- **工具仍然存在**（只要 Add-ons 開關是 on）；呼叫時回 `image_model_not_configured`，由工具卡引導選模型（§3.3、§11.4）。

`_ModelCard` 目前把 `modelProvider == null || modelId == null` 當成 fallback，顯示「Use current model」。需要加一個 optional `emptyLabel`：

```dart
final String effectiveEmptyLabel =
    emptyLabel ?? l10n.defaultModelPageUseCurrentModel;
if (usingFallback) {
  modelDisplay = effectiveEmptyLabel;
}
```

Image card 傳入 `emptyLabel: l10n.defaultModelPageImageModelNone`，且不傳 `fallbackProvider`／`fallbackModelId`。

### 5.7 子代理 profile 的新欄位

在 `SubagentProfile` 新增：

```dart
/// Opt-in: this profile may call `generate_image`.
/// Defaults to false for every built-in and every stored profile that
/// predates this field.
final bool imageGenerationEnabled;
```

`toJson()` 只在 true 時寫 `imageGenerationEnabled: true`；`tryFromJson()` 讀 `map['imageGenerationEnabled'] == true`；`copyWith()` 保留。`mergeWithBuiltIns()` 讓 stored profile 的同 id 設定覆蓋 built-in 預設。

`permits()` 新增：

```dart
if (subagentImageToolNames.contains(toolName) && !imageGenerationEnabled) {
  return false;
}
```

`subagentImageToolNames` 定義在 `subagent_profiles.dart`（純 Dart）：

```dart
const Set<String> subagentImageToolNames = <String>{
  'generate_image',
};
```

同時把 `generate_image` 加入 `subagentWriteToolNames`，讓 read-only profile 永遠不能使用（即使 opt-in）。

### 5.8 Add-ons 的 kill switch（不新增 key）

- 使用既有的 `workspace_tools_disabled_v1` 清單；`generate_image` 與 `write_todos`／`ask_user`／`spawn_subagent` 共用同一個 predicate。
- `isWorkspaceToolEnabled('generate_image')` 預設 true。
- `setWorkspaceToolEnabled('generate_image', false)` 會關閉；true 會移除。
- 不新增 `image_generation_enabled_v1`，避免兩套開關互相打架。
- **`image_model_v1` 與這個 kill switch 是兩個獨立維度**：
  - kill switch 關閉 → 工具不存在，不管有沒有 image model。
  - kill switch 開啟、image model 未選 → 工具存在，呼叫時引導選模型。
  - kill switch 開啟、image model 已選 → 正常生成／image-to-image。

---

## 6. UI 設計

### 6.1 Default Models 卡片位置

放在 **Chat Model 之後**，理由：

- 它是使用者最常設定的第二個「主要模型」。
- 與 OCR／summary 等文字處理卡片分開，避免被當成 OCR 類型功能。
- 圖示使用 `Lucide.Image`（已存在），標題「Image generation model」。

### 6.2 卡片內容

```text
Image generation model
Used by the generate_image tool. Only OpenAI-compatible image-output models.
Editing requires a model whose input and output both support images.
[ icon ] gpt-image-1                         [reset]
```

未設定：

```text
Image generation model
Used by the generate_image tool. Only OpenAI-compatible image-output models.
[ ? ] Not set — choose a model when needed
```

無相容模型：

```text
No compatible image model. Add an OpenAI-compatible image model in Provider settings.
```

已選模型不支援來源圖（但支援生成）：

```text
Selected model can generate images but cannot edit them. Choose another model to use image-to-image.
```

### 6.3 模型選擇器 filter（可序列化）

目前 `showModelSelector` 只有 `limitProviderKey`，而且模型清單在 `compute` 的背景 isolate 建立（`_processModelsInBackground`）。因此**不能**傳 `bool Function(ProviderConfig, String)` closure，否則跨 isolate 會失敗。改成可序列化的 filter descriptor：

```dart
enum ModelSelectFilter { imageGeneration, imageEdit }

Future<ModelSelection?> showModelSelector(
  BuildContext context, {
  String? limitProviderKey,
  ModelSelectFilter? filter,
}) async { ... }
```

主 isolate 先算出允許的 model key 集合，再傳進背景 isolate：

```dart
Set<String> _allowedModelKeysFor(
  SettingsProvider settings,
  ModelSelectFilter filter,
) {
  final allowed = <String>{};
  for (final entry in settings.providerConfigs.entries) {
    final cfg = entry.value;
    if (!cfg.enabled) continue;
    for (final modelId in cfg.enabledModels) {
      final ok = switch (filter) {
        ModelSelectFilter.imageGeneration =>
          ChatApiService.isToolImageModel(cfg, modelId),
        ModelSelectFilter.imageEdit =>
          ChatApiService.isToolImageEditModel(cfg, modelId),
      };
      if (ok) allowed.add('${entry.key}::$modelId');
    }
  }
  return allowed;
}
```

把 `allowedModelKeys` 放進 `_ModelProcessingData`；`_processModelsInBackground` 建立 `_ModelItem` 時：

```dart
if (data.allowedModelKeys != null &&
    !data.allowedModelKeys!.contains('$key::$mid')) {
  continue;
}
```

注意：

- Filter 必須同時套用在「favorites」與一般 provider 群組，避免我的最愛仍列出 text model。
- 若 filter 後為空，顯示 image-specific 空狀態（`No compatible image model...`），不要顯示全部模型。
- `limitProviderKey` 與 `filter` 可同時使用；兩者為 AND。
- 桌面 dialog 與行動 bottom sheet 都要接收同一個 `allowedModelKeys`；不要在 UI 層再過濾一次（避免兩個來源不一致）。
- 若 `Image generation model` 卡片與工具卡都開啟選擇器，兩者使用同一個 filter enum，不要各寫一份 capability 判斷。

### 6.4 無效選擇的提示

若 `imageModelKey != null` 但 helper 回傳 false（例如使用者之後把 `useImagesApi` 關掉），卡片顯示：

```text
Selected model is not available for image generation. Choose another model.
```

不要去改寫使用者的設定；讓 handler 回 `image_model_unavailable`，由使用者修正。工具卡也會提供同樣的選模型 CTA。

### 6.5 Add-ons → Built-in Tools：`Image generation` 開關（v1.3 新增）

位置：`lib/features/home/widgets/addons_menu.dart` 的 `Built-in Tools` group，排在 Ask User 之後、Advanced Features 之前。

```text
Built-in Tools                        1/3
  [ ] Write Todos
  [ ] Ask User
  [x] Image generation
      Generate images, or use source images as references.
```

實作：

```dart
final imageGenerationOn =
    settings.isWorkspaceToolEnabled(GenerateImageTool.name);

final builtInOnCount =
    (writeTodosOn ? 1 : 0) +
    (askUserOn ? 1 : 0) +
    (imageGenerationOn ? 1 : 0);

// group summary: '$builtInOnCount/3'
```

新增 `_MenuRow`：

```dart
_MenuRow(
  leading: Icon(
    Lucide.Image,
    size: 16,
    color: imageGenerationOn ? cs.primary : cs.onSurface.withOpacity(0.45),
  ),
  title: l10n.builtInToolGenerateImageName,
  subtitle: l10n.addonsGenerateImageSubtitle,
  detail: settings.imageModelKey == null
      ? Text(
          l10n.addonsGenerateImageNoModel,
          style: TextStyle(fontSize: 11, color: cs.error),
        )
      : null,
  onTap: () => _setGenerateImage(!imageGenerationOn),
  trailing: IosSwitch(
    value: imageGenerationOn,
    width: 38,
    height: 22,
    hitTestSize: 44,
    onChanged: _setGenerateImage,
  ),
)
```

`_setGenerateImage`：

```dart
Future<void> _setGenerateImage(bool v) {
  return context.read<SettingsProvider>().setWorkspaceToolEnabled(
    GenerateImageTool.name,
    v,
  );
}
```

行為：

- 預設 on；使用者關閉後，`buildToolDefinitions` 不廣告 `generate_image`，handler 也拒絕 stale call。
- 若 on 但 `imageModelKey == null`，row 顯示紅色小字「No model」；使用者仍可點開 Settings 設定，或直接在聊天工具卡選模型。
- **row 不因沒有 image model 而 disabled**；它只控制工具是否可用，不控制模型設定。
- 這個開關是全域的（與 Write Todos／Ask User 一樣），不是 per-assistant。
- summary 從 `x/2` 改成 `x/3`；Add-ons 菜單的 `Advanced Features` 不變。
- `Built-in Tools` 的 group 仍然預設展開。
- 若使用者把開關關掉，Default Models 的 image model 設定保留；重新打開即可使用。

l10n：

| Key | en |
|---|---|
| `builtInToolGenerateImageName` | `Image generation` |
| `addonsGenerateImageSubtitle` | `Generate images, or use source images as references.` |
| `addonsGenerateImageNoModel` | `No model` |

（4 份 ARB 同步。）

### 6.6 工具卡的 Select model CTA

詳見 §11.4。這一張卡只在 `generate_image` 回傳 `requires_user_action: select_image_model` 時出現；它與 Add-ons 開關無關：

- Add-ons off → 工具不會被呼叫，不會有卡。
- Add-ons on、沒有 model → 呼叫後顯示 Select model。
- Add-ons on、有 model 但不能 edit（`images` 非空）→ 顯示 Select model，filter 改成 `imageEdit`。

---

## 7. 工具定義

### 7.1 名稱與檔案

- 名稱：`generate_image`（唯一工具；不再有 `edit_image`）
- Definition builder：`lib/core/services/tools/generate_image_tool.dart`
- 共用執行／預算：
  - `lib/core/services/tools/image_tool_budget.dart`
- 來源政策：
  - `lib/core/services/tools/image_tool_source_policy.dart`
- Handler 入口：`ToolHandlerService.buildToolCallHandler` 的 dispatch
- Schema 註冊：`ToolHandlerService.buildToolDefinitions`
- UI 名稱／圖示：`lib/features/chat/tools/tool_presentation.dart`

### 7.2 JSON Schema

```dart
static Map<String, dynamic> definition() => <String, dynamic>{
  'type': 'function',
  'function': <String, dynamic>{
    'name': 'generate_image',
    'description':
        'Generate exactly one image from a text prompt, or use existing '
        'images as references or image-to-image sources. The image is '
        'saved and shown to the user. Omit images for text-to-image. '
        'Provide 1-4 local image paths in images to use them as '
        'references or as the basis for a new image. Paths must come from '
        'a previous generate_image '
        'result, a workspace file, or the [image:<path>] marker in the '
        'current user message; remote URLs are rejected. One output image '
        'per call; do not loop on the same prompt. If the tool returns '
        'image_model_not_configured, stop and tell the user to choose an '
        'image model; the app shows a Select model card. If it returns '
        'image_to_image_not_supported, tell the user to choose a model that '
        'accepts source images. Do not claim to see visual details unless '
        'the image was actually provided back to you.',
    'parameters': <String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{
        'prompt': <String, dynamic>{
          'type': 'string',
          'minLength': 1,
          'maxLength': 4000,
          'description':
              'Detailed image prompt. Preserve the user intent; include '
              'subject, style, composition, lighting, and text only when '
              'the user asked for it. For image-to-image, describe the '
              'desired result; do not assume the source must be preserved.',
        },
        'images': <String, dynamic>{
          'type': 'array',
          'maxItems': 4,
          'items': <String, dynamic>{'type': 'string'},
          'description':
              'Optional local paths of source images to edit or use as '
              'references. Omit or leave empty for text-to-image. Copy '
              'the [image:<path>] marker from the user message when the '
              'user wants to edit an attached image. Do not pass remote '
              'URLs.',
        },
        'aspect_ratio': <String, dynamic>{
          'type': 'string',
          'enum': <String>[
            'auto',
            '1:1',
            '3:4',
            '4:3',
            '2:3',
            '3:2',
            '16:9',
            '9:16',
          ],
          'description':
              'Optional aspect ratio. Omit to use the app image ratio '
              'setting (text-to-image) or preserve the source ratio '
              '(images provided). Use "auto" when the provider should '
              'decide.',
        },
      },
      'required': <String>['prompt'],
      'additionalProperties': false,
    },
  },
};
```

要點：

- `images` 是 optional；空陣列等於省略。
- `images` 有值時，`aspect_ratio` 省略的預設是 `auto`（保留來源比例）；text-to-image 才用 `settings.imageAspectRatio`。
- 不接受 `image` 單數參數；統一用 `images` 陣列，避免兩套 schema。若模型誤用 `image`，handler 回 `invalid_arguments` 並提示使用 `images`。
- 不支援 `mask`；P0 不要偷塞未宣告欄位。

### 7.3 註冊條件（v1.3）

在 `buildToolDefinitions` 內，於 search／web fetch 之後加入：

```dart
if (supportsTools &&
    GenerateImageTool.shouldAdvertise(
      settings: settings,
      chatProviderKey: providerKey,
      chatModelId: modelId,
    )) {
  toolDefs.add(GenerateImageTool.definition());
}
```

`shouldAdvertise` **不檢查 image model 是否已選**；它只檢查：

1. Add-ons kill switch（只在 helper 內檢查；呼叫端不要重複檢查，單一來源）。
2. 聊天 provider config 可讀。
3. 目前聊天模型不是「直接走 Images API」的 image-output 模型。

```dart
static bool shouldAdvertise({
  required SettingsProvider settings,
  required String chatProviderKey,
  required String chatModelId,
}) {
  if (!settings.isWorkspaceToolEnabled(GenerateImageTool.name)) return false;

  final ProviderConfig chatCfg;
  try {
    chatCfg = settings.getProviderConfig(chatProviderKey);
  } catch (_) {
    return false; // fail closed: unknown chat provider
  }
  if (ChatApiService.shouldUseOpenAIImagesApi(chatCfg, chatModelId)) {
    return false;
  }
  return true;
}
```

注意：

- `supportsTools` 由呼叫端傳入；不要只靠 `isToolModel` 在 handler 內重算。
- 不在 `shouldAdvertise` 內做 async 工作；`ModelRegistry`／provider config 都是同步可讀。
- 若聊天 provider config 讀不到，fail closed（不廣告）。**但 image model 沒選不是 fail closed 的理由**；這時要廣告，讓使用者能從工具卡發現並選模型。
- Add-ons 關閉才是「工具不存在」的理由；不要把兩者混在一起。

### 7.4 子代理（v1.3）

#### 7.4.1 預設關閉

在 `subagent_profiles.dart`：

```dart
const Set<String> subagentImageToolNames = <String>{
  'generate_image',
};
```

`SubagentProfile.imageGenerationEnabled` 預設 `false`。`permits()`：

```dart
if (subagentImageToolNames.contains(toolName) && !imageGenerationEnabled) {
  return false;
}
if (readOnly && subagentWriteToolNames.contains(toolName)) return false;
```

`subagentChildTools()` 對沒有 profile 的 ad-hoc 子代理也要預設關閉：

```dart
if (profile == null && subagentImageToolNames.contains(name)) continue;
```

Handler 的 defense-in-depth：

```dart
if (subagentContext != null &&
    subagentContext.depth > 0 &&
    name == GenerateImageTool.name &&
    !(subagentContext.profile?.imageGenerationEnabled ?? false)) {
  return jsonEncode(<String, dynamic>{
    'type': 'tool_error',
    'error': 'tool_not_allowed',
    'message': 'This subagent does not have image generation enabled.',
    'tool': name,
  });
}
```

這段要在既有的 `subagentExcludedToolNames` 檢查之後、profile `permits` 檢查之前或之中執行；不要只靠廣告清單。這樣 stale／hallucinated call 也會被擋。

#### 7.4.2 Profile 編輯器

在 `lib/features/settings/pages/subagent_profiles_page.dart` 的 Allowed tools 區塊加入：

```text
[ ] Image generation
    Let this profile call generate_image. Uses the model in Settings >
    Default Models. Read-only profiles cannot use it.
```

行為：

- `imageGenerationEnabled` 與 `_toolAccessMode` 獨立：
  - `All tools`：開啟後 `permits()` 放行 `generate_image`。
  - `Only selected tools`：開啟時把 `generate_image` 加入 `_allowedTools`；關閉時移除。`_selectableTools` 不必列出這個名稱，避免使用者看到重複的 checkbox。
  - `No tools`：開關 disabled；`imageGenerationEnabled` 強制 false。
  - `Read-only`：開關 disabled；說明「Read-only profiles cannot write generated images.」
- 若 `settings.imageModelKey == null`，顯示一行提示：「No image model selected. Choose one in Default Models before using this profile.」**不要阻止儲存**，因為使用者可能先設定 profile 再選模型。
- `toJson()` 只在 true 時寫欄位；舊 profile 載入後預設 false。

#### 7.4.3 `spawn_subagent` 的權限

- `spawn_subagent` 的 `allowed_tools` 只能與 profile 的結果取交集；不能把 `generate_image` 加進一個沒開啟的 profile。
- Ad-hoc 子代理（`profileId == null`）沒有 image tool，即使 caller 在 `allowed_tools` 寫了也一樣。
- 子代理不能遞迴 `spawn_subagent`（既有排除），所以不會有子代理生圖樹。
- Read-only profile 即使 `imageGenerationEnabled: true` 也會被 `subagentWriteToolNames` 擋下；profile 編輯器會防止儲存這種組合。

#### 7.4.4 子代理圖片回傳父層

子代理的 `[image:…]` 預設會被 `replaceSubagentImageMarkers` 改成 `[image-ref: …]`，避免父層 transport 自動附圖。v1.3 對**工具產生的圖片**做例外：

1. `buildToolCallHandler` 新增 optional `void Function(String path)? onImageGenerated`。
2. `GenerateImageTool.execute` 成功寫檔後呼叫它（text-to-image 與 image-to-image 都算）。
3. `_runSubagent` 收集到 `SubagentOutcome.generatedImagePaths`（去重、上限 4）。
4. `SubagentOutcome.toToolResultJson()` 增加：

```json
{
  "generated_images": [
    {
      "path": "...",
      "mime": "image/png",
      "width": 1024,
      "height": 1024,
      "mode": "text_to_image"
    }
  ]
}
```

5. `spawn_subagent` 的 tool result 在 JSON 之後附加最多 4 行 `[image:<path>]`。這些路徑已在 ledger 內（子 handler 寫檔時 allow），所以父層的 `ToolImagePlan` 可以信任。
6. `_persistSubagentExtras` 把第一張圖寫入**專用** extras `generatedImagePath`，並加 `generatedImageCount`；**不要覆寫既有 `imagePath`**（那是 browser screenshot 的欄位）。spawn／delegate 卡片優先顯示 `generatedImagePath`，沒有時才 fallback `imagePath`。完整的 `generated_images` 放在卡片 detail。
7. `replaceSubagentImageMarkers` 只處理 summary 內既有的 marker；我們附加的 marker 在 summary 之外，不會被改掉。
8. 成本：`SubagentOutcome` 的 `maxEncodedChars`（68 KB）要預留最多 4 個 marker 的空間（約 2 KB），避免 JSON 被 cap 切掉 marker。
9. `SubagentOutcome._copyWith` 要把 `generatedImagePaths` 一併帶過去；不要只加在建構子。

### 7.5 AI Team（P0 不變）

目前 `buildToolDefinitions` 只有 `message_generation_service` 一個呼叫點；AI Team 直接共用 `ctx.toolDefs`。P0 在 `chat_actions._executeAiTeamGeneration` 做兩件事：

1. `aiTeamToolDefs = ctx.toolDefs.where(name != 'generate_image')`；proposer 的 `tools`、`proposerOnToolCall` 的存在判斷、`aggCtx.toolDefs` 都用這份。
2. 建立 proposer／aggregator handler 時傳 `allowImageGeneration: false`；`ToolHandlerService.buildToolCallHandler` 新增此 optional flag（default true），false 時 handler 直接回 `tool_not_allowed`。這可擋 stale／hallucinated call。

P1 再評估 AI Team 的成本歸屬與圖片卡；P0 不讓 AI Team 產圖，因為 proposer 的 `messageId` 是 null，沒有可靠的預覽卡。

### 7.6 工具描述原則

- 明確說「一次一張」。
- 明確說「圖片會存檔並顯示給使用者」。
- 明確說「`images` 省略＝text-to-image；有 `images`＝image-to-image／reference」。
- 明確說「要用附件當來源圖時，從 `[image:<path>]` 取得路徑，放進 `images`」；不要讓模型猜。
- 明確說「不要假裝看過圖片」；若模型沒有 image input，只能根據 prompt 描述。
- 明確說「沒有選模型時，回傳錯誤並請使用者選模型」，不要叫模型自己選。
- 不要寫「失敗會自動重試」；P0 不會。
- 不要在描述中承諾特定尺寸、品質或風格；由所選模型決定。
- 不要在描述中把 image-to-image 說成另一個工具；它就是 `generate_image` 的 `images` 模式。

### 7.7 UI 顯示名稱

- Tool name 永遠是 `generate_image`。
- 卡片標題**一律**顯示 `Generate image`。
- **不要**因為 `images` 非空就改成 `Edit image`：image-to-image 也可能是參考圖生成，不一定是編輯。
- `images` 非空時，只在 detail／副標顯示中性資訊，例如「With 2 source images」或列出 `source_paths`；標題不變。
- `tool_presentation.dart` 只回傳 `Generate image`；不要依 arguments／result 動態改工具名稱。
- l10n 只保留 `toolNameGenerateImage`；不要新增 `toolNameEditImage`。

---

## 8. Handler 設計

### 8.1 每回合 budget

`buildToolCallHandler` 每次 generation 建立一個 closure，非常適合放 per-run 狀態：

```dart
final imageBudget = ImageToolBudget(
  maxSuccesses: 4,
  maxAttempts: 8,
);
```

`ImageToolBudget`：

```dart
class ImageToolBudget {
  ImageToolBudget({
    required this.maxSuccesses,
    required this.maxAttempts,
  });

  final int maxSuccesses;
  final int maxAttempts;

  int _successes = 0;
  int _attempts = 0;
  int _inFlight = 0;

  bool get canStart => _successes < maxSuccesses && _attempts < maxAttempts;

  /// 在發出 HTTP 前同步保留一個 attempt，避免平行 tool call 超額。
  int reserveAttempt() {
    if (!canStart) {
      throw ImageBudgetExceeded(
        successes: _successes,
        attempts: _attempts,
      );
    }
    _attempts++;
    _inFlight++;
    return _attempts;
  }

  void completeSuccess() {
    _inFlight--;
    _successes++;
  }

  void completeFailure() {
    _inFlight--;
  }
}
```

規則：

- **attempt 在請求前保留**；失敗也消耗。
- 成功圖最多 4 張（text-to-image＋image-to-image 合計）；第 5 張回 `image_limit_reached`。
- 8 次嘗試用完後，即使成功少於 4 張也不再呼叫。
- 平行 tool call 不會繞過上限，因為 `reserveAttempt()` 是同步的。
- P0 是「每個 assistant turn／每個 handler」；不是每個 conversation，也不是每次 app session。
- 子代理有自己的 handler，因此有自己的 4/8 預算；這是刻意的（專職生圖子代理可以獨立工作），但 profile 是 opt-in，總暴露面可控。
- `buildToolCallHandler` 新增 optional `allowImageGeneration`（default true）；主對話 true，AI Team 的 proposer／aggregator false。false 時 handler 直接回 `tool_not_allowed`。

### 8.2 分派

在 `ToolHandlerService.buildToolCallHandler` 的 `switch`／if 鏈加入：

```dart
if (name == GenerateImageTool.name) {
  if (!allowImageGeneration) {
    return jsonEncode(<String, dynamic>{
      'type': 'tool_error',
      'error': 'tool_not_allowed',
      'message': 'Image generation is not available in this context.',
      'tool': name,
    });
  }
  if (!settings.isWorkspaceToolEnabled(GenerateImageTool.name)) {
    return jsonEncode(<String, dynamic>{
      'type': 'tool_error',
      'error': 'tool_not_allowed',
      'message': 'Image generation is disabled in Add-ons.',
      'tool': name,
    });
  }
  return GenerateImageTool.execute(
    settings: settings,
    budget: imageBudget,
    args: args,
    messageId: messageId,
    toolCallId: toolCallId,
    currentUserImagePaths: currentUserImagePaths,
    workspacePath: workspacePath,
    persistImagePreviewExtras: _persistImagePreviewExtras,
    onImageGenerated: onImageGenerated,
    activeClients: _activeImageClients,
  );
}
```

檢查順序固定為：`allowImageGeneration` → Add-ons 開關 → 子代理 opt-in → profile `permits`。任何一層擋下都回 `tool_not_allowed`；不可只靠廣告清單，也不能因順序不同而回不同的錯誤碼。

`currentUserImagePaths` 由 `message_generation_service` 在組裝時傳入 `buildToolCallHandler`（`prepared.lastUserImagePaths`）；`chat_actions` 的其他呼叫點用 `ctx.userImagePaths`。Approval resume 等沒有當前訊息的路徑時傳空清單；此時只能使用 workspace 或 ledger 內的路徑。

`_activeImageClients` 是 `ToolHandlerService` 的 instance field：

```dart
final Set<http.Client> _activeImageClients = <http.Client>{};
```

Stop 時：

```dart
void cancelActiveImageGenerations() {
  for (final client in _activeImageClients.toList()) {
    client.close();
  }
  _activeImageClients.clear();
}
```

`ChatActions.stop` 現有 `generationController.cancelActiveShellRuns()` 旁邊加入 `generationController.cancelActiveImageGenerations()`；`GenerationController` 轉呼叫 `ToolHandlerService`。

### 8.3 共用執行步驟

`GenerateImageTool.execute` 依序：

1. **驗證參數**
   - `prompt` 是 string、trim 後非空、長度 ≤ 4000。
   - `images` 若有，必須是 list；元素是 string；最多 4 個；空 list 視為沒有 images。
   - 拒絕 `image`（單數）等未宣告欄位；`additionalProperties: false` 的 runtime 防線。
   - `aspect_ratio` 若有，必須在 enum 內。
2. **決定 mode**
   - `imagePaths = args.images`（trim、去重、保持順序）。
   - `imagePaths.isEmpty` → text-to-image。
   - `imagePaths.isNotEmpty` → image-to-image／edit。
3. **檢查 image model**
   - `settings.imageModelProvider`／`imageModelId` 存在。
   - `getProviderConfig` 成功。
   - text-to-image：`isToolImageModel` 為 true。
   - edit：`isToolImageEditModel` 為 true。
   - 否則回 `image_model_not_configured`／`image_model_unavailable`／`image_model_not_image_output`／`image_api_disabled`／`image_to_image_not_supported`，並帶 `requires_user_action: select_image_model`（可操作的情況）。
4. **解析來源（只有 image-to-image）**
   - 逐張經 `ImageToolSourcePolicy`（§8.6）驗證。
   - 來源允許：workspace、ledger exact path、`currentUserImagePaths`。
   - 失敗回 `image_source_*`。
5. **保留 attempt**
   - `budget.reserveAttempt()`；失敗回 `image_limit_reached`。
6. **建立 client**
   - 專用 `http.Client`，加入 `_activeImageClients`。
   - 使用 image provider config 的 base URL／headers；不套用 chat assistant 的 custom headers／body。
7. **呼叫 API**
   - `ChatApiService.generateImageForTool(...)`（見 §9），傳入 `imagePaths`。
   - `aspectRatio`：
     - `imagePaths.isEmpty` → `args.aspect_ratio ?? settings.imageAspectRatio`。
     - `imagePaths.isNotEmpty` → `args.aspect_ratio ?? 'auto'`。
8. **解析結果**
   - `b64_json`：解 base64。
   - `url`：經 `SsrfGuard` 檢查後下載，限制大小與 redirect。
   - 不把 base64 或遠端 URL 直接寫進工具結果。
9. **驗證與存檔**
   - MIME 只接受 `image/png`、`image/jpeg`、`image/webp`。
   - 用 `package:image` 解碼，取得 `width`／`height`；解碼失敗回 `image_decode_failed`。
   - 上限：bytes ≤ 20 MB；寬高 ≤ 8192；總像素 ≤ 40 MP；靜態圖（取第一 frame）。
   - 檔名：
     - text-to-image：`gen_<microseconds>_<uuid8>.<ext>`。
     - edit：`edit_<microseconds>_<uuid8>.<ext>`。
   - 先寫 `.tmp-*`，flush 後 rename；失敗刪暫存；不覆寫既有檔。
10. **建立信任**
    - `ToolImageAccessLedger.allow(path)`。
    - 只在檔案成功寫入後呼叫。
11. **UI extras**
    - 呼叫 `_persistImagePreviewExtras(messageId: ..., toolCallId: ..., name: 'generate_image', args: args, content: content, imagePath: path, imageSha256: sha)`。
12. **回傳**
    - `budget.completeSuccess()`。
    - 成功 JSON + `[image:path]` marker。
    - `onImageGenerated?.call(path)`（子代理收集用）。
13. **錯誤路徑**
    - 任何失敗都 `budget.completeFailure()`。
    - 刪除暫存檔。
    - 回傳結構化錯誤，不 throw 到 orchestration 外層。
14. **清理**
    - 從 `_activeImageClients` 移除並 `close()` client。

### 8.4 Text-to-image mode

只有 `imagePaths.isEmpty` 時：

- 檢查 `isToolImageModel`。
- API 走 `/images/generations`。
- 預設 ratio 用 `settings.imageAspectRatio`。
- Result `type: "image_generation"`, `mode: "text_to_image"`。
- 檔名 `gen_`。

### 8.5 Image-to-image／reference mode

只有 `imagePaths.isNotEmpty` 時：

- 檢查 `isToolImageEditModel`；text-to-image-only 模型回 `image_to_image_not_supported`＋`action.filter: image_edit`。
- API 走 `/images/edits`；Agnes 走 `/images/generations`＋`extra_body.image`。
- 預設 ratio 用 `auto`，保留來源比例。
- Result `type: "image_generation"`, `mode: "image_to_image"`, `source_paths`。
- 檔名 `edit_`（代表使用了 `/images/edits`，不代表一定是「編輯」）。
- 來源圖 1–4 張；去重。
- `images` 省略時**不**自動使用附件；這是 ADR-17。模型要用附件當來源圖時必須明確傳 path。

### 8.6 Image-to-image 來源信任（`ImageToolSourcePolicy`）

新增純 Dart 類別，與 `ToolImagePolicy` 分開：`ToolImagePolicy` 是「tool result → 模型」；`ImageToolSourcePolicy` 是「模型 → image-to-image API 的來源圖」。

```dart
class ImageToolSourcePolicy {
  ImageToolSourcePolicy({
    this.workspaceRoot,
    this.trustedPaths = const <String>{},
    this.currentUserImagePaths = const <String>[],
    this.enabled = true,
  });

  final String? workspaceRoot;
  final Set<String> trustedPaths;       // ToolImageAccessLedger.snapshot()
  final List<String> currentUserImagePaths;
  final bool enabled;

  Future<ImageToolSource> resolve(String rawPath) async {
    // 1. normalize / reject network-shaped / data: / null byte
    // 2. canonicalize (resolveSymbolicLinks)
    // 3. exists + is file
    // 4. size <= 20 MB
    // 5. decode with package:image -> width/height <= 8192, pixels <= 40 MP
    // 6. MIME by magic bytes: png/jpeg/webp only
    // 7. allow if:
    //      within workspaceRoot (canonical)
    //      OR trustedPaths contains raw/canonical
    //      OR currentUserImagePaths contains raw/canonical
    //    else throw ImageToolSourceException('image_source_not_allowed')
  }
}
```

規則：

- **不把整個 `<appData>/images` 加進允許根**。使用者上一輪生成的圖之所以可作為來源圖，是因為 ledger 內有 exact path；不是因為它在 images 目錄。
- **目前訊息附件**是使用者明確提供的，允許一次；不把「上一輪附件」自動延續到新的一輪（P0 的 `currentUserImagePaths` 只來自目前 active user message）。若使用者要用舊附件當來源圖，請重新附上，或先讓模型用 `generate_image` 產生新圖。
- Workspace 內的圖片允許，因為 workspace 本來就是模型可讀寫的範圍；但仍要驗證是圖片、大小與尺寸。
- Symlink 以 canonical target 判斷，避免 workspace 內的 symlink 指向外部。
- 不允許 remote URL，避免 SSRF 與 provider 抓不到內網圖。
- 來源驗證失敗回可操作錯誤，不要讓 provider 回一個模糊的 400。

### 8.7 成功結果格式

#### Text-to-image

```json
{
  "type": "image_generation",
  "mode": "text_to_image",
  "status": "ok",
  "path": "C:/Users/.../AppData/Roaming/.../images/gen_173..._a1b2c3d4.png",
  "mime": "image/png",
  "width": 1024,
  "height": 1024,
  "model": "gpt-image-1",
  "aspect_ratio": "1:1",
  "note": "Image generated and shown to the user. It is attached to this turn when the model supports image input and tool images are enabled. Do not claim visual details you did not receive."
}
```

後面接一行：

```text
[image:C:/Users/.../AppData/Roaming/.../images/gen_173..._a1b2c3d4.png]
```

#### Image-to-image／reference mode

```json
{
  "type": "image_generation",
  "mode": "image_to_image",
  "status": "ok",
  "path": "C:/Users/.../AppData/Roaming/.../images/edit_173..._e5f6a7b8.png",
  "mime": "image/png",
  "width": 1024,
  "height": 1024,
  "model": "gpt-image-1",
  "aspect_ratio": "auto",
  "source_paths": ["C:/Users/.../images/gen_173..._a1b2c3d4.png"],
  "note": "Image-to-image result saved and shown to the user. It is attached to this turn when the model supports image input and tool images are enabled. Inspect it before claiming the result matches the request."
}
```

後面接一行：

```text
[image:C:/Users/.../AppData/Roaming/.../images/edit_173..._e5f6a7b8.png]
```

要點：

- `path` 是絕對路徑；不要加 Markdown `![](...)`，避免與既有 Markdown 圖片路徑混淆。
- `note` 是給模型看的，必須誠實說明是否已附圖。
- 不要回傳 base64、API key、完整 provider response。
- `model` 用使用者選擇的 model id，不是 API 回傳的別名。
- `imageSha256` 寫入 tool event extras；tool result JSON 不需要放 sha（節省 context）。

### 8.8 錯誤格式

```json
{
  "type": "tool_error",
  "error": "image_model_not_configured",
  "message": "No image generation model is selected. Ask the user to choose one; the app shows a Select model card.",
  "tool": "generate_image",
  "requires_user_action": "select_image_model",
  "action": { "type": "select_image_model", "filter": "image_generation" }
}
```

錯誤碼表：

| 錯誤碼 | 條件 | 模型可做什麼 |
|---|---|---|
| `image_model_not_configured` | 沒有選 image model | 告訴使用者用工具卡選模型；不要自己選 |
| `image_model_unavailable` | provider／model 不存在、被刪除 | 請使用者重選 |
| `image_model_not_image_output` | 選到的模型 output 不含 image | 請使用者重選 |
| `image_api_disabled` | 模型層的 Images API 開關關閉 | 請使用者開啟或重選 |
| `image_to_image_not_supported` | `images` 非空，但模型 input 不含 image／不支援 source images | 請使用者選接受來源圖的模型（filter `image_edit`） |
| `invalid_arguments` | prompt 空白、ratio 不合法、`image` 單數、額外欄位 | 修正參數後再試 |
| `image_source_not_found` | 路徑不存在／不可讀 | 確認路徑；不要重試同一路徑 |
| `image_source_not_allowed` | 路徑不在 workspace／ledger／本回合附件 | 不要嘗試繞過；請使用者附圖或先用 generate_image |
| `image_source_too_large` | 來源 > 20 MB／8192 邊長／40 MP | 換較小來源 |
| `image_source_unsupported` | 不是 PNG／JPEG／WebP，或解碼失敗 | 換格式 |
| `image_limit_reached` | 4 張成功或 8 次嘗試用完 | 停止生圖／改圖，告訴使用者 |
| `image_generation_failed` | API 4xx／5xx／格式錯誤 | 說明錯誤；可改 prompt 後再試（仍受上限） |
| `image_download_blocked` | URL 指向 loopback／private／reserved | 不要重試同一 URL |
| `image_too_large` | 輸出 bytes／尺寸超過上限 | 換較小尺寸或不同模型 |
| `image_decode_failed` | 回傳不是有效圖片 | 視為 provider 錯誤 |
| `cancelled` | 使用者按 Stop | 停止，不要再呼叫 |

錯誤訊息要：

- 英文（模型-facing），簡短。
- 不含 API key、完整 URL、provider 內部路徑。
- 4000 字元以內；provider 錯誤只取 `message`，截斷至 500 字元。
- 可操作錯誤帶 `requires_user_action`／`action`，讓 UI 顯示對應 CTA；不可操作錯誤不要帶 action，避免模型一直叫使用者點按鈕。

### 8.9 為什麼不自動 retry

- 生圖／改圖通常按次計費；自動 retry 會放大成本。
- 429／5xx 可能是暫時性的，但 agent 可以根據錯誤決定是否值得再試。
- 429 不自動 retry 也避免與 provider 的 rate limit 對抗。
- 若日後要加 retry，必須有 `Retry-After` 與明確的 attempt 預算，且不能繞過 8 次上限。

---

## 9. API 層設計

### 9.1 新增公開型別

`ChatApiService` 已有私有 `_sendOpenAIImageGeneration`、`_sendOpenAIImageEdit`、`_decodeOpenAIImagesResponse`、`_openAIImagesOutputMime`。新增公開的結構化入口，避免工具層複製私有邏輯：

```dart
class GeneratedImagePayload {
  const GeneratedImagePayload({
    required this.bytes,
    required this.mime,
    required this.providerModelId,
  });

  final Uint8List bytes;
  final String mime;
  final String providerModelId;
}
```

### 9.2 單一公開入口 `generateImageForTool`

```dart
static Future<GeneratedImagePayload> generateImageForTool(
  http.Client client,
  ProviderConfig config,
  String modelId,
  String prompt, {
  List<String> imagePaths = const <String>[],
  String? aspectRatio,
  Map<String, dynamic>? extraBody,
  Map<String, String>? extraHeaders,
}) async {
  if (imagePaths.isEmpty) {
    if (!isOpenAIImageOutputModel(config, modelId)) {
      throw const ImageToolException('image_model_not_image_output');
    }
    if (!shouldUseOpenAIImagesApi(config, modelId)) {
      throw const ImageToolException('image_api_disabled');
    }
    final response = await _sendOpenAIImageGeneration(
      client,
      config,
      modelId,
      prompt,
      extraBody: extraBody,
      extraHeaders: extraHeaders,
      imageAspectRatio: aspectRatio,
    );
    return _decodeToolImageResponse(response);
  }

  if (!isOpenAIImageEditModel(config, modelId)) {
    throw const ImageToolException('image_to_image_not_supported');
  }
  if (!shouldUseOpenAIImagesApi(config, modelId)) {
    throw const ImageToolException('image_api_disabled');
  }
  if (imagePaths.length > 4) {
    throw const ImageToolException('invalid_arguments');
  }

  final refs = <_ImageRef>[
    for (final path in imagePaths) _ImageRef('path', path),
  ];
  final response = _isAgnesHost(config)
      ? await _sendAgnesImageEdit(
          client,
          config,
          modelId,
          prompt,
          refs,
          extraHeaders: extraHeaders,
          extraBody: extraBody,
          imageAspectRatio: aspectRatio,
        )
      : await _sendOpenAIImageEdit(
          client,
          config,
          modelId,
          prompt,
          refs,
          extraHeaders: extraHeaders,
          extraBody: extraBody,
          imageAspectRatio: aspectRatio,
        );
  return _decodeToolImageResponse(response);
}
```

要點：

- 只有一個公開方法；`imagePaths` 非空就選 edit 路徑。
- 重用既有 `_sendOpenAIImageGeneration`／`_sendOpenAIImageEdit`／`_sendAgnesImageEdit`。
- `modelId` 是使用者選的 model id；`_apiModelId` 在 send 函式內處理 alias。
- 重用既有 `_applyOpenAIImagesSize`；不要另寫一份 size 對照表。
- 不重用 `_openAIImagesResponseToMarkdown`，因為它會直接寫檔且回 Markdown；工具需要結構化結果。
- `imagePaths` 必須是本地路徑；工具層已驗證。API 層仍可再做存在性檢查（defense in depth）。
- `aspectRatio`：text-to-image 由工具層傳入設定值；edit 預設 `auto`。

### 9.3 b64 與 URL

Response 可能是：

```json
{ "data": [ { "b64_json": "..." } ] }
```

或：

```json
{ "data": [ { "url": "https://..." } ] }
```

處理順序：

1. 取 `data[0]`。
2. 若 `b64_json` 非空：base64 decode。
3. 否則若 `url` 非空：下載。
4. 都沒有：`image_generation_failed`。
5. 多個 `data`：P0 只取第一張；若 provider 回多張，忽略其餘，不回傳多圖。

抽一個 `_decodeToolImageResponse`：

```dart
static Future<GeneratedImagePayload> _decodeToolImageResponse(
  Map<String, dynamic> response,
) async {
  final data = response['data'];
  if (data is! List || data.isEmpty) {
    throw const ImageToolException('image_generation_failed');
  }
  final item = data.first;
  if (item is! Map) throw const ImageToolException('image_generation_failed');

  final b64 = (item['b64_json'] ?? '').toString().trim();
  if (b64.isNotEmpty) {
    return GeneratedImagePayload(
      bytes: base64Decode(b64.replaceAll(RegExp(r'\s'), '')),
      mime: _mimeFromMagicOrHeader(item),
      providerModelId: (item['model'] ?? '').toString(),
    );
  }

  final url = (item['url'] ?? '').toString().trim();
  if (url.isNotEmpty) {
    final fetched = await _downloadImageUrl(url);
    return GeneratedImagePayload(
      bytes: fetched.bytes,
      mime: fetched.mime,
      providerModelId: (item['model'] ?? '').toString(),
    );
  }

  throw const ImageToolException('image_generation_failed');
}
```

### 9.4 URL 下載安全

URL 下載必須：

- 只接受 `http`／`https`。
- 用 `lib/core/services/web/ssrf_guard.dart` 的 `SsrfGuard` 檢查每個 hop；不要只檢查第一次。
- 最多 3 次 redirect；第 4 次視為失敗。
- 連線 timeout 30 秒；整體下載 timeout 60 秒。
- 最大 20 MB；邊下邊計數，超過立即中止。
- 不帶 provider API key 到任意 image host；只帶一般 User-Agent。
- 下載後仍要驗證 MIME 與圖片解碼，不信任 `Content-Type`。

`SsrfGuard` 已經被 `image_search` 與 `web_fetch` 使用，直接重用，不要另寫 IP 判斷。

### 9.5 MIME 與輸出格式

優先順序：

1. Response 的 `output_format`／`mime_type`（若有）。
2. 檔案 magic bytes：PNG、JPEG、WebP。
3. 若都沒有，使用 `_openAIImagesOutputMime` 的推斷。

只接受：

- `image/png`
- `image/jpeg`
- `image/webp`

拒絕 SVG、GIF、AVIF（P0 不處理動畫與向量）。

### 9.6 錯誤映射

`_decodeOpenAIImagesResponse` 已經會處理非物件 body 與 HTTP 錯誤。工具層再包一層：

| 來源 | 工具錯誤 |
|---|---|
| 400／422 | `image_generation_failed`（含 provider message） |
| 401／403 | `image_generation_failed`（不要提示 key 內容） |
| 429 | `image_generation_failed`（訊息含 rate limit，不自動 retry） |
| 5xx | `image_generation_failed` |
| timeout | `image_generation_failed`（訊息含 timeout） |
| 非 JSON／空 data | `image_generation_failed` |
| URL 被 SSRF 擋 | `image_download_blocked` |
| bytes 過大 | `image_too_large` |
| 解碼失敗 | `image_decode_failed` |
| image-to-image model 不支援 | `image_to_image_not_supported` |

不要把所有錯誤都變成 `image_generation_failed` 而丟失可操作性；至少要保留上述可區分的類別。

### 9.7 Agnes 相容

- Agnes 沒有 `/images/edits`；`_sendAgnesImageEdit` 已把本地圖轉成 Data URI 放進 `extra_body.image`。
- P0 對 Agnes 的來源圖上限要比生成更保守：單張 ≤ 10 MB，總計 ≤ 20 MB；超過回 `image_source_too_large`。
- 若 Data URI 讓 request body 過大，P1 再考慮在工具層先縮到 2048 px；P0 先明確拒絕，不要讓 provider 回模糊錯誤。

---

## 10. 圖片儲存

### 10.1 位置

使用既有：

```dart
final dir = await AppDirectories.getImagesDirectory();
// <appData>/images
```

理由：

- 既有聊天圖片、備份、storage 統計、預覽都認得這個目錄。
- 不新增一個可能不被備份的資料夾。
- UI 的 `Image.file` 可直接讀取。

### 10.2 檔名

```text
gen_<microsecondsSinceEpoch>_<uuid8>.<ext>     // images 省略
edit_<microsecondsSinceEpoch>_<uuid8>.<ext>    // images 非空
```

例：

```text
gen_1765843200123456_a1b2c3d4.png
edit_1765843200123456_e5f6a7b8.png
```

- 不使用原始 prompt 當檔名，避免路徑注入與隱私外洩。
- 不使用 `img_` 前綴，方便日後清理與辨識。
- 若同名（極低機率），重試新 uuid；不覆寫。

### 10.3 原子寫入

```dart
final tmp = File('${dir.path}/.tmp-gen-$id.$ext');
await tmp.writeAsBytes(bytes, flush: true);
await tmp.rename(finalPath);
```

- 先寫同目錄暫存檔，再 rename；避免 UI 讀到半張圖。
- 失敗時 `try/finally` 刪除 `tmp`。
- 先確認目標檔名不存在，再 `rename`；若因目標存在而失敗（Windows），換新 uuid 重試。不要先刪除既有檔。
- 不在 UI isolate 做大型解碼；`package:image` 解碼可在背景 isolate 或同步（20 MB 上限內可接受）。P0 先同步，若 jank 再最佳化。

### 10.4 大小與尺寸

- 下載／解碼前：bytes ≤ 20 MB。
- 解碼後：寬、高各 ≤ 8192；總像素 ≤ 40 MP。
- 只取第一 frame；動畫格式在 MIME 階段已拒絕。
- 若 `package:image` 解碼失敗，不寫檔。

### 10.5 來源圖驗證

`generate_image` 的 `images` 在送 API 前要先驗證：

- 存在、可讀、是檔案。
- bytes ≤ 20 MB；寬高 ≤ 8192；總像素 ≤ 40 MP。
- PNG／JPEG／WebP；解碼成功。
- 不符合回 `image_source_too_large`／`image_source_unsupported`。
- 不要先把圖片轉成 base64 再驗證；先驗證檔案，再由 API 層讀取。

### 10.6 與 `ToolImagePolicy` 的關係

`ToolImagePolicy.resolve` 會合併：

- workspace root
- `extraAllowedRoots`
- `systemRoots`（session outputs、MCP screenshots）
- `trustedPaths`（`ToolImageAccessLedger.snapshot()`）

生成圖／image-to-image 結果**不加入** `systemRoots`，也不把 `<appData>/images` 整個加入。只呼叫：

```dart
ToolImageAccessLedger.allow(path);
```

這樣：

- 同一回合的 tool result 可以送圖給模型。
- 惡意 MCP／shell 不能只憑 `[image:<appData>/images/其他使用者圖>]` 讀取別張圖。
- 重開 App 後 ledger 清空；歷史訊息只保留 UI 預覽，不會自動再把圖片送給模型。

`ImageToolSourcePolicy` 的 `trustedPaths` 同樣讀 ledger；它與 `ToolImagePolicy` 是兩個方向，但共用同一個 exact-path 信任來源。

### 10.7 備份與清理

- 既有 backup／data sync 會處理 `images/`；生成圖與 image-to-image 結果會一起備份。
- P0 不做自動刪除；使用者可在既有 storage 設定看到圖片用量。
- P1 可加：
  - 對話刪除時清理未被引用的 `gen_*`／`edit_*`。
  - 保留期限（例如 30 天）。
  - 以 `imageSha256` 去重。
- P0 必須在計畫與手冊中明記「生成圖／image-to-image 結果會佔用 images 目錄，目前不自動清理」。

---

## 11. 圖片送回模型與 UI 顯示

### 11.1 同一回合送回模型（第 4 點的正式答案）

**做得到。** `ChatApiService` 在建立 `ResolvedToolImagePolicy` 時會讀 `ToolImageAccessLedger.snapshot()`（`tool_result_images.dart`）。因此：

1. Handler 寫檔成功。
2. `ToolImageAccessLedger.allow(path)`。
3. Tool result content 含 `[image:path]`。
4. 下一輪 API 呼叫（同一回合）建立 policy，ledger 內的路徑被允許。
5. `ToolImagePlan` 抽出 marker，`ToolImageCodec` 解碼／縮放／重新編碼。
6. 若 `sendToolImages == true` 且目前模型 `input` 含 `Modality.image`，圖片以 provider 對應格式送出。
7. 模型在下一輪真的看到圖片，可以描述、檢查、決定是否再呼叫 `generate_image({images:[path]})`。

前提：

- 聊天模型必須支援圖像輸入。純文字模型看不到；工具卡會顯示 `modelUnsupported`。
- `sendToolImages` 必須開啟（預設 true）。關閉時工具卡顯示 `settingOff`。
- Transport 必須支援 tool-result image：
  - Claude：支援。
  - OpenAI Responses：支援。
  - OpenAI Chat Completions：支援，但只附「最後一個連續 tool group」的圖；每請求最多 4 張。
  - Gemini 3+：支援；Gemini 2.x 目前不支援（`transportUnsupported`）。
- 每請求圖片上限：原生 transport 8 張，OpenAI Chat 4 張；每個 tool message 最多 4 張。一回合最多 4 張成功圖，所以通常不會超過，但若同一 turn 還有 `file_view_image`／MCP screenshot，可能觸發 `limitReached`；工具卡會顯示。

### 11.2 若模型沒有收到圖

- 不送圖。
- 模型仍看到 `[image:path]` 與 JSON note。
- Note 必須說「你沒有收到圖片，不要描述視覺細節」。
- UI 仍透過 `imagePath` 顯示預覽。
- `ToolImageSendStatus` 會記錄原因；`ToolImageSendBadge` 顯示在工具卡上。
- 這是「模型可以看自己的圖」與「模型一定看得到」的差別：管線支援，但取決於模型能力與使用者設定。

### 11.3 Transport 與狀態矩陣

| 情境 | 行為 | 卡片 |
|---|---|---|
| 模型有 vision、`sendToolImages` on、transport 支援 | 圖片 part 送給模型 | 無 badge（或 attached 不顯示） |
| `sendToolImages` off | 不送圖 | `settingOff` |
| 模型 input 不含 image | 不送圖 | `modelUnsupported` |
| Gemini 2.x／不支援的 transport | 不送圖 | `transportUnsupported` |
| 超過每請求上限 | 部分圖不送 | `limitReached` |
| Provider 回 400 拒絕 tool images | 一次性降級重試（既有） | `providerRejected` |
| 路徑不存在／不在允許根／檔案變更／過大／解碼失敗 | 不送圖，保留文字 marker | 對應 error state |

### 11.4 工具卡與「選擇模型」CTA

一般工具卡已經能顯示 `imagePath` 縮圖與 `ToolImageSendBadge`。v1.3 再加一個專門的 action card，只在 `generate_image` 回傳可操作錯誤時出現：

```text
┌──────────────────────────────────────────────┐
│ [Image icon] Generate image                  │
│ Choose an image model to generate images.    │
│ [ Select model ]                             │
└──────────────────────────────────────────────┘
```

實作：

- 在 `chat_message_widget.dart` 的 `_ToolCallItem` 分支（類似 `todoToolName`／`askUserToolName`）加入 `_isImageModelAction(part)`。
- 解析 `part.content` 的 JSON：
  - `requires_user_action == 'select_image_model'`，或
  - `error == 'image_model_not_configured'`／`image_model_unavailable`／`image_to_image_not_supported`。
- 讀 `action.filter`（wire 值 `image_generation`／`image_edit`），用單一 mapping 轉成 `ModelSelectFilter`；未知值一律 fallback `imageGeneration`：

```dart
ModelSelectFilter _imageFilterForAction(String? wire) =>
    wire == 'image_edit'
        ? ModelSelectFilter.imageEdit
        : ModelSelectFilter.imageGeneration;
```

- 點擊 `Select model` 呼叫 `showModelSelector(context, filter: ...)`。
- 選好後 `context.read<SettingsProvider>().setImageModel(...)`。
- 卡片 state 顯示「Selected: <model>」與 `[Retry]`；`Retry` 呼叫既有的 `onRegenerate`（需要把 `ChatMessageWidget.onRegenerate` 傳進 `_ToolCallItem`）。
- 若沒有 `onRegenerate`（舊訊息／還原卡），顯示 `l10n.imageToolResendHint`（「Model selected. Send your request again to continue.」）。
- 不自動 retry；避免選完模型立刻產生費用。
- 若選擇器沒有任何相容模型，顯示 `l10n.imageToolNoCompatibleModels` 空狀態與 `l10n.imageToolOpenProviderSettings` 連結；不要讓使用者卡在空白清單。
- 這個 CTA 只在主對話出現；子代理的 child tool event 不落父時間軸，所以子代理遇到沒模型時，由父層模型在 summary 告訴使用者，或由 profile 編輯器的提示先預防。

### 11.5 UI 預覽

- `ToolHandlerService._persistImagePreviewExtras` 已能把 `imagePath` 寫入 tool event extras。
- 已確認 `chat_message_widget.dart` 對任何 tool part 的 `imagePath` 都顯示 `_ToolImageThumb`；不用新增自訂卡片，也不用為 `generate_image` 改 tool card 判斷。只要 handler 寫 `imagePath`，並在 `tool_presentation` 加 icon／display name。
- 點縮圖開啟既有全螢幕圖片檢視器；不新增另一套 viewer。
- 圖片卡片標題**一律**顯示「Generate image」＋模型名稱；`images` 非空時只在 detail／副標顯示 `l10n.imageToolSourceCount`（With N source images）或 `source_paths`，**不要**改成「Edit image」。不要顯示 prompt 全文（避免長 prompt 撐爆卡片），prompt 放在 tool detail。
- 失敗時顯示錯誤訊息與選模型 CTA（若適用）；P0 不加自動重試按鈕，使用者可再送一次訊息。

### 11.6 匯出與分享

- 既有聊天匯出若會嵌入 `imagePath` 或 `[image:...]`，生成圖／image-to-image 結果應一併支援。
- P0 確認：
  - Markdown 匯出不要把絕對路徑帶到公開文件（可選擇複製圖片或只留檔名）。
  - 圖片分享使用既有 `imagePath` 分享流程。
- 若既有匯出只處理 `img_` 前綴，需改成處理所有 `images/` 內的 `imagePath`，不要只認 `img_`；`gen_`／`edit_` 也要納入。

### 11.7 子代理圖片顯示

- `spawn_subagent`／`delegate_subagent` 卡片優先讀 `generatedImagePath` extras（第一張生成圖）；沒有時才 fallback `imagePath`（screenshot）。
- 新增 `generatedImageCount` extras；卡片顯示「+N」。
- Detail dialog 列出 `generated_images` 的 path／mime／尺寸／mode；不要自動把全部圖片塞進父層 context。
- 父層模型收到最多 4 個 `[image:path]` markers；若父層模型有 vision 且 `sendToolImages` on，會看到這些圖。
- 若父層模型沒有 vision，spawn 卡的 `ToolImageSendBadge` 會顯示原因；summary 仍包含路徑，使用者可點開。

### 11.8 Ledger 生命週期與隱私

- Ledger 是 process-local、最多 256 筆、Windows 大小寫正規化。
- 重開 App 後清空；歷史訊息只保留 UI 預覽，不會自動再把舊圖送給模型。
- Reset／restore 會清空 ledger（`chat_service.dart` 已呼叫 `ToolImageAccessLedger.clear()`）。
- 不要把 ledger 寫進備份；它不是授權資料，只是 process 內的短期信任。
- 不要把整個 `images/` 目錄加入 `systemRoots`；只 allow 精確 path。

---

## 12. l10n

### 12.1 新增 key（4 份 ARB）

| Key | en 建議值 |
|---|---|
| `defaultModelPageImageModelTitle` | `Image generation model` |
| `defaultModelPageImageModelSubtitle` | `Used by the generate_image tool. Only OpenAI-compatible image-output models.` |
| `defaultModelPageImageModelNone` | `Not set — choose a model when needed` |
| `defaultModelPageImageModelUnavailable` | `Selected model is not available for image generation. Choose another model.` |
| `defaultModelPageImageModelEmpty` | `No compatible image model. Add an OpenAI-compatible image model in Provider settings.` |
| `defaultModelPageImageModelEditUnsupported` | `Selected model can generate images but cannot use source images. Choose another model for image-to-image.` |
| `builtInToolGenerateImageName` | `Image generation` |
| `addonsGenerateImageSubtitle` | `Generate images, or use source images as references.` |
| `addonsGenerateImageNoModel` | `No model` |
| `toolNameGenerateImage` | `Generate image` |
| `imageToolSelectModelTitle` | `Choose an image model` |
| `imageToolSelectModelBody` | `Select an image model to continue. The model is used only for image generation and image-to-image.` |
| `imageToolSelectModelButton` | `Select model` |
| `imageToolSelectedModel` | `Selected: {model}` |
| `imageToolRetryButton` | `Retry` |
| `imageToolNoCompatibleModels` | `No compatible image model. Add one in Provider settings.` |
| `imageToolOpenProviderSettings` | `Open Provider settings` |
| `imageToolSourceCount` | `With {count} source images` |
| `imageToolResendHint` | `Model selected. Send your request again to continue.` |
| `subagentProfileImageGeneration` | `Image generation` |
| `subagentProfileImageGenerationSubtitle` | `Allow this profile to call generate_image. Uses the model in Settings > Default Models. Read-only profiles cannot use it.` |
| `subagentProfileImageGenerationNoModel` | `No image model selected. Choose one in Default Models before using this profile.` |

需要同步：

- `lib/l10n/app_en.arb`
- `lib/l10n/app_zh.arb`
- `lib/l10n/app_zh_Hans.arb`
- `lib/l10n/app_zh_Hant.arb`

跑：

```bash
flutter gen-l10n
```

不要手改 generated `app_localizations*.dart`。

`imageToolSelectedModel` 的 `{model}` 與 `imageToolSourceCount` 的 `{count}` 都需要 ARB placeholder metadata；不要只寫字串。

### 12.2 `tool_presentation.dart`

```dart
case 'generate_image':
  return Lucide.Image;
```

```dart
case 'generate_image':
  return l10n.toolNameGenerateImage;
```

卡片標題一律是 `Generate image`；不要依 arguments／result 改成 `Edit image`。`images` 非空只在 detail 顯示來源張數。

`test/tool_presentation_test.dart` 加入 `generate_image` 的 display name 斷言，避免 fallback 成 raw id。

---

## 13. 測試計畫

### 13.1 Unit tests

新增 `test/generate_image_tool_test.dart`（涵蓋 generate／edit 兩種 mode）：

| 測試 | 內容 |
|---|---|
| schema | name、required、images maxItems、additionalProperties |
| always advertised（switch on, no model） | `shouldAdvertise == true`；handler 回 `image_model_not_configured`＋`requires_user_action` |
| switch off | `shouldAdvertise == false`；handler stale call 回 `tool_not_allowed` |
| no selection action | error JSON 的 `action.filter == image_generation` |
| bad model | text model／不存在 model → handler 回 `image_model_unavailable` |
| `useImagesApi=false` | handler 回 `image_api_disabled` |
| image-output chat model | `shouldUseOpenAIImagesApi == true` → 不廣告 |
| no tools | `supportsTools == false` → 不廣告 |
| AI Team gate | `chat_actions` 過濾 `ctx.toolDefs`；handler `allowImageGeneration == false` → `tool_not_allowed` |
| combined gates | Add-ons 關閉＋子代理 profile 開啟 → stale call 仍回 `tool_not_allowed`；錯誤優先序 `allowImageGeneration` → Add-ons → subagent opt-in → profile `permits` |
| invalid args | 空 prompt、超長 prompt、非法 ratio、`image` 單數、額外欄位 |
| budget | 4 成功後第 5 次拒絕；8 次失敗後拒絕；平行呼叫不超額 |
| text-to-image success | 回傳 JSON `mode=text_to_image`、path／mime／width／height／model；content 含 `[image:path]` |
| image-to-image success | `images` 非空 → `mode=image_to_image`、`source_paths`、endpoint `/images/edits` |
| extra | `imagePath`／`imageSha256` 寫入 tool event extras |
| error mapping | 400／429／5xx／timeout／空 data |
| no retry | 一次 HTTP 失敗只發一次請求 |

新增 `test/image_tool_source_policy_test.dart`：

| 測試 | 內容 |
|---|---|
| workspace allow | workspace 內的 canonical path 允許 |
| symlink block | workspace 內 symlink 指向外部 → 拒絕 |
| ledger allow | exact path 允許 |
| current attachment allow | 本回合附件允許 |
| images dir block | `<appData>/images/other.png` 不在 ledger → 拒絕 |
| network path block | UNC／`http`／`data:` → 拒絕 |
| size／dimension | > 20 MB／> 8192／> 40 MP → 拒絕 |
| format | GIF／SVG／非圖片 → 拒絕 |
| Windows case | `C:\...` 與 `C:/...` 大小寫正規化 |

新增 `test/generated_image_store_test.dart`：

| 測試 | 內容 |
|---|---|
| save | 檔名 `gen_`／`edit_`、MIME 正確、可解碼 |
| atomic | 失敗時不留下半張圖／暫存檔 |
| no overwrite | 同名情境不覆寫 |
| size limit | > 20 MB 拒絕 |
| dimension limit | > 8192 拒絕 |
| invalid image | 非圖片 bytes 拒絕 |
| ledger | 成功後 `ToolImageAccessLedger.contains(path)` |

擴充 `test/openai_images_api_test.dart`：

- `generateImageForTool`（無 images）解析 b64。
- `generateImageForTool`（無 images）解析 URL（mock client）。
- `generateImageForTool`（有 images）走 `/images/edits` multipart，`image[]` 欄位正確。
- `generateImageForTool`（有 images、Agnes）走 `/images/generations`＋`extra_body.image`。
- `useImagesApi=false` 拋出 `image_api_disabled`。
- `isOpenAIImageEditModel` 的既有行為不回歸。

新增 `test/settings_provider_image_model_test.dart`：

- `setImageModel` 寫入 `image_model_v1`。
- `resetImageModel` 清除。
- 重載後可讀。
- `clearSelectionsForProvider`／`clearSelectionsForModel`／`removeProviderConfig` 會清除。
- `copyWith` 保留 image model。

新增／擴充 `test/model_select_filter_test.dart`：

- `allowedModelKeys` 只含 image-output 模型。
- imageEdit filter 排除 text-to-image-only。
- favorites 不會復活被 filter 掉的模型。
- `limitProviderKey` 與 filter 為 AND。
- 空結果顯示 image-specific 空狀態。

新增 `test/tool_image_access_ledger_test.dart`（若尚未有）：

- `allow` 後 snapshot 含正規化路徑。
- Windows 大小寫正規化。
- 超過 256 筆淘汰最舊。
- `clear` 測試用。

新增 `test/subagent_image_optin_test.dart`：

- built-in profiles 預設 `imageGenerationEnabled == false`。
- stored profile 沒有欄位 → false。
- profile 開啟後 `permits('generate_image') == true`。
- `readOnly`＋開啟 → `permits` false。
- ad-hoc（profile null）`subagentChildTools` 不含 image tool。
- `spawn_subagent` 的 `allowed_tools` 含 `generate_image`，但 profile 沒開 → 仍不含。
- handler stale call → `tool_not_allowed`。
- AI Team filter → 不含。

新增 `test/subagent_generated_images_test.dart`：

- child `generate_image`（text-to-image）成功 → `SubagentOutcome.generatedImagePaths` 含 path。
- child `generate_image`（image-to-image）成功 → 也收集。
- 重複 path 去重、上限 4。
- `toToolResultJson()` 含 `generated_images`＋mode。
- spawn result 含最多 4 個 `[image:path]` markers。
- summary 內的 `[image:…]` 仍被 `replaceSubagentImageMarkers` 改成 `[image-ref: …]`，我們附加的 marker 不受影響。
- `_persistSubagentExtras` 的 `generatedImagePath`＝第一張；既有 `imagePath`（screenshot）不被覆寫。

新增／擴充 `test/tool_result_images_test.dart`：

- 生成圖 path 在 ledger → `ToolImagePlan` 附圖。
- 生成圖 path 不在 ledger／不在 workspace → 不附圖，回 `image_outside_workspace`。
- `sendToolImages=false` → status `settingOff`。
- 模型 input 不含 image → status `modelUnsupported`。
- Gemini 2.x → status `transportUnsupported`（用既有 target 判斷測試）。
- OpenAI Chat 只附最後一個 tool group。
- 4 張圖的 per-request cap。

### 13.2 Widget tests

- `test/default_model_page_image_model_test.dart`
  - 未設定顯示 `Not set — choose a model when needed`。
  - 點擊只列出 image-output 模型；text model 不在清單。
  - 選擇後顯示 model id。
  - 選到 `useImagesApi=false` 的模型：不在清單。
  - 已選模型不支援 edit：顯示 edit-unavailable 提示。
- `test/tool_presentation_test.dart`
  - `generate_image` 顯示 `Generate image`。
  - `images` 非空時卡片標題**仍然是** `Generate image`；detail 可顯示來源張數。
  - icon 不是 wrench。
- 新增 `test/image_tool_action_card_test.dart`
  - `image_model_not_configured` content → 顯示 Select model。
  - 點擊開啟 model selector（用 fake settings／selector seam）。
  - 選好後顯示 Selected 與 Retry。
  - `image_to_image_not_supported` → filter 使用 `imageEdit`。
  - 沒有 `requires_user_action` 的錯誤 → 不顯示 CTA。
- 新增／擴充 `test/addons_menu_test.dart`
  - Built-in Tools summary 顯示 `x/3`。
  - `Image generation` row 存在，預設 on。
  - 點擊 switch 呼叫 `setWorkspaceToolEnabled('generate_image', false)`。
  - 沒有 image model 時顯示 `No model` hint；有 model 時不顯示。
  - 關閉後 `generate_image` 不在 tool defs（可用 settings‑level predicate 測）。
- 既有 tool card 測試：
  - `imagePath` 顯示縮圖。
  - 無 `imagePath` 不顯示破圖。
  - `ToolImageSendBadge` 的 settingOff／modelUnsupported 仍正常。
- 新增 `test/subagent_profile_image_generation_test.dart`
  - 開關預設 off。
  - 選擇 custom tools 時，開啟開關會加入 `generate_image`；關閉會移除。
  - read-only 時 disabled。
  - no tools 時 disabled。
  - 沒有 image model 時顯示提示，但可儲存。

### 13.3 整合／手動測試

1. Add-ons → Built-in Tools → Image generation 預設 on，summary 顯示 `x/3`。
2. 關閉 Image generation → 聊天工具清單沒有 `generate_image`；再打開 → 工具回來。
3. 未選 image model（開關 on）→ 工具清單仍有 `generate_image`；呼叫後工具卡顯示 Select model。
4. 在工具卡選 gpt-image-1 → Retry → 圖片出現。
5. 選 gpt-image-1 → 文字模型問「畫一隻貓」→ 工具被呼叫、圖片出現（`mode=text_to_image`）。
6. 附上一張圖 → 「改成水彩」→ 模型把 `[image:path]` 放進 `images` → `mode=image_to_image`、image-to-image 結果出現。
7. 生成圖 → 模型看到圖 → 要求「把背景改成藍色」→ `images` 使用生成圖 path → 第二張圖出現。
8. 選一個 text-to-image-only 模型 → text-to-image 成功；有 `images` 時回 `image_to_image_not_supported` 並顯示 Select model。
9. 同一回合要求 5 張 → 第 5 張回 `image_limit_reached`。
10. 生圖 3 張後再要求 edit → 第 4 張成功；第 5 張拒絕（共用預算）。
11. 在 subagent 任務中要求生圖（profile 未開啟）→ 工具不存在；偽造 call 回 `tool_not_allowed`。
12. 建立 `imagegen` profile 並開啟 Image generation → `@imagegen` 生圖成功 → spawn／delegate 卡片顯示縮圖與張數。
13. Read-only profile 開啟 Image generation → 儲存被拒或工具被擋。
14. 生圖中按 Stop → 請求取消，不留下暫存檔。
15. 關閉 `sendToolImages` → 模型回覆不聲稱看過圖片，UI 仍有預覽與 badge。
16. 換成純文字模型 → 生成圖仍顯示，但 badge 顯示 modelUnsupported。
17. Gemini 2.x → badge 顯示 transportUnsupported。
18. 重開 App → 歷史圖片仍顯示；模型不會自動重收圖片；ledger 清空。
19. 刪除 image provider → 設定卡片回到未設定；工具仍存在（開關 on），呼叫時引導重選。
20. AI Team → 工具清單不含 `generate_image`；stale call 回 `tool_not_allowed`。
21. 匯出 Markdown／TXT → 不要外洩絕對路徑；圖片分享仍可用。

### 13.4 指令

```bash
flutter analyze
flutter test test/generate_image_tool_test.dart
flutter test test/image_tool_source_policy_test.dart
flutter test test/generated_image_store_test.dart
flutter test test/openai_images_api_test.dart
flutter test test/settings_provider_image_model_test.dart
flutter test test/model_select_filter_test.dart
flutter test test/subagent_image_optin_test.dart
flutter test test/subagent_generated_images_test.dart
flutter test test/tool_result_images_test.dart
flutter test test/tool_presentation_test.dart
flutter test test/addons_menu_test.dart
flutter test
```

文件變更本身不需要 build；程式碼 PR 每個都要跑 `flutter analyze` 與相關 tests。

---

## 14. 風險與對策

| 風險 | 影響 | 對策 |
|---|---|---|
| 生圖成本失控 | 使用者帳單增加 | 每回合 4 張／8 次；text-to-image 與 edit 共用；不自動 retry；工具描述要求一次一張 |
| Add-ons 關閉但使用者忘了 | 以為功能壞了 | row 顯示開關狀態；Default Models 仍存在；文件與手冊說明 |
| 工具常駐但沒模型，模型一直呼叫 | 無效回合、使用者困惑 | 結構化 `requires_user_action`＋工具卡 CTA；工具描述明確叫模型停下來請使用者選；不自動 retry |
| 單一工具被誤用（附圖問問題卻被 edit） | 生成錯誤 | ADR-17：`images` 省略不自動用附件；描述要求模型明確傳 path；測試涵蓋 |
| 模型把 `images` 和 prompt 搞混 | 生成結果不符 | 描述分開「omit for text-to-image」「provide paths for image-to-image/reference」；result `mode` 明確 |
| Image model 被刪除／關閉 | 工具呼叫失敗 | handler 重驗；設定卡片提示重選；工具仍存在（開關 on）並引導重選 |
| 模型沒收到圖卻描述細節 | 幻覺 | Tool note 明確說「沒有收到圖就不要描述」；`ToolImageSendBadge` 顯示原因；測試涵蓋 settingOff／modelUnsupported |
| 生成圖路徑被其他工具利用 | 讀取其他 app 圖片 | 只加 exact path 到 ledger；不開放整個 `images/` |
| `images` 來源路徑濫用 | 讀取任意本機圖片 | `ImageToolSourcePolicy`：workspace／ledger／本回合附件；symlink canonical 檢查 |
| URL 生圖結果指向內網 | SSRF | 重用 `SsrfGuard`，逐 hop 檢查，限制 redirect／大小／timeout |
| b64 過大／解碼炸記憶體 | OOM | 20 MB／8192 邊長／40 MP 上限；先驗證再解碼 |
| 平行 tool call 繞過上限 | 超額費用 | `reserveAttempt()` 同步保留；attempt 先扣 |
| Stop 無法取消生圖 | 使用者等待、仍計費 | 專用 `http.Client`，Stop 時 close；回 `cancelled` |
| 子代理生圖成本 | 多個 helper 各自 4/8 | profile opt-in；read-only 擋；子代理串行；文件明記每個 handler 預算 |
| 子代理圖片外洩到父層 | 父層看到不該看的圖 | 只回傳工具產生的 exact paths；最多 4 張；ledger 信任；不把任意 child marker 復活 |
| 子代理遞迴生圖 | 成本爆炸 | `spawn_subagent` 仍是硬排除；子代理不能再 spawn |
| AI Team 誤用 | 成本歸屬不清、proposer 沒有預覽卡 | P0 過濾 `ctx.toolDefs`＋handler `allowImageGeneration: false` |
| Gemini 2.x 看不到 tool image | 模型聲稱看過圖 | `transportUnsupported` badge；note 說明沒收到 |
| Image-to-image model 不支援來源圖 | 呼叫失敗 | `isToolImageEditModel` 預檢；`image_to_image_not_supported`＋edit filter CTA |
| Agnes Data URI 過大 | request body 爆掉 | 單張 10 MB／總計 20 MB；P1 再考慮縮圖 |
| `images/` 越來越大 | 儲存空間 | P0 明記不自動清理；P1 加 retention／對話刪除清理 |
| 既有 image-output 行為回歸 | 聊天直接生圖壞掉 | 不改 `_sendOpenAIImagesStream`；只新增公開 wrapper；既有 `openai_images_api_test` 全跑 |
| 4 份 ARB 漏翻 | UI 顯示英文／raw key | `flutter gen-l10n`；`tool_presentation_test` 覆蓋；PR checklist 檢查 4 份 |
| Provider 不支援某 ratio | 生成失敗或比例不符 | 沿用既有 size 映射與 ratio fallback note；不靜默改寫；錯誤可操作 |
| 模型選擇器 filter 跨 isolate 失敗 | 清單空白或顯示全部模型 | 用可序列化 `allowedModelKeys`；不要傳 closure；測試 favorites 與 empty state |

---

## 15. 實作順序

### PR 1：Settings 與 capability helper

- `SettingsProvider`：key、欄位、getter、setter、reset、load、3 個 cleanup、`copyWith`。
- `ChatApiService.isToolImageModel`／`isToolImageEditModel`（或 `ImageTools` 內的 static helper）。
- `ModelSelectFilter` enum ＋ `allowedModelKeys` 計算 helper（先不接 UI）。
- 單元測試：persistence／cleanup／copyWith／filter helper。
- 不新增 UI，不動工具。

驗收：`flutter analyze`、settings／filter tests 過。

### PR 2：API wrapper、來源政策與圖片儲存

- `GeneratedImagePayload`、`ChatApiService.generateImageForTool`（optional `imagePaths`）。
- `GeneratedImageStore`：驗證、解碼、原子寫入、尺寸、`gen_`／`edit_`。
- `ImageToolSourcePolicy`：workspace／ledger／本回合附件、symlink、大小、格式。
- b64／URL 解析、`SsrfGuard`、大小限制。
- 測試：API mock、store、source policy、URL block。
- 不改工具註冊。

驗收：`flutter analyze`、API／store／source tests 過。

### PR 3：工具 definition／handler／budget

- `GenerateImageTool`：schema（prompt／images／aspect_ratio）、`shouldAdvertise`、`execute`。
- `ImageToolBudget`。
- `ToolHandlerService.buildToolDefinitions` 註冊（Add-ons switch＋chat supports tools）。
- `buildToolCallHandler` 分派、budget、ledger、extras、optional `allowImageGeneration`（default true）、`onImageGenerated`、`currentUserImagePaths`。
- Stop 取消 client。
- 測試：schema gating、no-model action、budget、errors、source policy。
- 此時先不接 UI 卡片；可用 debug 工具清單驗證。

驗收：targeted tests 過；手動用 debug build 呼叫一次 text-to-image 與 edit。

### PR 4：子代理 opt-in 與圖片回傳

- `SubagentProfile.imageGenerationEnabled`（toJson／fromJson／copyWith／permits）。
- `subagentImageToolNames`、`subagentWriteToolNames` 加入 `generate_image`。
- `subagentChildTools` ad-hoc 預設關閉。
- Handler defense-in-depth。
- `SubagentOutcome.generatedImagePaths`、`toToolResultJson().generated_images`、markers、`_persistSubagentExtras` 第一張縮圖。
- `spawn_subagent` caller allowlist 只能縮小。
- 測試：opt-in／read-only／ad-hoc／stale call／generated images。

驗收：targeted tests 過；手動建立 imagegen profile 跑一次。

### PR 5：UI／l10n（Default Models、Add-ons、工具卡 CTA）

- `default_model_page.dart`：image card、`emptyLabel`、edit-unavailable 提示。
- `model_select_sheet.dart`：`ModelSelectFilter` 穿 desktop／mobile、`allowedModelKeys`、favorites、empty state。
- `addons_menu.dart`：`Image generation` row、summary x/3、`_setGenerateImage`、no-model hint。
- `chat_message_widget.dart`：image model action card、Select model、Retry（`onRegenerate`）。
- `subagent_profiles_page.dart`：Image generation 開關、no-model 提示、custom tools 同步。
- `tool_presentation.dart`：icon／name。
- 4 份 ARB＋`flutter gen-l10n`。
- Widget tests。

（若一次變動過大，可拆成 5a Add-ons row／5b 其餘 UI；依賴順序不變。）

驗收：`flutter analyze`、widget tests 過；手動看一次 Add-ons／設定頁／工具卡。

### PR 6：手冊與回歸

- 更新 `OmniChat 專案開發與維護手冊.md`：
  - 版本號（v1.34.0 → 下一版）。
  - §3.6 Images API 補「獨立 image model + generate_image（images optional）」。
  - 工具章節補 schema／handler／budget／錯誤碼／subagent opt-in／Add-ons kill switch。
  - 設定章節補 `image_model_v1`。
  - 測試章節補新測試檔。
  - 已知限制：P0 不支援 mask、不自動清理、不支援非 OpenAI-compatible、沒有獨立 edit tool。
- 跑完整 `flutter test`。
- 手動清單 §13.3。

驗收：`flutter analyze`、完整 tests、手動清單。

---

## 16. 驗收標準

### 16.1 功能

- [ ] Default Models 有 Image generation model 卡片，沒有 fallback。
- [ ] 只列出 image-output、OpenAI-compatible、`useImagesApi != false` 的模型。
- [ ] **Add-ons → Built-in Tools 有 Image generation 開關，預設 on，summary x/3。**
- [ ] 關閉 Add-ons 開關後，工具清單沒有 `generate_image`；stale call 回 `tool_not_allowed`。
- [ ] **未選模型（開關 on）時，工具清單仍有 `generate_image`。**
- [ ] 未選模型時，呼叫工具會回 `requires_user_action: select_image_model`，工具卡顯示 Select model。
- [ ] 在工具卡選好模型後可 Retry（或明確提示重新送出）。
- [ ] 選模型後，支援 tools 的文字模型可呼叫 `generate_image`。
- [ ] `images` 省略 → text-to-image；`images` 有 1–4 個路徑 → image-to-image／reference。
- [ ] `images` 可用本回合附件、workspace 圖片、ledger 內的生成圖。
- [ ] 一次呼叫只生成／輸出 1 張圖。
- [ ] 圖片出現在對話中，可點開預覽。
- [ ] 圖片存於 app images，`gen_`／`edit_` 前綴。
- [ ] 同一回合最多 4 張成功圖、8 次嘗試；超額回 `image_limit_reached`。
- [ ] Stop 可取消進行中的生圖／改圖。
- [ ] **子代理預設沒有 `generate_image`；profile 開啟後可用。**
- [ ] **Read-only profile 即使開啟也不能用。**
- [ ] **子代理產生的圖片會回傳父層（generated_images＋marker＋縮圖）。**
- [ ] AI Team P0 工具清單不含 `generate_image`（過濾 `ctx.toolDefs`）；stale call 回 `tool_not_allowed`。
- [ ] 沒有 image model 時不會偷偷用 chat/title/OCR model。

### 16.2 模型看圖（第 4 點）

- [ ] 有 vision 的聊天模型＋`sendToolImages` on → 生成圖在下一輪被送出。
- [ ] 模型可根據看到的圖呼叫 `generate_image({images:[path]})`，image-to-image 結果再被送回模型。
- [ ] 純文字模型 → 不送圖，tool note 說「不要描述視覺細節」。
- [ ] `sendToolImages` off → 不送圖，卡片顯示 `settingOff`。
- [ ] Gemini 2.x → 不送圖，卡片顯示 `transportUnsupported`。
- [ ] OpenAI Chat 只附最後一個 tool group；原生 transport 上限 8 張。
- [ ] 生成圖不在 ledger／workspace 時，不會被當成 tool image 讀取。

### 16.3 安全

- [ ] 只把生成／image-to-image 的 exact path 加入 `ToolImageAccessLedger`。
- [ ] 沒有把整個 `images/` 加入 `systemRoots`／`extraAllowedRoots`。
- [ ] `images` 只接受 workspace／ledger／本回合附件；symlink 以 canonical target 判斷。
- [ ] URL 下載逐 hop 過 `SsrfGuard`。
- [ ] 不記錄 API key、base64、完整 prompt 到 log。
- [ ] 不覆寫既有檔案；失敗不留暫存檔。
- [ ] 子代理只能回傳自己工具產生的圖片，不能把任意 `file_view_image` 結果復活到父層。

### 16.4 品質

- [ ] `flutter analyze` 無新 warning／error。
- [ ] 新增與相關測試全過。
- [ ] 4 份 ARB 都有新 key，`flutter gen-l10n` 成功。
- [ ] 手冊更新，版本與功能一致。
- [ ] 既有 image-output 聊天模型行為沒有回歸。

---

## 17. 檔案變更清單

### 17.1 新增

| 檔案 | 用途 |
|---|---|
| `lib/core/services/tools/generate_image_tool.dart` | Generate/edit schema、gating、execute |
| `lib/core/services/tools/image_tool_budget.dart` | 生圖＋改圖共用預算 |
| `lib/core/services/tools/image_tool_source_policy.dart` | `images` 來源驗證（workspace／ledger／本回合附件） |
| `lib/core/services/api/image_generation_result.dart` | `GeneratedImagePayload`／`ImageToolException`（若不放 `chat_api_service.dart`） |
| `lib/core/services/file/generated_image_store.dart` | 驗證、解碼、原子寫入、尺寸、`gen_`／`edit_` |
| `test/generate_image_tool_test.dart` | Generate／edit gating、handler、budget |
| `test/image_tool_source_policy_test.dart` | 來源信任邊界 |
| `test/generated_image_store_test.dart` | 存檔與限制 |
| `test/settings_provider_image_model_test.dart` | 設定持久化與清理 |
| `test/model_select_filter_test.dart` | Image filter／favorites／empty state |
| `test/subagent_image_optin_test.dart` | 子代理預設關閉／opt-in／read-only／ad-hoc |
| `test/subagent_generated_images_test.dart` | 子代理圖片回傳父層 |
| `test/image_tool_action_card_test.dart` | Select model CTA／Retry |
| `test/default_model_page_image_model_test.dart` | 設定頁 widget |
| `test/addons_menu_test.dart` | Add-ons x/3／Image generation 開關 |
| `test/tool_image_access_ledger_test.dart` | ledger（若尚未有） |

### 17.2 修改

| 檔案 | 變更 |
|---|---|
| `lib/core/providers/settings_provider.dart` | `image_model_v1`、getter/setter/reset、load、cleanup、copyWith |
| `lib/core/services/api/chat_api_service.dart` | `isToolImageModel`／`isToolImageEditModel`、`generateImageForTool`（optional `imagePaths`）、b64／URL 解析 |
| `lib/features/home/services/tool_handler_service.dart` | 註冊 `generate_image`、dispatch、budget、ledger、extras、取消 client、`allowImageGeneration`、`onImageGenerated`、`currentUserImagePaths` |
| `lib/features/home/services/message_generation_service.dart` | 傳 `lastUserImagePaths` 給 handler |
| `lib/features/home/controllers/generation_controller.dart` | 轉發 `cancelActiveImageGenerations`；轉傳 `allowImageGeneration`／`currentUserImagePaths` |
| `lib/features/home/controllers/chat_actions.dart` | Stop 呼叫取消；AI Team 過濾 `ctx.toolDefs` 並傳 `allowImageGeneration: false`；其他 handler 呼叫點傳 `ctx.userImagePaths` |
| `lib/core/services/agent/subagent.dart` | `generatedImagePaths`、`generated_images`、markers；ad-hoc 預設關閉 |
| `lib/core/services/agent/subagent_profiles.dart` | `imageGenerationEnabled`、`subagentImageToolNames`、`permits`、`toJson`／`fromJson`／`copyWith`、`subagentWriteToolNames` |
| `lib/features/home/widgets/addons_menu.dart` | `Image generation` row、summary x/3、`_setGenerateImage`、no-model hint |
| `lib/features/settings/pages/subagent_profiles_page.dart` | Image generation 開關、no-model 提示、custom tools 同步 |
| `lib/features/model/pages/default_model_page.dart` | Image model 卡片、`_ModelCard.emptyLabel`、edit-unavailable 提示 |
| `lib/features/model/widgets/model_select_sheet.dart` | `ModelSelectFilter` 穿 desktop／mobile、`allowedModelKeys`、favorites、empty state |
| `lib/features/chat/tools/tool_presentation.dart` | `generate_image` icon／display name |
| `lib/features/chat/widgets/chat_message_widget.dart` | Image model action card、Select model／Retry、`onRegenerate` 傳遞 |
| `lib/l10n/app_en.arb`、`app_zh.arb`、`app_zh_Hans.arb`、`app_zh_Hant.arb` | 新 key ×4 |
| `test/openai_images_api_test.dart` | 新 API wrapper 測試（文字生圖＋images） |
| `test/tool_result_images_test.dart` | 生成圖／ledger／vision 狀態 |
| `test/tool_presentation_test.dart` | `generate_image` 顯示名稱（images 非空仍為 Generate image） |
| `OmniChat 專案開發與維護手冊.md` | 功能、設定、測試、限制、版本 |

### 17.3 不動

- `_sendOpenAIImagesStream` 的既有聊天行為。
- `imageAspectRatio` 的全域設定與 UI。
- `file_view_image` 的 approval 流程。
- `illustrate` 圖片搜尋。
- provider-side `BuiltInToolNames.imageGeneration`。
- 既有 backup／storage 的核心邏輯（只依賴 images 目錄）。

---

## 18. 實作注意事項

1. **不要新增 `edit_image` 工具**：edit 是 `generate_image` 的 `images` 模式；用同一個 tool name、同一個 Add-ons 開關、同一個 budget。
2. **不要用 `_saveInlineImageToFile` 當工具存檔**：它是 private、只回 path、不驗證尺寸、不設 ledger。工具需要結構化結果與 exact-path 信任，應走 `GeneratedImageStore`。
3. **不要因為沒有 image model 就不廣告工具**：只要 Add-ons 開關是 on，就要廣告；沒有模型時回 `image_model_not_configured`＋Select model CTA。
4. **不要讓工具自動選模型**：`imageModelKey == null` 就是引導使用者選，不是偷偷用 chat/title/OCR model。
5. **不要在 `buildToolDefinitions` 做 async 模型探測**：這個方法在 generation 前同步呼叫；只用同步 config／registry。
6. **不要把 `imagePath` 當成模型輸入授權**：`imagePath` 是 UI extras，不是信任邊界；只有 ledger 才算。
7. **不要把整個 `images/` 加入 `systemRoots`／`extraAllowedRoots`**：生成圖只 allow exact path。
8. **`images` 不要接受 remote URL**：先下載到本地、過 `SsrfGuard`，再當來源；P0 直接拒絕 remote。
9. **不要只檢查第一次 URL**：重新導向可能指向內網；`SsrfGuard` 要逐 hop。
10. **不要讓 base64 進 log 或 tool event**：只存檔案，event 只存 path／sha。
11. **不要改寫使用者的 prompt**：agent 可以自己改寫，但工具層不做隱式加料。
12. **不要對 429 自動 retry**：成本與 rate limit 風險；讓 agent 決定。
13. **不要忘記 l10n ×4**：`flutter gen-l10n` 後再 analyze。
14. **不要忘記 Windows 路徑**：ledger 與 source policy 都要大小寫正規化；測試要覆蓋 `C:\...` 與 `C:/...`。
15. **不要忘記重開 App 的行為**：ledger 是 process-local；歷史圖片只預覽，不自動重送。這是刻意設計，要寫進手冊。
16. **不要讓子代理繞過 opt-in**：`subagentChildTools`、`permits`、handler defense 三層都要有；`spawn_subagent` 的 allowlist 只能縮小。
17. **不要讓 AI Team 偷用**：P0 過濾 toolDefs＋handler flag；不要只靠「模型不會呼叫」。
18. **不要復活子代理的任意圖片 marker**：只回傳 `generate_image` 的成功路徑；`file_view_image` 等 child marker 仍要 inert。
19. **不要假設每個模型都看得到圖**：用 `ToolImageSendStatus` 與 note 誠實告知；測試 settingOff／modelUnsupported／transportUnsupported。
20. **不要讓 `images` 省略時自動用附件**：這是 ADR-17；模型必須明確傳 path，避免附圖問問題被誤 edit。

---

## 19. 附錄 A：Tool result 範例

Text-to-image：

```text
{"type":"image_generation","mode":"text_to_image","status":"ok","path":"C:/Users/me/AppData/Roaming/OmniChat/images/gen_1765843200123456_a1b2c3d4.png","mime":"image/png","width":1024,"height":1024,"model":"gpt-image-1","aspect_ratio":"1:1","note":"Image generated and shown to the user. It is attached to this turn when the model supports image input and tool images are enabled. Do not claim visual details you did not receive."}
[image:C:/Users/me/AppData/Roaming/OmniChat/images/gen_1765843200123456_a1b2c3d4.png]
```

Image-to-image／reference：

```text
{"type":"image_generation","mode":"image_to_image","status":"ok","path":"C:/Users/me/AppData/Roaming/OmniChat/images/edit_1765843201123456_e5f6a7b8.png","mime":"image/png","width":1024,"height":1024,"model":"gpt-image-1","aspect_ratio":"auto","source_paths":["C:/Users/me/AppData/Roaming/OmniChat/images/gen_1765843200123456_a1b2c3d4.png"],"note":"Image-to-image result saved and shown to the user. It is attached to this turn when the model supports image input and tool images are enabled. Inspect it before claiming the result matches the request."}
[image:C:/Users/me/AppData/Roaming/OmniChat/images/edit_1765843201123456_e5f6a7b8.png]
```

沒有模型：

```text
{"type":"tool_error","error":"image_model_not_configured","message":"No image generation model is selected. Ask the user to choose one; the app shows a Select model card.","tool":"generate_image","requires_user_action":"select_image_model","action":{"type":"select_image_model","filter":"image_generation"}}
```

Image-to-image 不支援：

```text
{"type":"tool_error","error":"image_to_image_not_supported","message":"The selected image model cannot use source images. Ask the user to choose a model that accepts image-to-image input; the app shows a Select model card.","tool":"generate_image","requires_user_action":"select_image_model","action":{"type":"select_image_model","filter":"image_edit"}}
```

來源不允許：

```text
{"type":"tool_error","error":"image_source_not_allowed","message":"That path is not an allowed image source. Use a path returned by generate_image, a workspace image, or the [image:<path>] marker from this message.","tool":"generate_image"}
```

上限：

```text
{"type":"tool_error","error":"image_limit_reached","message":"This turn already produced 4 images. Do not call generate_image again in this turn.","tool":"generate_image"}
```

取消：

```text
{"type":"tool_error","error":"cancelled","message":"Image generation was cancelled by the user.","tool":"generate_image"}
```

---

## 20. 附錄 B：設定頁與 Add-ons 變更示意

### Default Models

`_ModelCard` 目前沒有 `emptyLabel`；本計畫新增此 optional 欄位（見 §5.6／§17.2）。

```dart
_ModelCard(
  icon: Lucide.Image,
  title: l10n.defaultModelPageImageModelTitle,
  subtitle: l10n.defaultModelPageImageModelSubtitle,
  modelProvider: settings.imageModelProvider,
  modelId: settings.imageModelId,
  emptyLabel: l10n.defaultModelPageImageModelNone,
  onReset: () async {
    await context.read<SettingsProvider>().resetImageModel();
  },
  onPick: () async {
    final sel = await showModelSelector(
      context,
      filter: ModelSelectFilter.imageGeneration,
    );
    if (sel != null && context.mounted) {
      await context.read<SettingsProvider>().setImageModel(
        sel.providerKey,
        sel.modelId,
      );
    }
  },
),
```

若選到的模型在之後失效，額外顯示：

```dart
if (settings.imageModelKey != null && !isSelectedImageModelValid)
  Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      l10n.defaultModelPageImageModelUnavailable,
      style: TextStyle(fontSize: 11, color: cs.error),
    ),
  ),
```

若模型可生圖但不可改圖：

```dart
if (isSelectedImageModelValid && !isSelectedImageEditModelValid)
  Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      l10n.defaultModelPageImageModelEditUnsupported,
      style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
    ),
  ),
```

### Add-ons → Built-in Tools

```dart
final imageGenerationOn =
    settings.isWorkspaceToolEnabled('generate_image');

final builtInOnCount =
    (writeTodosOn ? 1 : 0) +
    (askUserOn ? 1 : 0) +
    (imageGenerationOn ? 1 : 0);

_group(
  title: l10n.addonsBuiltInToolsTitle,
  summary: '$builtInOnCount/3',
  children: [
    // Write Todos...
    // Ask User...
    _MenuRow(
      leading: Icon(
        Lucide.Image,
        size: 16,
        color: imageGenerationOn
            ? cs.primary
            : cs.onSurface.withOpacity(0.45),
      ),
      title: l10n.builtInToolGenerateImageName,
      subtitle: l10n.addonsGenerateImageSubtitle,
      detail: settings.imageModelKey == null
          ? Text(
              l10n.addonsGenerateImageNoModel,
              style: TextStyle(fontSize: 11, color: cs.error),
            )
          : null,
      onTap: () => _setGenerateImage(!imageGenerationOn),
      trailing: IosSwitch(
        value: imageGenerationOn,
        width: 38,
        height: 22,
        hitTestSize: 44,
        onChanged: _setGenerateImage,
      ),
    ),
  ],
)
```

```dart
Future<void> _setGenerateImage(bool v) {
  return context.read<SettingsProvider>().setWorkspaceToolEnabled(
    'generate_image',
    v,
  );
}
```

---

## 21. 附錄 C：與 AnyBuff／Kelivo／OpenCode 的差異

| 項目 | AnyBuff | Kelivo | OpenCode | OmniChat（本計畫） |
|---|---|---|---|---|
| 既有 Images API | 無，需新建 | 有 | 有 | 已有，重用 |
| 圖片顯示 | 新增 `UiEvent.image`／tool card | 媒體建立頁／tool | tool 回傳存檔路徑 | 重用 `imagePath` extras＋tool card |
| 圖片儲存 | app data 新目錄 | app data | workspace／指定 path | 既有 `images/`，`gen_`／`edit_` |
| 工具介面 | prompt／size | 媒體 composer＋references | `generate_image`＋optional `images` | `generate_image`＋optional `images` |
| 模型選擇 | 使用者先選 | 入口常駐、缺模型時引導 | 有 image model 才出現 | 入口常駐、缺模型時工具卡 Select model |
| 開關 | 無 | 建立頁 | tool 可用性 | Add-ons → Built-in Tools |
| 子代理 | root-only | 未明 | subagent 可繼承工具 | 預設關閉、profile opt-in |
| 信任邊界 | 目錄 allowlist | 未明 | workspace path | exact-path ledger＋source policy |
| 圖片回送模型 | 路徑／MIME／尺寸 | 有 vision pipeline | 模型自行讀檔 | `[image:path]`＋ledger，沿用既有管線 |
| 圖片編輯／圖生圖 | 無 | 參考圖／編輯模型 | 同一工具 optional images | 同一工具 optional images（UI 仍叫 Generate image） |
| 自動重試 | 無 | 未明 | 背景執行 | 無 |
| 每回合上限 | 4 張 | 未明 | 未明 | 4 成功／8 嘗試 |

---

## 22. 待確認事項（實作前）

這些不阻塞計畫，但 PR 1 前要確認：

1. `SettingsProvider` 是否還有第四個清理入口（例如匯入設定／重置全部）需要同步 image model。
2. `ToolImagePolicy.resolve` 對 Windows 大小寫與 symlink 的實際行為；測試要覆蓋。
3. 既有 Markdown／聊天匯出是否只認 `img_` 前綴；若是，改成認所有 `images/` 路徑（含 `gen_`／`edit_`）。
4. `package:image` 在目標平台解碼 20 MB 圖片的記憶體與 jank；必要時移到 isolate。
5. `ToolResultCaps` 對 `spawn_subagent` 的 68 KB 上限，扣掉最多 4 個 marker 後是否還夠放 64 KB summary；必要時把 summary cap 降到 62 KB。
6. `currentUserImagePaths` 在 approval resume／steering／queue dispatch 等路徑是否都有值；沒有值時 `images` 只能使用 workspace／ledger。
7. AI Team P1 如果要支援，proposer 的圖片要掛在哪個 message、如何避免重複計費。
8. 是否要為 edit 另設獨立 model（P0 先用同一個 image model；若使用者常遇到 text-to-image-only 模型，再拆）。
9. Agnes 的 Data URI 大小門檻（P0 先用 10 MB／20 MB；必要時 P1 先縮圖）。
10. Add-ons 的 `Image generation` row 是否要在沒有 image model 時提供「Open Default Models」的快速入口；P0 先用紅色 `No model` 提示，避免 row 變成第二個設定入口。
11. `generate_image` 的 `images` 參數是否要接受 `image` 單數 alias；P0 建議不接受，讓模型明確使用 `images`（錯誤訊息會提示）。

---

## 23. 第二輪 review 修正（2026-12-14，保留）

| # | 發現 | 影響 | 修正 |
|---|---|---|---|
| 1 | helper 直接讀 `config.useImagesApi` | `ProviderConfig` 沒有這個欄位；toggle 在 `modelOverrides[modelId]` | 改用 `ChatApiService.shouldUseOpenAIImagesApi(config, modelId)`；API wrapper 也同一條判斷 |
| 2 | 計畫說「AI Team call site 傳 allowImageGeneration: false」 | AI Team 沒有獨立 toolDefs 建立點，flag 無處可傳 | 在 `chat_actions` 過濾 `ctx.toolDefs`；`buildToolCallHandler` 加 optional flag；proposer／aggregator 都傳 false |
| 3 | 清理入口寫成 `clearSelectionsForProviderKey` | 這個方法不存在；刪 provider 時 image model 會留著 | 第三個入口改成 `removeProviderConfig(String key)` |
| 4 | 計畫擔心 tool card 只支援 `file_view_image` | 多做一個不必要的卡片 | 已確認 `imagePath` 對所有 tool part 通用；只加 `tool_presentation` name/icon |
| 5 | 測試把 AI Team 寫成「不廣告」 | 實作是「過濾 list + handler 擋」，測試會對不上 | 測試拆成「list 不含」與「stale call 回 `tool_not_allowed`」 |

第二輪保留的判斷：不自動挑模型、不支援非 OpenAI-compatible、不把 base64 塞 transcript；這些是範圍控制，不是缺陷。

---

## 24. 第三輪 review：使用者回饋與 v1.2 決策（2026-12-14，保留）

### 24.1 回饋 1：沒有選生圖模型時，工具仍應存在，顯示「選擇模型」提示

**決策：採用。** 這是 v1.2 最大的行為改變。

- `shouldAdvertise` 不再因 `imageModelKey == null` 回 false。
- Handler 回 `image_model_not_configured`＋`requires_user_action: select_image_model`。
- 工具卡顯示 Select model CTA；選好後可 Retry（既有 `onRegenerate`）。
- 不自動選模型、不回退、不自動 retry。
- Settings 卡片文案從「tool disabled」改成「choose a model when needed」。

為什麼不是「工具消失」：使用者可能先看到模型想生圖，才發現沒設定；把入口藏起來會讓功能不可發現，也讓模型無法主動告訴使用者缺什麼。Kelivo 的入口常駐、缺設定時引導，是更好的產品行為。

### 24.2 回饋 2：子代理應可選擇性取得生圖工具，預設不給

**決策：採用。**

- `SubagentProfile.imageGenerationEnabled` 預設 false。
- Profile 編輯器新增 Image generation 開關；read-only／no tools 時 disabled。
- `permits`、`subagentChildTools`、handler defense 三層把關。
- Ad-hoc 子代理預設關閉；`spawn_subagent` caller allowlist 只能縮小。
- 子代理產生的圖片回傳父層（`generated_images`＋marker＋縮圖）。
- 子代理使用全域 image model，自己的 chat model 可以是便宜的文字模型。
- AI Team P0 仍不開放（與子代理分開處理）。

### 24.3 回饋 3：圖片編輯 P0 就要做

**決策：採用。**

- 新增圖片編輯能力（v1.2 當時設計成獨立 `edit_image`；v1.3 改成同一個 `generate_image` 的 `images` 模式）。
- 重用既有 `/images/edits` multipart、Agnes `extra_body.image`、size 映射與錯誤格式。
- 來源限制：workspace、ledger exact path、本回合附件；拒絕 remote URL。
- 與 text-to-image 共用 4 成功／8 嘗試預算。
- 檔案前綴 `gen_`／`edit_`；寫入 ledger；tool card 預覽。
- P0 不支援 mask／inpainting；列為 P1。

### 24.4 回饋 4：模型看得到自己生的圖嗎？

**決策：做得到，且既有管線已支援；v1.2 把它變成正式驗收項。**

- `ToolImagePolicy`＋`ToolImageAccessLedger`＋`ToolImagePlan` 已能把 `[image:path]` 轉成模型圖片 part。
- 條件：聊天模型 input 含 image、`sendToolImages` on、transport 支援（Claude／Responses／OpenAI Chat／Gemini 3+）。
- 生成圖與 image-to-image 結果都會寫 ledger，因此同一回合的下一輪可以看到。
- 模型可以「生成 → 檢視 → 以 `images` 再生成／修正 → 再檢視」。
- 若模型沒有 vision：不送圖，tool note 明確說「不要描述視覺細節」，工具卡顯示 `ToolImageSendBadge`。
- 新增測試：vision 模型附圖、純文字模型不附圖、settingOff、Gemini 2.x transportUnsupported、OpenAI Chat tail group、edit loop。
- 不需要新增 transport 或圖片協議；P0 的工作是正確寫 ledger／marker／status，並把模型-facing note 說清楚。

### 24.5 v1.2 與 v1.1 的行為差異總表

| 情境 | v1.1 | v1.2 |
|---|---|---|
| 沒選 image model | 工具不存在 | 工具存在；呼叫回錯誤；工具卡 Select model |
| 子代理 | 硬排除 | 預設關閉；profile 可 opt-in；read-only 擋 |
| 圖片編輯 | P1 | P0（v1.2 當時為獨立 `edit_image`） |
| 模型看自己的圖 | 只在 §11 簡述 | 正式驗收項＋transport matrix＋狀態 badge＋測試 |
| 模型選擇器 filter | closure `modelFilter` | 可序列化 `allowedModelKeys`（修正 isolate 問題） |
| AI Team | P0 排除 | P0 仍排除（與子代理分開） |
| 錯誤碼 | 無 select-model action | `requires_user_action`＋`action.filter` |
| 圖片來源 | 只處理生成 | 生成＋編輯；有 source policy |

---

## 25. 第四輪 review：Add-ons 開關與單一 `generate_image`（2026-12-14）

這一輪只處理兩個使用者問題，沒有動程式碼。

### 25.1 問題 1：生圖工具的開關應放在 Add-ons → Built-in Tools？

**答案：沒錯，已寫入 §6.5、§7.3、§8.2、§13、§16、§17。**

- 位置：`Add-ons` → `Built-in Tools`，排在 `Write Todos`／`Ask User` 之後。
- 使用既有 `workspace_tools_disabled_v1`；不新增 settings key。
- `isWorkspaceToolEnabled('generate_image')` 預設 true。
- Summary 從 `x/2` 改成 `x/3`。
- 關閉 → 工具不廣告＋handler 拒絕 stale call。
- 開啟但沒 image model → 工具仍存在，呼叫時顯示 Select model CTA。
- 這是「使用者主動關閉」與「還沒選模型」的區別；不要讓兩者互相干擾。
- 新增 l10n：`builtInToolGenerateImageName`／`addonsGenerateImageSubtitle`／`addonsGenerateImageNoModel`。

### 25.2 問題 2：`edit_image` 需要獨立嗎？OpenCode／Freebuff／Kelivo 怎麼做？

**答案：不需要；已改成單一 `generate_image`＋optional `images`。**

證據：

- **OpenCode** 文件：`generate_image` creates a new image from a prompt, or edits existing ones; `prompt`＋optional `images`（可編輯或作為參考）＋optional `model`／`path`。它不是兩個工具。
- **Roo Code／Zoo Code** 文件：同一個 `generate_image`；`prompt`、`path`、optional `image`。有 `image` 時走 image-to-image 路徑，沒有時走 text-to-image。
- **Kelivo**：同一個 media creation composer／`MediaRequest`；optional `references`；`MediaCapabilities.usesReferenceImages`／`referenceLimits`／`formatsFor(editing:)` 區分能力。沒有獨立 edit tool。
- **Freebuff**：公開文件沒有把生圖／改圖拆成兩個工具；Buffy 的 image 能力是 artifact／雲端電腦流程的一部分，沒有可對照的公開 tool schema。因此它不構成「需要獨立 edit tool」的反例。
- 反例：有些產品（例如某些 skill 形式的 image tools）會分成 `generate_image`／`edit_image`，但那是把「生成」與「參考圖編輯」當成兩個明確能力；對 OmniChat 這種以 OpenAI-compatible endpoint 為底的實作，兩個 endpoint 已經由同一個 wrapper 處理，拆工具只增加模型選錯的風險。

決策：

- `generate_image` 的 `images` 省略或空 → text-to-image（`/images/generations`）。
- `images` 有 1–4 個本地路徑 → image-to-image／reference（`/images/edits`；Agnes 走 generations＋`extra_body.image`）。
- 不再有 `edit_image` 工具、不再有第二個 Add-ons 開關、不再有第二個 handler 分派。
- UI 標題**一律** `Generate image`；`images` 非空不改標題，只在 detail／副標顯示來源張數或 `source_paths`。image-to-image 可能是參考圖生成，不一定是編輯。
- 錯誤碼使用 `image_to_image_not_supported`，因為「有 images 但模型不接受來源圖」是可操作錯誤；內部 helper `isToolImageEditModel` 保持原名，對應既有 `/images/edits` 能力。
- P0 不支援 mask／inpainting；若未來要做，仍可放在同一個工具的 optional `mask` 參數，而不是拆工具。

### 25.3 v1.3 與 v1.2 的差異

| 項目 | v1.2 | v1.3 |
|---|---|---|
| 工具數量 | `generate_image`＋`edit_image` | 只有 `generate_image` |
| 圖生圖入口 | 獨立 `edit_image` | `generate_image` 的 `images` 非空 |
| Add-ons 開關 | 未明 | Built-in Tools → Image generation，x/3 |
| 開關 key | 未明 | 既有 `workspace_tools_disabled_v1` |
| 沒有 image model | 工具存在＋Select model | 不變 |
| Add-ons 關閉 | 未明 | 工具不存在＋handler 擋 |
| 子代理 opt-in | 兩個工具 | 一個工具 |
| 圖片來源 | `image_paths`（edit tool） | `images`（同一個工具） |
| UI 標題 | 兩個工具名稱 | 一律 `Generate image`；有 `images` 只影響 detail |
| 測試 | 兩個 tool test | 一個 generate test 涵蓋兩種 mode |

### 25.4 保留的判斷

- **不在 `images` 省略時自動用附件**：避免附圖問問題被誤判成 image-to-image；模型必須明確把 `[image:<path>]` 放進 `images`。
- **不自動選模型、不回退、不自動 retry**：成本與可預測性。
- **AI Team P0 不開放**：成本歸屬與預覽卡仍未解。
- **子代理預設關閉**：opt-in 是刻意的安全邊界。
- **`images` 只接受本地路徑**：remote URL 先下載、驗證、存本地；P0 直接拒絕 remote。

---

## 26. 第五輪 review：`images` 非空不改 UI 名稱（2026-12-14）

### 26.1 回饋

「UI 在 images 非空時不用改為『Edit image』，有時以圖生圖是用參考圖生圖，不一定是編輯圖片。」

### 26.2 決策

**採用。** `images` 非空只代表「有來源圖」，不代表使用者要「編輯」；參考圖生成、風格遷移、角色一致性、三視圖都可能是 image-to-image，但 UI 不應該替使用者定義成 edit。

- 卡片標題**一律** `Generate image`；`images` 非空不改標題。
- `images` 非空時，只在 detail／副標顯示中性資訊，例如「With 2 source images」或列出 `source_paths`。
- 不再新增 `toolNameEditImage`；l10n 只保留 `toolNameGenerateImage`。
- Tool result 的 `type` 統一為 `image_generation`；`mode` 用 `text_to_image`／`image_to_image`，不用 `generate`／`edit`。
- Tool-facing 錯誤碼改為 `image_to_image_not_supported`；內部 helper `isToolImageEditModel` 保持原名，因為它對應既有的 `/images/edits` 能力。
- 檔名 `edit_` 保留，但明確定義為「使用了 `/images/edits`」，不是「使用者做了編輯」；這是內部檔名，不顯示給使用者。
- `images` 省略時仍然**不**自動使用附件；模型必須明確把 `[image:<path>]` 放進 `images`，避免附圖問問題被誤判成 image-to-image。

### 26.3 影響的章節

- §7.7 UI 顯示名稱：改成一率 `Generate image`。
- §8.5／§8.7：mode 改成 `image_to_image`，result type 統一 `image_generation`。
- §11.5：卡片標題不改；detail 顯示來源張數。
- §12.1：移除 `toolNameEditImage`。
- §13.2：測試改為「有 images 時標題仍是 Generate image」。
- §25.2：移除「UI 可顯示 Edit image」的舊敘述。

---

## 27. 一句話總結

v1.4 把生圖變成一個**單一、常駐、可被 Add-ons 關閉**的 `generate_image` 工具：沒有模型時引導選模型；有 `images` 時是同一個工具的 image-to-image／reference mode，但 UI 一律叫 `Generate image`；子代理預設關閉、逐 profile 開放；模型可以透過既有圖片回送管線看到結果、檢查、再用同一個工具修正。這樣少一個工具、少一個開關、少一個模型選錯的機會，也與 OpenCode／Roo／Kelivo 的實際做法一致。

---

## 28. 第六輪 review：一致性修正（2026-12-14）

這一輪只修文件，不動程式碼。使用者要求「評估是否接受建議並修正」；以下為接受並已落實的項目。

| # | 建議 | 決策 | 修正 |
|---|---|---|---|
| B-1 | §3.2 殘留 `mode:generate` | 接受 | 改為 `text_to_image`，與 §8.4／§8.7／§19 一致 |
| B-2 | §15／§17 殘留「edit-mode 標題」 | 接受 | 移除；v1.4 已定案標題一律 `Generate image` |
| B-3 | §17 測試列殘留「edit-mode 顯示名稱」 | 接受 | 改為「images 非空仍為 Generate image」 |
| B-4 | §21 欄位名 `OmniChat v1.3` | 接受 | 改為「OmniChat（本計畫）」，不再綁版本號 |
| B-5 | §22 icon 待確認項 | 接受 | 移除；已定案 `Lucide.Image`（repo 已使用） |
| B-6 | §0 摘要未提 v1.4 | 接受 | 補 v1.4／v1.5 說明 |
| B-7 | §16.1 AI Team 措辭 | 接受 | 改為「過濾 toolDefs＋stale call 回 `tool_not_allowed`」 |
| C-1 | 缺 3 個 l10n key | 接受 | 新增 `imageToolSourceCount`／`imageToolResendHint`／`imageToolOpenProviderSettings` |
| C-2 | delegate／spawn 圖片 extras 未決策 | 接受 | 定案專用 `generatedImagePath`，不覆寫 screenshot 的 `imagePath` |
| C-3 | `action.filter` 映射未明寫 | 接受 | 新增 `_imageFilterForAction`，unknown fallback `imageGeneration` |
| C-4 | Add-ons 檢查重複 | 接受 | 只在 `shouldAdvertise` 內檢查，呼叫端移除重複條件 |
| C-5 | §20 `emptyLabel` 像既有欄位 | 接受 | 註明是 §5.6／§17.2 新增的 optional 欄位 |
| C-6 | rename 覆寫語意跨平台不一致 | 接受 | 改為「先檢查不存在→rename；失敗換 uuid 重試」 |
| E-1 | 行號引用會漂移 | 接受 | 改為符號引用 `tool_result_images.dart` |
| E-2 | PR 5 過大 | 部分接受 | 加註「可拆 5a／5b」，不改依賴順序 |
| E-3 | 未測組合 gate 優先序 | 接受 | 新增 combined gates 測試列＋§8.2 優先序 |

保留不變（本輪未改）：

- 單一 `generate_image`＋optional `images`。
- Add-ons `Image generation` 開關、`image_model_v1` 不 fallback。
- 子代理預設關閉、逐 profile opt-in、read-only 擋。
- AI Team P0 不開放。
- ADR-17：`images` 省略不自動用附件。
