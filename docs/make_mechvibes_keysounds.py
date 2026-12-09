"""把 Mechvibes（mechvibes.com）社群聲音包切成鍵盤擴充用的按鍵聲，先給多米試聽，挑定才搬進 App。

用法（在專案根目錄）：
    python -I docs/make_mechvibes_keysounds.py 試聽-Mechvibes

固定用 PATH 上的 `python`（3.10，numpy 裝在這裡），不用 `py`（3.14）。要先裝 ffmpeg（含 ffprobe）。
下載來的 zip 是不受信任的檔案，所以用 -I 跑（不從目前資料夾、使用者資料夾載入模組），路徑當參數傳；
這支只把 zip 裡的東西當資料讀，不執行。

資料夾長這樣（來源、授權、哪幾包見 .vibe/機械鍵盤聲音-音檔來源.md 的 2026-12-09 那段）：
    試聽-Mechvibes/原檔/<包>/<包>.zip            下載的原檔
    試聽-Mechvibes/原檔/<包>/page-日期.html      下載當天的包頁（授權證據）
    試聽-Mechvibes/原檔/<包>/unzipped/           這支解開的（先檢查路徑和副檔名）
    試聽-Mechvibes/單聲/<包>/keysound-<代號>-…   這支切出來的
    試聽-Mechvibes/報表.md                       這支寫的
    試聽-Mechvibes/試聽.html                     手寫的試聽頁；這支只換掉裡面「清單開始～清單結束」那一段

Mechvibes 聲音包的格式（10 包都是 config_version 2，實際打開看過）：
- config.json 的 definitions 是「鍵 → {"timing": [[起點, 終點], [起點, 終點]], "audio_file": 檔名}」。
  timing 的單位是毫秒，兩個數字是起點和「終點」不是長度：同一個音檔裡前一顆鍵的終點等於下一顆的起點
  （例如 thocky-keyboard 的 Backquote [0, 216.6]、Digit1 [216.6, 458.5]），
  編輯器的說明也寫 Start (ms)、End (ms)（https://mechvibes.com/docs/editor「Assigning sounds」）。
- timing 的第一組是按下（Press），第二組是放開（Release），沒有第二組就是那一包沒做放開聲
  （同一頁：Under Plays on, choose Press or Release）。
- 每顆鍵可以自己帶 audio_file；沒帶就用最上層的 audio_file（一個長音檔切給每顆鍵）。
- 鍵的名字是瀏覽器 KeyboardEvent.code 的值：KeyA、Digit1、Space、Enter、Backspace、ShiftLeft…
  （W3C UI Events KeyboardEvent code Values；10 包的 definitions 用的都是這套名字）。
  舊版 Mechvibes（config 沒有 config_version、用 defines＋數字鍵碼＋[起點, 長度]）這 10 包沒有，這支不處理。

每包切出：
- 一般鍵（字母、數字、標點）不重複的聲音：同一段只算一次，波形幾乎一樣的也只留一個，最多留 MAX_KEEP 個
- 空白、Enter、Backspace 各自的聲音（包裡有自己的一段才算；跟一般鍵同一段的就當沒有）
- 放開聲：包裡有定義就用包裡的；沒有就照 make_keysounds.py 的做法在同一段裡找第二個撞擊聲切開；
  找不到就只有按下聲

後處理跟 make_keysounds.py 一樣（函式直接從那邊拿）：單聲道、44.1 kHz、16 bit wav；
開頭切到撞擊聲前 1 毫秒；尾巴淡出；按下聲峰值 -3 dB、放開聲 -9 dB；不到 25 毫秒的不要。
比那邊多的兩步：
- 一聲最長留 MAX_PART_MS（播放器同時最多疊 8 聲，註解寫一聲最長約 0.4 秒）
- 從開頭到一半音量超過 SLOW_ATTACK_MS 的不要（make_ai_keysounds.py 也有這一條）

檔名用 App 的規則（Shared/KeySoundPlayer.swift）：
    keysound-<代號>-NN.wav 一般鍵按下、-up-NN 一般鍵放開、-fn-NN 大鍵按下、-fn-up-NN 大鍵放開
大鍵的編號照 空白、Enter、Backspace 的順序給（缺的跳過、兩顆同一段的共用一個檔），對照寫在報表。
"""

import hashlib
import json
import re
import subprocess
import sys
import zipfile
from datetime import date
from pathlib import Path, PurePosixPath

import numpy as np

# -I 不會把這支所在的資料夾放進模組路徑，自己加（放最後面，蓋不掉內建模組）；不在 docs/ 留 __pycache__
sys.dont_write_bytecode = True
sys.path.append(str(Path(__file__).resolve().parent))
from make_keysounds import (  # noqa: E402
    DOWN_PEAK_DB,
    LEAD_MS,
    MIN_PART_MS,
    RATE,
    RISE_RATIO,
    SILENCE_DB,
    TAIL_FADE_MS,
    UP_PEAK_DB,
    envelope,
    hits,
    onset,
    read_wav,
    split,
    write_wav,
)

