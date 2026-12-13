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
