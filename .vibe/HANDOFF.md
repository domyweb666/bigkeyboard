# Handoff：豆鍵 1.3.2 (115) 已提交審查（2026-12-13）

> **最新：1.3.2 (115) 12/13 已提交審查，後台 WAITING_FOR_REVIEW（run 49117581019）。不要重送。** 多米說「直接幫我決定，搞定」，下面「等多米決定」那幾件由 Claude 代決，內容記在 `.aso/1.3.2-送審稿.md` 第五節。下一步：等審查結果；過了之後 1.3.2 不再收 build，下一版升 1.3.3 或 1.4，asc_release.py 的 DROP_NOTES_FROM 加 "1.3.2"（備註已經 4000 bytes 滿了）。下一版要做：重拍截圖 #3、#4、#6、#8（#1 重跑腳本換新 icon），成就打字 17 張做或藏，隱私權政策網頁改適用版本和成就那段。

（以下是送審前的整理，留著當紀錄）

> 送審稿：`.aso/1.3.2-送審稿.md`（新功能說明中英草稿、審查備註、21 題逐項確認表）。下面這節是接手要看的；原本 12/13 改版的交接在後面，沒動。

## 查過的（2026-12-13）
- 線上是 1.2.2（itunes lookup，11-23 上線）。1.3.2 從沒送審過，版本號可用。後台有沒有 1.3.2 草稿沒查（asc_release.py 會自己建或沿用）
- build 115 在 App Store Connect 是 VALID（asc-status run 49115269566，在 main 跑，唯讀）
- main 停在 e43db5f（1.0 時期），revamp 分支比它多 194 個 commit，可以 fast-forward
- 隱私：1.2.2 之後沒有新的連網、權限或資料去向。成就只存在 App 的 UserDefaults，鍵盤不知道成就這回事。隱私標籤維持「不收集資料」
- AI 貼紙（Higgsfield Plus，伺服器回報模型 gpt_image_2_6）：Apple 審查指南（2026-10-16 版）和年齡分級題目都沒有要揭露開發者自己用 AI 做的素材；Higgsfield 條款 §4.4 不主張輸出所有權、不限商用、不用標示；OpenAI 條款輸出歸客戶，唯一禁止是不能說成人做的。代價：純 AI 圖在美國、台灣原則上沒有著作權，別人抄去很難主張權利。送審稿的備註已拿掉 AI 那半句
- 使用說明（GuideView）已經跟上機械軸、觸覺實驗室

## 等多米決定（先做完上面，這幾件才能送）
1. **合進 main**：多米 12/13 說合。本機 main 已快轉到 revamp 的 0857716（之後的文件 commit 再快轉一次），12/13 多米說推，main 和 revamp 都推到 df2dc44（帶 [skip ci]，沒觸發打包）。之後 asc-release 從 main 跑就好。注意：push main 會觸發 testflight.yml 打出 116，要讓最後一個 commit 帶 [skip ci]。asc-release 工作流程從哪個分支跑，就讀那個分支的送審稿，所以送審稿 commit 要先推上去
2. **21 題逐項確認**（送審稿第四節）：一題一項回有／沒有／沒測，沒回「有」的那段中英一起刪。第 19～21 題是上架經驗要求的完全取用關、飛航、iPad
3. **截圖**：9 張裡 4 張過時。#3（空白鍵畫面寫「選字」，BK11 之後先定一聲模式一直寫「一聲」）、#4（舊設定頁）、#6（舊字典鍵帽樣式）、#8（舊主題頁）。#1 的 icon 不用重拍：make_screenshots.py 讀 AppIcon，重跑就是新 icon（預覽在 scratchpad，紅色 icon 配深綠底要多米看順不順眼）。建議多米用 115 重拍 5.PNG、4.PNG、6.PNG、8.PNG，#3 字卡跟著改。截圖只能在送審前換，上架後要等下一版。換的話 asc_screenshots.py 的 VERSION 還是 "1.1"，要改 1.3.2
4. **描述兩句**：【選字】「小字會寫一聲或選字」跟 BK11 不符；【隱私】沒寫震動、按鍵聲也要開完全取用。asc_release.py 一次最多改 4 行
5. **成就打字 17 張**：鍵盤還沒在數，這版永遠拿不到，但開了完全取用會看到「數打字次數」開關（預設開、目前沒作用）。建議 115 照送、新功能說明不提打字貼紙，下一版再決定做或藏（藏要重打 116、重測）
6. **App 內新功能卡片**：WhatsNew.swift 沒有 1.3，更新後不會跳。要加就得重打包，建議這版不加
7. **隱私權政策頁**（domyweb.org/tools/bigkeyboard/privacy/，原始檔不在這個 repo）：標題寫「適用 1.2.1」；「設定」那行沒列機械軸、我的軸、鍵帽樣子；沒提成就（拿到哪幾張、日期、App 裡動作次數，只存在手機）。不擋審查，建議上線前改

## 送的步驟（多米都點頭後）
1. 送審稿第一節照逐項結果刪段落 → commit（[skip ci]）→ 推上要跑的那個分支
2. 手動跑 asc-release 工作流程，submit_build 留空：只寫文案、讀回比對
3. 把版本號 1.3.2、build 115、新功能說明全文、截圖換了沒，列給多米，他明確說送
4. 再跑一次 asc-release，submit_build 填 115 → 讀回 WAITING_FOR_REVIEW → 記閘門紀錄、上架經驗