# 原本的三套（試聽頁拿來對照；只讀檔名和量數字，不動）。2026-12-09 九套搬進 App 時這三套從 App 拿掉，
# 音檔不在了就不對照（old_pack 回 None）
OLD_DIR = Path("KeyboardExtension/Resources/KeySounds")
OLD_PACKS = [("clicky", "機械鍵盤・清脆"), ("tactile", "機械鍵盤・厚實"), ("vintage", "機械鍵盤・復古")]

# code：音檔檔名裡的代號（搬進 App 後就是 KeySoundStyle.pack）。不用廠牌、型號當代號
# name：照聲音的感覺取的中文暫名（Claude 聽不到，是照站上標的類型和量到的數字取的）
# skip：有寫就不切，原因會進報表
PACKS = [
    {"slug": "thocky-keyboard", "code": "thocky", "name": "低沉", "license": "CC0", "uploader": "Nqdv",
     "site": "Thocky"},
    {"slug": "asmr-keyboard-2", "code": "asmr", "name": "奶油", "license": "CC0", "uploader": "Angel Lozano",
     "site": "Creamy"},
    {"slug": "creamy-legendary", "code": "creamy", "name": "綿密", "license": "CC BY 4.0", "uploader": "502",
     "site": "Thocky",
     "note": "包的說明自己寫是「21 個原聲，每顆鍵調成不同音高」再製的（remaster），不是每顆鍵各錄一次；"
             "也沒寫原聲是誰錄的。要用的話先問清楚"},
    {"slug": "mk2-blue-switch", "code": "blue", "name": "喀噠", "license": "CC BY 4.0", "uploader": "Ersin Vapur",
     "site": "Clicky",
     "note": "zip 裡的 LICENSE.txt 是一張通用提醒（要上傳者自己確認有權利），沒寫 CC BY；授權只寫在包頁"},
    {"slug": "clicky-first-sound-pack", "code": "firstclick", "name": "輕脆", "license": "CC BY 4.0",
     "uploader": "NERF MAN", "site": "Creamy、Clicky"},
    {"slug": "mad60-he", "code": "mad", "name": "爽脆", "license": "CC BY 4.0", "uploader": "xevly",
     "site": "Clicky、Creamy"},
    {"slug": "verve68-he", "code": "verve", "name": "啵啵", "license": "CC BY 4.0", "uploader": "a1. ☆",
     "site": "Poppy、Clacky、Creamy"},
    {"slug": "huntsman-mini", "code": "mini", "name": "喀啦", "license": "CC BY 4.0", "uploader": "aji mosant",
     "site": "Clacky"},
    {"slug": "apex-pro-tkl-by-kauankkj", "code": "tkl", "name": "", "license": "CC BY 4.0",
     "uploader": "kauantutoriais", "site": "Clacky",
     "skip": "包頁「Recorded」寫自己錄，但旁邊的 Source 連到 YouTube 影片 rlTFWDl9ljw（第 147 秒），"
             "那支影片的頻道是 Ploszy，不是上傳者；音檔是從別人的影片剪的，上傳者標的 CC BY 不算數"},
    {"slug": "atarist-wav", "code": "beep", "name": "老電腦嗶聲", "license": "CC BY 4.0", "uploader": "davc",
     "site": "Muted",
     "note": "不是按鍵的機械聲：說明寫是從 1985 年家用電腦的影像輸出孔錄的按鍵提示音（電子嗶聲）"},
]

AUDIO_EXT = {".ogg", ".mp3", ".wav", ".flac", ".m4a"}
# zip 裡只准有這些：音檔、json、圖片、純文字。其他（程式、指令檔、捷徑…）一律整包不解
ALLOWED_EXT = AUDIO_EXT | {".json", ".png", ".jpg", ".jpeg", ".webp", ".gif", ".txt"}
MAX_ZIP_FILES = 300
MAX_ZIP_BYTES = 100 * 1024 * 1024

REGULAR = re.compile(
    r"Key[A-Z]|Digit[0-9]|Backquote|Minus|Equal|BracketLeft|BracketRight|Backslash|Semicolon|Quote|Comma|Period|Slash"
)
BIG_KEYS = [("Space", "空白"), ("Enter", "Enter"), ("Backspace", "Backspace")]

