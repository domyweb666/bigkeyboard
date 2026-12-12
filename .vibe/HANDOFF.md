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

## 🚧 進行中（12/13 多米定案後派三個子代理，各自 commit、沒推）
1. 字典注音改丙・純文字，不同字的注音之間留安全間隙（ㄉㄚˋ　ㄒㄧㄢ）→ 測試清單 BL
2. 主題頁換 11/28 畫布的 A 版（預覽固定＋橫滑縮圖＋淺深切換＋主按鈕，不再彈 sheet；3D 鍵盤拖動不捲頁）→ BM
3. 觸覺實驗室方向 C（二選一配一把軸）＋A3「我的軸」排在選擇機械軸下面；舊滑桿收成「進階細調」→ BN
收回報後：看 diff、再跑一次只讀審查（會不會編不過）、推上分支。

## ⏭️ 下一步
- 多米說打包才打：`gh workflow run testflight.yml --ref feat-20261212-doujian-revamp`（會上傳 TestFlight；下一個 build 號看 run_number，上一個是 110）。GitHub arm64 機器排不到就照記憶改 macos-15-intel
- 拿到 BK15 紀錄：看前 30 下 dB 是否一樣、媒體音量有沒有變、震動開關的影響

## 📌 決策
- 不另外存「選了哪一軸」，從震動開關＋參數＋按鍵聲倒推；對不上顯示「自訂」
- 推分支不會觸發打包（testflight.yml 只看 main 與手動）