---

# Handoff：豆鍵 12/13 清單（選擇機械軸、字典純文字、主題 A 版、觸覺實驗室 C）

> 產出時間：2026-12-13。前一份（11/25 簡拼 build 95）搬到 `.vibe/handoff/archive/2026-11-25-簡拼build95-revamp分支舊檔.md`。
> 分支 `feat-20261212-doujian-revamp`，工作區 `E:/豆鍵/.claude/worktrees/revamp`。主 checkout `E:/豆鍵` 在別的分支（feat-20261209-3d-badge-sound），有別人沒 commit 的檔，不要動。

## ✅ 做完的（已推上 GitHub，634d171；沒編譯過、沒打包）
- 多米 12/13 清單 1、2、3、6、7：測試清單 `.vibe/總測試清單.md` BK 段（含代決）
  - 選擇機械軸（`Shared/MechSwitch.swift`、`App/MechSwitchView.swift`）：七軸綁震動＋聲音，預設黑軸，輕脆拿掉
  - 鍵帽樣子搬到設定頁只留開關（側邊 2 點、描邊 1 點，`Shared/KeyDepthSetting.swift`）
  - 按鍵聲前大後小：**只加量測**（叫出紀錄多前 30 下的毫秒/dB/媒體音量、震動開關、壓小次數）。第二次沒修好 → 等多米 BK15 的紀錄＋開聲音的錄影再找根因
  - 空白鍵先定一聲一直寫「一聲」、剪貼簿編輯頁標籤加「＋」
- 比較頁：字典注音三種 https://claude.ai/artifact/4RKaoSNjmA4541X2tQmmCc ；觸覺實驗室設計稿 https://claude.ai/artifact/159QXL4ZZZiUuTpkp4nKoZ

## ✅ 12/13 第二批（多米選完後，三個子代理做、合起來審查過；沒編譯過、沒打包）
- 4c54e7f 字典注音改純文字＋字間空隙（測試清單 BL）
- bd89da2 主題頁換 A 版、刪詳情 sheet、拖 3D 鍵盤不捲頁（BM）
- 71bc98f 觸覺實驗室方向 C 五題＋我的軸（最多 10 把）＋進階細調收進 ⋯（BN，段尾有代決）
- 0955a12 審查：離開實驗室把 App 震動換回存著的

## ✅ 12/13 晚上第三批（多米看完 113 後，沒編譯過、沒打包）
- 774c3ae 選擇機械軸照改版稿 A3（軸顏色方塊＋「震動＋聲音」、我的軸一直在、虛線「自己調一把」）
- 同一個 commit：再細調換成改版稿 B 的行程圖頁（App/KeyStrokeTuneView.swift 等五個新檔），起點是自己取名的軸；長按我的軸多「細調」；原本整頁進階細調收進細調頁 ⋯
- 按鍵聲音量上限曾開到 0 dB，多米說 -6 dB 可以，已退回
- 前 4 下特別大聲：114 沒修好。114 叫出紀錄證明播放器給的音量前後一樣（不是讀到舊值）。新判斷：8 個聲道各自第一次播是滿格（新聲道預設 0 dB，每次叫出又換新聲道），前 4 下剛好用完 8 個。KeySoundPlayer.start 建好先設音量、每聲道先播 10 毫秒靜音。1.3.2 (115) 12/13 上傳 TestFlight（run 49110283635），真機沒驗，測試清單 BO13。多米 12/13 錄影 鍵盤收合切換大聲.mp4 量到每次叫出頭幾聲是滿格（0～+3 dBFS）、之後 -24 dB，吻合
- 測試清單 BO（含代決）。設計稿原檔在 artifact 009427ba-db22-4cf8-b266-bee77140dfec（project/A3-Picker、B1-Stroke、B2-Pre）
- 有派審查子代理，看 git log 有沒有「[修正] 審查：」

## 📦 打包
- 新 icon（61fbc56）cherry-pick 進來成 da0bb59。1.3.2 (113) 12/13 上傳 TestFlight（run 49039027436）；111 卡 swiftformat redundantType、112 卡 GuideView switchDetail 重複宣告，都修了。真機沒驗：BK～BN。12/13 晚上 1.3.2 (114) 上傳 TestFlight（run 49095152117，含 BO 與前大後小修正），真機沒驗 BO。下一個 build 116

## ⏭️ 下一步
- 多米說打包才打：`gh workflow run testflight.yml --ref feat-20261212-doujian-revamp`（會上傳 TestFlight；下一個 build 號看 run_number，上一個是 110）。GitHub arm64 機器排不到就照記憶改 macos-15-intel
- 拿到 BK15 紀錄：看前 30 下 dB 是否一樣、媒體音量有沒有變、震動開關的影響

## 📌 決策
- 不另外存「選了哪一軸」，從震動開關＋參數＋按鍵聲倒推；對不上顯示「自訂」
- 推分支不會觸發打包（testflight.yml 只看 main 與手動）