# 一般鍵最多留幾個（現有最多的清脆是 20 個）
MAX_KEEP = 20
# 一聲最長留多久（毫秒）
MAX_PART_MS = 400
# 比對兩聲是不是同一聲，至少要有這麼長可以比（毫秒）
SAME_MIN_MS = 10
# 從開頭到一半音量超過這麼久的不要（按下去會覺得慢；現有三套最慢 25 毫秒）
SLOW_ATTACK_MS = 25
# 從開頭到音量超過峰值 25% 超過這麼久的不要（前面拖一段小聲的才撞擊；現有三套最慢 7.8 毫秒）
LATE_START_MS = 10
# 兩聲對齊後的相關係數超過這個就當同一聲
SAME_CORR = 0.98
# 切斷的地方（最後 10 毫秒）比峰值小不到這麼多，算「還在響就被切」
CUT_TAIL_DB = -26
# KeySoundPlayer.level 量音量用的開頭長度（秒）和放大後的峰值上限，試聽頁照這個對齊音量
LOUDNESS_WINDOW_S = 0.03
PEAK_LIMIT = 0.95


class PackError(Exception):
    pass


def unzip(zip_path, target):
    """先整包檢查，全部過了才解。不用 extractall：路徑自己組，確定落在 target 裡面"""
    with zipfile.ZipFile(zip_path) as z:
        infos = [i for i in z.infolist() if not i.is_dir()]
        if len(infos) > MAX_ZIP_FILES or sum(i.file_size for i in infos) > MAX_ZIP_BYTES:
            raise PackError("zip 解開太大或檔案太多")
        for info in infos:
            name = info.filename
            parts = PurePosixPath(name).parts
            if name.startswith("/") or "\\" in name or ":" in name or ".." in parts or not parts:
                raise PackError(f"zip 裡有跳出資料夾的路徑：{name!r}")
            if PurePosixPath(name).suffix.lower() not in ALLOWED_EXT:
                raise PackError(f"zip 裡有音檔、json、圖片、純文字以外的檔案：{name!r}")
        root = target.resolve()
        for info in infos:
            dest = target.joinpath(*PurePosixPath(info.filename).parts)
            if root not in dest.resolve().parents:
                raise PackError(f"解開後會落在資料夾外面：{info.filename!r}")
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(z.read(info))
        return [i.filename for i in infos]


def probe(path):
    """原音檔的格式：編碼、取樣率、聲道數、秒數"""
    out = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "stream=codec_name,sample_rate,channels:format=duration",
         "-of", "json", str(path)],
        capture_output=True, text=True, encoding="utf-8", errors="replace", check=True,
    ).stdout
    info = json.loads(out)
    stream = info["streams"][0]
    return stream["codec_name"], int(stream["sample_rate"]), int(stream["channels"]), float(info["format"]["duration"])


def decode(path):
    """整個音檔解成單聲道 44.1 kHz"""
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-nostdin", "-i", str(path), "-f", "s16le", "-ac", "1", "-ar", str(RATE), "-"],
        capture_output=True, check=True,
    ).stdout
    return np.frombuffer(raw, np.int16).astype(np.float64) / 32768


def db(ratio):
    return 20 * np.log10(max(float(ratio), 1e-6))


