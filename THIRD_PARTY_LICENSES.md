# 第三方授權

## McBopomofo（小麥注音）— MIT License
- 來源：https://github.com/openvanilla/McBopomofo
- 使用範圍：`KeyboardExtension/Engine/Vendor/McBopomofo/`（Mandarin 組字器、gramambular2、ParselessLM、ParselessPhraseDB、MemoryMappedFile、AssociatedPhrasesV2、UTF8Helper，原樣搬入未修改）與 `KeyboardExtension/Resources/mcbopomofo-data.txt`、`mcbopomofo-associated.txt`（由其 Source/Data 以原 Makefile 編譯）
- 完整授權文字：`KeyboardExtension/Engine/Vendor/McBopomofo/LICENSE.txt`

## AOSP LatinIME 英文詞頻表 — Apache License 2.0
- 來源：https://android.googlesource.com/platform/packages/inputmethods/LatinIME/（dictionaries/en_US_wordlist.combined.gz，Android 原生鍵盤的英文詞庫；含 Lexiteria LLC 授權給 AOSP 的字典資料）
- 使用範圍：`KeyboardExtension/Resources/english-words.txt`（英文預測字）。有修改：濾掉冒犯字與非單字、只留英文字母／撇號／連字號、加入不打撇號的查法，轉成一行一字的格式
- 完整授權文字：`KeyboardExtension/Resources/LICENSE-AOSP-LatinIME.txt`

## Noto Serif TC — SIL Open Font License 1.1
- 來源：https://github.com/notofonts/noto-cjk（Serif2.003，Serif/SubsetOTF/TC/NotoSerifTC-Medium.otf）
- 使用範圍：`KeyboardExtension/Resources/Fonts/NotoSerifTC-Medium.otf`（豆漿主題的鍵帽字，原檔未修改）
- 完整授權文字：`KeyboardExtension/Resources/Fonts/OFL-NotoSerifTC.txt`

## 霞鶩文楷 TC（LXGW WenKai TC）— SIL Open Font License 1.1
- 來源：https://github.com/lxgw/LxgwWenkaiTC（v1.530，LXGWWenKaiTC-Regular.ttf）
- 使用範圍：`KeyboardExtension/Resources/Fonts/LXGWWenKaiTC-Regular.ttf`（紅豆主題的鍵帽字，原檔未修改）
- 完整授權文字：`KeyboardExtension/Resources/Fonts/OFL-LXGWWenKaiTC.txt`

## 機械鍵盤聲音包 — CC0 1.0／CC BY 4.0（Mechvibes 社群聲音包）
- 來源：Mechvibes（https://mechvibes.com/sound-packs/<包>）。2026-12-09 下載九包，授權與「Recorded」欄以當天的包頁為準（包頁 HTML 和 zip 留在 `試聽-Mechvibes/原檔/`，沒進 git）。CC0：thocky-keyboard（Nqdv）、asmr-keyboard-2（Angel Lozano）。CC BY 4.0：creamy-legendary（502）、mk2-blue-switch（Ersin Vapur）、clicky-first-sound-pack（NERF MAN）、mad60-he（xevly）、verve68-he（a1. ☆）、huntsman-mini（aji mosant）、atarist-wav（davc）
- 使用範圍：`KeyboardExtension/Resources/KeySounds/keysound-{thocky,asmr,creamy,blue,firstclick,mad,verve,mini,beep}-*.wav`（按鍵聲選單的「機械鍵盤・低沉／奶油／綿密／喀噠／輕脆／爽脆／啵啵／喀啦」和「老電腦嗶聲」）。有修改：用 `docs/make_mechvibes_keysounds.py` 照包裡的設定切成一顆一顆鍵、去重、轉單聲道 44.1 kHz 16 bit wav、切頭尾、淡出、按下與放開分開、峰值拉齊
- CC BY 4.0 要求的標示（包名、上傳者、來源網址、授權網址、有修改）寫在 `KeyboardExtension/Resources/KeySounds/CREDITS-KeySounds.txt`，App「開源授權」頁顯示這一份
- 2026-12-09 以前用的 Freesound CC0 三套（清脆、厚實、復古）已經拿掉
- 查過但沒有用的來源、以及為什麼不能用，記在 `.vibe/機械鍵盤聲音-音檔來源.md`

## AI 生成的按鍵聲 — ElevenLabs Sound Effects（付費方案商用）
- 不是第三方作品：2026-11-19 用多米自己的 ElevenLabs 帳號（Starter 付費方案，含商用授權）在音效頁生成，v3 模型。生成時已關掉「分享到 Explore」
- 使用範圍：`KeyboardExtension/Resources/KeySounds/keysound-{beans,woodblock,typewriter,laptop}-*.wav`（按鍵聲選單的「豆子落碗／木魚／打字機／筆電鍵盤」）。用 `docs/make_ai_keysounds.py` 切成單聲、篩掉重疊與沒收乾淨的、不足 12 聲的用變調補齊、大鍵降四個半音
- 提示詞、設定、為什麼挑這四種，記在 `.vibe/機械鍵盤聲音-音檔來源.md` 的「AI 生成」那一段