def prepare(seg):
    """一段原音 → 峰值拉到 -3 dB、切掉頭尾的空白、尾巴淡出（make_keysounds.convert 用 ffmpeg 做的那幾步）。
    回傳（取樣, 切斷處比峰值小幾 dB, 原本的峰值 dBFS）；整段沒聲音或太短回傳 (None, None, None)"""
    if len(seg) < RATE * MIN_PART_MS // 1000 or np.abs(seg).max() <= 0:
        return None, None, None
    raw_db = db(np.abs(seg).max())
    x = seg * (10 ** (DOWN_PEAK_DB / 20) / np.abs(seg).max())
    loud = np.flatnonzero(np.abs(x) > 10 ** (SILENCE_DB / 20))
    x = x[loud[0]:loud[-1] + 1].copy()
    last = x[-RATE // 100:]
    tail_db = db(np.sqrt(np.mean(last * last)) / np.abs(x).max())
    fade = min(len(x), int(RATE * TAIL_FADE_MS / 1000))
    x[-fade:] *= np.linspace(1, 0, fade)
    return x, tail_db, raw_db


def single(x, peak_db):
    """只有一聲的段落：開頭切到撞擊聲前 1 毫秒、淡入 1 毫秒、峰值拉到 peak_db"""
    env = envelope(x)
    found = hits(env)
    if not found:
        return None
    part = x[onset(x, env, found[0], 0):].copy()
    lead = min(len(part), int(RATE * LEAD_MS / 1000))
    part[:lead] *= np.linspace(0, 1, lead)
    return part * (10 ** (peak_db / 20) / np.abs(part).max())


def cap(part):
    """太長的切到 MAX_PART_MS，切斷的地方淡出。回傳（取樣, 有沒有切）"""
    limit = RATE * MAX_PART_MS // 1000
    if len(part) <= limit:
        return part, False
    part = part[:limit].copy()
    fade = int(RATE * TAIL_FADE_MS / 1000)
    part[-fade:] *= np.linspace(1, 0, fade)
    return part, True


def measure(part):
    """出聲時間（到峰值 25%）、到一半音量的時間、長度（都是毫秒）、開頭 50 毫秒的頻譜重心（Hz，越高越亮）"""
    mag = np.abs(part)
    peak = mag.max()
    n = min(len(part), RATE * 50 // 1000)
    spectrum = np.abs(np.fft.rfft(part[:n] * np.hanning(n)))
    freqs = np.fft.rfftfreq(n, 1 / RATE)
    return {
        "ms": len(part) * 1000 / RATE,
        "t25": int(np.argmax(mag > peak * RISE_RATIO)) * 1000 / RATE,
        "t50": int(np.argmax(mag >= peak * 0.5)) * 1000 / RATE,
        "centroid": float((spectrum * freqs).sum() / max(spectrum.sum(), 1e-12)),
    }


def same_sound(a, b):
    """兩聲是不是同一聲：開頭對齊（前後各挪 1 毫秒內）比波形"""
    n = min(len(a), len(b)) - RATE // 500
    if n < RATE * SAME_MIN_MS // 1000:
        return False
    shift = RATE // 1000
    ref = a[shift:shift + n - shift]
    ref_norm = np.sqrt((ref * ref).sum())
    for lag in range(0, 2 * shift + 1):
        other = b[lag:lag + len(ref)]
        if len(other) < len(ref):
            break
        norm = ref_norm * np.sqrt((other * other).sum())
        if norm > 0 and float((ref * other).sum()) / norm >= SAME_CORR:
            return True
    return False


def app_gains(parts):
    """KeySoundPlayer.level 會把同一類的聲音對齊成一樣大聲（以開頭 30 毫秒的均方根為準，往中間那一聲靠，
    放大後峰值不超過 0.95）。試聽頁要聽起來像 App 裡的樣子，所以把每個檔要乘多少算好交給它"""
    window = int(RATE * LOUDNESS_WINDOW_S)
    levels = [(float(np.sqrt(np.mean(p[:window] ** 2))), float(np.abs(p).max())) for p in parts]
    if not levels:
        return []
    target = sorted(rms for rms, _ in levels)[len(levels) // 2]
    return [round(min(target / rms, PEAK_LIMIT / peak), 3) if rms > 0 and peak > 0 else 1.0 for rms, peak in levels]


class Source:
    """一包解開後的音檔，解過的留著"""

    def __init__(self, folder):
        self.folder = folder
        self.cache = {}

    def audio(self, name):
        if name not in self.cache:
            # 只認檔名，不讓 config 指到資料夾外面
            path = self.folder / PurePosixPath(name).name
            if path.suffix.lower() not in AUDIO_EXT or not path.is_file():
                raise PackError(f"config 指到的音檔不在包裡：{name!r}")
            self.cache[name] = decode(path)
        return self.cache[name]

    def cut(self, key):
        name, start, end = key
        x = self.audio(name)
        return x[max(0, int(round(start * RATE / 1000))):min(len(x), int(round(end * RATE / 1000)))]


def segment_keys(definition, default_file):
    """一顆鍵的定義 →（按下那一段, 放開那一段或 None）；一段是（檔名, 起點毫秒, 終點毫秒）"""
    name = definition.get("audio_file") or default_file
    keys = []
    for pair in definition.get("timing", [])[:2]:
        start, end = float(pair[0]), float(pair[1])
        keys.append((name, round(start, 2), round(end, 2)) if end > start else None)
    keys += [None] * (2 - len(keys))
    return keys[0], keys[1]


def make_sound(source, down_key, up_key):
    """一顆鍵 → {"down": 取樣, "up": 取樣或 None, …}；按下聲做不出來回傳（None, 原因）"""
    seg, tail_db, raw_db = prepare(source.cut(down_key))
    if seg is None:
        return None, "整段沒聲音或太短"
    info = {"hits": 1, "gap": None, "tail_db": tail_db, "up": None, "up_from": None, "up_lost": None,
            "up_quieter": None}
    if up_key:
        # 包裡有定義放開聲：兩段各自當一聲處理
        down = single(seg, DOWN_PEAK_DB)
        raw_up = source.cut(up_key)
        if len(raw_up) and np.abs(raw_up).max() > 0:
            # 原包裡放開聲比按下聲小幾 dB（我們一律拉到只小 6 dB，差太多的等於把很小的聲音放很大）
            info["up_quieter"] = raw_db - db(np.abs(raw_up).max())
        up_seg, _, _ = prepare(raw_up)
        up = single(up_seg, UP_PEAK_DB) if up_seg is not None else None
        if up is not None and len(up) >= RATE * MIN_PART_MS // 1000:
            info["up"], info["up_from"] = up, "defined"
        else:
            info["up_lost"] = "short"
    else:
        # 沒定義：照 make_keysounds.split 在這一段裡找撞擊聲，第一下是按下、第二下當放開
        parts = split(seg)
        info["hits"] = len(hits(envelope(seg)))
        down = parts[0][1] if parts and parts[0][0] == "down" else None
        if down is not None and len(parts) > 1 and parts[1][0] == "up":
            info["up"], info["up_from"] = parts[1][1], "split"
            # 按下聲被切在放開聲前面，長度就是兩聲隔多久
            info["gap"] = len(down) * 1000 / RATE
    if down is None or len(down) < RATE * MIN_PART_MS // 1000:
        return None, "按下聲不到 25 毫秒"
    info["down"], info["capped"] = cap(down)
    if info["up"] is not None:
        info["up"], _ = cap(info["up"])
        if slow(measure(info["up"])):
            info["up"], info["up_from"], info["up_lost"] = None, None, "slow"
    info["m"] = measure(info["down"])
    if slow(info["m"]):
        return None, f"出聲要 {info['m']['t25']:.0f} 毫秒、到一半音量要 {info['m']['t50']:.0f} 毫秒，太慢"
    return info, None


def slow(m):
    return m["t25"] > LATE_START_MS or m["t50"] > SLOW_ATTACK_MS


def noise_floor(x):
    """整個原音檔最安靜的地方（5 毫秒均方根的第 5 百分位）比峰值小幾 dB"""
    env = envelope(x)
    return db(np.percentile(env, 5) / max(np.abs(x).max(), 1e-9))


def process(pack, root):
    """切一包，回傳報表和試聽頁要的東西"""
    slug, code = pack["slug"], pack["code"]
    folder = root / "原檔" / slug
    zips = sorted(folder.glob("*.zip"))
    if len(zips) != 1:
        raise PackError("找不到 zip（或不只一個）")
    unzipped = folder / "unzipped"
    names = unzip(zips[0], unzipped)
    config = json.loads((unzipped / "config.json").read_text(encoding="utf-8-sig"))
    if str(config.get("config_version")) != "2" or not isinstance(config.get("definitions"), dict):
        raise PackError("config 不是 config_version 2 的格式")
    definitions = config["definitions"]
    default_file = config.get("audio_file")
    source = Source(unzipped)

    # 原音檔的格式
    audio_names = sorted(n for n in names if PurePosixPath(n).suffix.lower() in AUDIO_EXT)
    probes = [probe(unzipped.joinpath(*PurePosixPath(n).parts)) for n in audio_names]
    codecs = "、".join(sorted({p[0] for p in probes}))
    rates = "、".join(sorted({f"{p[1] / 1000:g} kHz" for p in probes}))
    channels = "、".join(sorted({"單聲道" if p[2] == 1 else "立體聲" if p[2] == 2 else f"{p[2]} 聲道" for p in probes}))
    seconds = sum(p[3] for p in probes)
    original = (f"{len(probes)} 個 {codecs}" if len(probes) > 1 else codecs) + f"，{rates}、{channels}，共 {seconds:.1f} 秒"

    # 一般鍵：同一段只算一次
    # 字母排前面（最常打的鍵），再來數字、標點
    regular_codes = sorted(
        (c for c in definitions if REGULAR.fullmatch(c)),
        key=lambda c: (0 if c.startswith("Key") else 1 if c.startswith("Digit") else 2, c),
    )
    seen, candidates = set(), []
    for key_code in regular_codes:
        down_key, up_key = segment_keys(definitions[key_code], default_file)
        if down_key is None or down_key in seen:
            continue
        seen.add(down_key)
        candidates.append((key_code, down_key, up_key))
    has_defined_up = any(up for _, _, up in candidates)

    rejected, sounds = [], []
    for key_code, down_key, up_key in candidates:
        info, why = make_sound(source, down_key, up_key)
        if info is None:
            rejected.append(f"{key_code}：{why}")
        elif any(same_sound(info["down"], other["down"]) for other in sounds):
            rejected.append(f"{key_code}：波形跟前面的幾乎一樣")
        else:
            info["key"] = key_code
            sounds.append(info)
    distinct = len(sounds)
    kept = sounds[:MAX_KEEP]

    # 大鍵：有自己的一段才算
    regular_segments = {segment_keys(definitions[c], default_file)[0] for c in regular_codes}
    big, big_sounds = {}, []
    for key_code, label in BIG_KEYS:
        if key_code not in definitions:
            big[key_code] = {"state": "缺"}
            continue
        down_key, up_key = segment_keys(definitions[key_code], default_file)
        if down_key is None:
            big[key_code] = {"state": "缺"}
            continue
        if down_key in regular_segments:
            big[key_code] = {"state": "同一般鍵"}
            continue
        shared = next((b for b in big_sounds if b["segment"] == down_key), None)
        if shared is None:
            info, why = make_sound(source, down_key, up_key)
            if info is None:
                big[key_code] = {"state": f"不能用（{why}）"}
                continue
            if any(same_sound(info["down"], other["down"]) for other in sounds):
                big[key_code] = {"state": "同一般鍵"}
                continue
            shared = next((b for b in big_sounds if same_sound(info["down"], b["down"])), None)
            if shared is None:
                info["segment"], info["labels"] = down_key, []
                big_sounds.append(info)
                shared = info
        shared["labels"].append(label)
        big[key_code] = {"state": "有", "sound": shared}

    # 寫檔
    out = root / "單聲" / slug
    out.mkdir(parents=True, exist_ok=True)
    for old in out.glob("keysound-*.wav"):
        old.unlink()
    files = {"down": [], "up": [], "fnDown": [], "fnUp": []}
    written = []

    def save(tag, kind, parts):
        gains = app_gains(parts)
        for i, (part, gain) in enumerate(zip(parts, gains), 1):
            name = f"keysound-{code}-{tag}{i:02d}.wav"
            write_wav(out / name, part)
            files[kind].append({"file": name, "gain": gain})
            written.append((name, part))

    ups = []
    for info in kept:
        if info["up"] is not None and not any(same_sound(info["up"], other) for other in ups):
            ups.append(info["up"])
    save("", "down", [info["down"] for info in kept])
    save("up-", "up", ups)
    save("fn-", "fnDown", [b["down"] for b in big_sounds])
    big_ups = [b for b in big_sounds if b["up"] is not None]
    save("fn-up-", "fnUp", [b["up"] for b in big_ups])
    big_page = {}
    for key_code, _ in BIG_KEYS:
        state = big[key_code]
        if state["state"] != "有":
            big_page[key_code] = None
            continue
        sound = state["sound"]
        state["file"] = files["fnDown"][big_sounds.index(sound)]["file"]
        big_page[key_code] = {
            "down": big_sounds.index(sound),
            "up": big_ups.index(sound) if sound["up"] is not None else None,
        }

    # 每個寫出去的檔都量一次
    checks = [measure(part) for _, part in written]
    total = sum((out / name).stat().st_size for name, _ in written)
    downs = [info["m"] for info in kept]
    floors = [noise_floor(x) for x in source.cache.values()]

    # 放開聲屬於哪種情況
    from_split = sum(1 for info in kept if info["up_from"] == "split")
    from_defined = sum(1 for info in kept if info["up_from"] == "defined")
    if has_defined_up and not from_defined:
        release = f"包裡有，但每個都不到 {MIN_PART_MS} 毫秒，照規格沒留"
    elif has_defined_up:
        release = f"包裡自帶（{from_defined}/{len(kept)} 顆有，去重後 {len(ups)} 個）"
    elif from_split:
        release = f"從同一段切出第二聲（{from_split}/{len(kept)} 顆切得出，去重後 {len(ups)} 個）"
    else:
        release = "沒有，只有按下聲"

    # 怪異處
    warnings = []
    if pack.get("note"):
        warnings.append(pack["note"])
    if distinct < 6:
        warnings.append(f"一般鍵整包只有 {distinct} 個不同的聲音，連打容易聽出重複")
    if distinct > MAX_KEEP:
        warnings.append(f"一般鍵有 {distinct} 個不同的聲音，只取前 {MAX_KEEP} 個（字母鍵優先）")
    if rejected:
        warnings.append(f"丟掉 {len(rejected)} 段（" + "；".join(rejected[:4]) + ("…" if len(rejected) > 4 else "") + "）")
    capped = sum(1 for info in kept + big_sounds if info["capped"])
    if capped:
        warnings.append(f"{capped} 個按下聲超過 {MAX_PART_MS} 毫秒，切到 {MAX_PART_MS} 毫秒")
    cut_tails = sum(1 for info in kept if info["tail_db"] > CUT_TAIL_DB)
    if cut_tails:
        warnings.append(f"{cut_tails} 段的尾巴還在響就被包作者切斷（已淡出 {TAIL_FADE_MS} 毫秒）")
    many_hits = sum(1 for info in kept if info["hits"] > 2)
    if many_hits:
        warnings.append(f"{many_hits} 段裡有三個以上的撞擊聲，只取前兩個")
    if max(floors) > -40:
        warnings.append(f"原音檔最安靜的地方只比峰值小 {-max(floors):.0f} dB，可能有底噪或聲音排得很密")
    quieter = [info["up_quieter"] for info in kept if info["up_quieter"] is not None]
    quieter_db = float(np.median(quieter)) if quieter else 0.0
    short_ups = sum(1 for info in kept if info["up_lost"] == "short")
    if short_ups:
        extra = f"（原包裡也比按下聲小 {quieter_db:.0f} dB，本來就很輕）" if quieter_db > 12 else ""
        warnings.append(f"{short_ups} 顆鍵的放開聲不到 {MIN_PART_MS} 毫秒{extra}，照規格不留")
    slow_ups = sum(1 for info in kept if info["up_lost"] == "slow")
    if slow_ups:
        warnings.append(f"{slow_ups} 顆鍵的放開聲前面拖一段才出聲，不留")
    if from_defined and quieter_db > 12:
        warnings.append(
            f"原包的放開聲比按下聲小 {quieter_db:.0f} dB（中位數），照規格拉到只小 6 dB，"
            "等於把很小的聲音放大很多，可能連底噪一起放大；試聽頁可以把放開聲關掉比較"
        )
    gaps = [info["gap"] for info in kept if info["gap"]]

    return {
        "pack": pack,
        "original": original,
        "distinct": distinct,
        "kept": len(kept),
        "big": big,
        "release": release,
        "counts": {k: len(v) for k, v in files.items()},
        "total": total,
        "worst_t25": max(c["t25"] for c in checks),
        "worst_t50": max(c["t50"] for c in checks),
        "median_ms": float(np.median([m["ms"] for m in downs])),
        "median_centroid": float(np.median([m["centroid"] for m in downs])),
        "gap": (min(gaps), max(gaps)) if gaps else None,
        "floor": max(floors),
        "warnings": warnings,
        "page": {
            "code": code, "name": pack["name"], "slug": slug, "site": pack["site"], "license": pack["license"],
            "uploader": pack["uploader"], "base": f"單聲/{slug}/", **files, "big": big_page,
            "release": release, "warnings": warnings,
        },
    }


def old_pack(code, name):
    """現有的一套：列檔名、量同樣的數字（只讀）。音檔已經不在 App 裡就回 None"""
    if not any(OLD_DIR.glob(f"keysound-{code}-*.wav")):
        return None
    groups = {"down": [], "up": [], "fnDown": [], "fnUp": []}
    for path in sorted(OLD_DIR.glob(f"keysound-{code}-*.wav")):
        big = "-fn-" in path.name
        kind = ("fnUp" if big else "up") if "-up-" in path.name else ("fnDown" if big else "down")
        groups[kind].append((path.name, read_wav(path)))
    files = {}
    for kind, items in groups.items():
        gains = app_gains([part for _, part in items])
        files[kind] = [{"file": file, "gain": gain} for (file, _), gain in zip(items, gains)]
    measured = [measure(part) for _, part in groups["down"]]
    everything = [measure(part) for items in groups.values() for _, part in items]
    return {
        "code": code, "name": name,
        "counts": {k: len(v) for k, v in files.items()},
        "median_ms": float(np.median([m["ms"] for m in measured])),
        "median_centroid": float(np.median([m["centroid"] for m in measured])),
        "worst_t25": max(m["t25"] for m in everything),
        "worst_t50": max(m["t50"] for m in everything),
        "total": sum(path.stat().st_size for path in OLD_DIR.glob(f"keysound-{code}-*.wav")),
        "page": {"code": code, "name": name, "base": "../" + OLD_DIR.as_posix() + "/", **files},
    }


def big_cell(result, key_code):
    state = result["big"][key_code]
    return f"有（{state['file'].split('-fn-')[1][:2]}）" if state["state"] == "有" else state["state"]


def write_report(path, results, skipped, old):
    lines = [
        "# Mechvibes 聲音包：切檔報表",
        "",
        f"{date.today().isoformat()} 由 `python -I docs/make_mechvibes_keysounds.py 試聽-Mechvibes` 產生，重跑會整份蓋掉。",
        "Claude 聽不到聲音，下面都是量出來的數字；好不好聽要多米在 `試聽.html` 自己聽。",
        "",
        "## 一覽",
        "",
        "| 代號 | 暫名 | 包 | 授權 | 上傳者 | 原音檔 | 一般鍵（不同的／採用） | 空白 | Enter | Backspace | 放開聲 | 檔數／大小 | 出聲最慢 | 到一半音量最慢 |",
        "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|",
    ]
    for r in results:
        p, c = r["pack"], r["counts"]
        lines.append(
            f"| {p['code']} | {p['name']} | {p['slug']} | {p['license']} | {p['uploader']} | {r['original']} "
            f"| {r['distinct']}／{r['kept']} | {big_cell(r, 'Space')} | {big_cell(r, 'Enter')} "
            f"| {big_cell(r, 'Backspace')} | {r['release']} | {sum(c.values())} 個／{r['total'] / 1024:.0f} KB "
            f"| {r['worst_t25']:.1f} 毫秒 | {r['worst_t50']:.1f} 毫秒 |"
        )
    lines += [
        "",
        "- 大鍵欄括號裡的數字是 `-fn-NN` 的編號；「同一般鍵」是包裡把那顆鍵指到跟字母鍵同一段，沒有自己的錄音。",
        "- 出聲最慢：每個檔從開頭到音量超過峰值 25% 的時間，取最慢的。開頭留 1 毫秒淡入，所以 1 毫秒左右是對的。",
        "- 到一半音量最慢：每個檔從開頭到音量到峰值一半的時間，取最慢的。現有三套最慢 25 毫秒。",
        "",
        "## 剔除的包",
        "",
    ]
    lines += [f"- {p['slug']}（{p['license']}，{p['uploader']}）：{why}" for p, why in skipped] or ["- 沒有"]
    lines += [
        "",
        "## 聲音特徵（拿來取暫名、跟現有三套比）",
        "",
        "| 代號 | 按下聲長度中位數 | 頻譜重心中位數（越高越亮） | 按下到放開隔多久 | 原音檔最安靜處 |",
        "|---|---|---|---|---|",
    ]
    for o in old:
        lines.append(f"| {o['code']}（現有） | {o['median_ms']:.0f} 毫秒 | {o['median_centroid']:.0f} Hz | — | — |")
    for r in results:
        gap = f"{r['gap'][0]:.0f}～{r['gap'][1]:.0f} 毫秒（錄音裡的）" if r["gap"] else "—"
        lines.append(
            f"| {r['pack']['code']} | {r['median_ms']:.0f} 毫秒 | {r['median_centroid']:.0f} Hz | {gap} "
            f"| 比峰值小 {-r['floor']:.0f} dB |"
        )
    lines += ["", "## 每包的怪異處", ""]
    for r in results:
        lines.append(f"### {r['pack']['code']}（{r['pack']['slug']}）")
        lines += [f"- {w}" for w in r["warnings"]] or ["- 沒量到怪的地方"]
        lines.append("")
    lines += [
        "## 這份報表量不到的",
        "",
        "- 有沒有人聲、背景音樂、聽起來假不假：量不出來，要用聽的。",
        "- 變調做出來的重複（同一聲調高調低）：波形比對抓不到，只能靠包的說明（creamy 那包自己有寫）。",
        "- 授權：只核對了包頁上寫的字，上傳者是不是真的有權利查不到。",
        "",
        "## 現有三套（對照）",
        "",
        "| 代號 | 按下／放開／大鍵按下／大鍵放開 | 大小 | 出聲最慢 | 到一半音量最慢 |",
        "|---|---|---|---|---|",
    ]
    for o in old:
        c = o["counts"]
        lines.append(
            f"| {o['code']}（{o['name']}） | {c['down']}／{c['up']}／{c['fnDown']}／{c['fnUp']} "
            f"| {o['total'] / 1024:.0f} KB | {o['worst_t25']:.1f} 毫秒 | {o['worst_t50']:.1f} 毫秒 |"
        )
    path.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def inject(page, data):
    """把試聽頁裡「清單開始～清單結束」中間換成這次切出來的清單"""
    begin, end = "/*清單開始*/", "/*清單結束*/"
    if not page.is_file():
        print(f"沒有 {page}，清單沒寫進去")
        return
    text = page.read_text(encoding="utf-8")
    i, j = text.find(begin), text.find(end)
    if i < 0 or j < i:
        print(f"{page} 裡找不到 {begin} 和 {end}，清單沒寫進去")
        return
    body = "\nconst DATA = " + json.dumps(data, ensure_ascii=False, indent=1) + ";\n"
    page.write_text(text[:i + len(begin)] + body + text[j:], encoding="utf-8", newline="\n")


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    sys.stdout.reconfigure(encoding="utf-8")
    root = Path(sys.argv[1])
    results, skipped = [], []
    for pack in PACKS:
        if pack.get("skip"):
            skipped.append((pack, pack["skip"]))
            print(f"{pack['slug']}：不切（{pack['skip']}）")
            continue
        try:
            result = process(pack, root)
        except (PackError, OSError, ValueError, KeyError, subprocess.CalledProcessError, zipfile.BadZipFile) as error:
            skipped.append((pack, f"切不了：{error}"))
            print(f"{pack['slug']}：切不了（{error}）")
            continue
        results.append(result)
        c = result["counts"]
        print(f"{pack['slug']} → {pack['code']}：按下 {c['down']}、放開 {c['up']}、"
              f"大鍵按下 {c['fnDown']}、大鍵放開 {c['fnUp']}，{result['total'] / 1024:.0f} KB")
    old = [o for o in (old_pack(code, name) for code, name in OLD_PACKS) if o is not None]
    write_report(root / "報表.md", results, skipped, old)
    inject(root / "試聽.html", {"old": [o["page"] for o in old], "packs": [r["page"] for r in results]})
    print(f"報表在 {root / '報表.md'}")


if __name__ == "__main__":
    main()
