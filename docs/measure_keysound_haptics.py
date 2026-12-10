"""量按鍵聲裡的撞擊，換成震動參數（Core Haptics 那組：前一下、主撞擊、尾巴、放開）。

用法：python -I docs/measure_keysound_haptics.py [--dump]
  --dump 另外印出每個檔找到的每一下，方便對照。
輸出：.vibe/手感對照-2026-12-10-震動/聲音量測.json（給程式用）
      .vibe/手感對照-2026-12-10-震動/聲音量測-逐檔.json（每個檔的量測，給人查）

量法：
- 讀 KeyboardExtension/Resources/KeySounds/keysound-<套>-[fn-][up-]NN.wav，只看第一個聲道。
- 機械鍵盤八套照 KeySoundPlayer.trim 的樣子先處理：40 毫秒後 cos² 淡出、80 毫秒截掉，只看這 80 毫秒。
  其他套看整個檔，最多 200 毫秒。
- 包絡：每 0.25 毫秒取前後 1 毫秒內的最大絕對值，換成 dB。
- 撞擊：包絡的峰，比整檔最大小不到 15 dB、彼此至少隔 4 毫秒、前後至少要掉下去 PROMINENCE_DB 才算分開的一下
  （不然一聲的餘震會被算成好幾下）。
- 每一下記：時間、峰值、從起點開始 7 毫秒的頻譜重心（Hz）、從峰值掉到 -20 dB 要多久。
- 主撞擊的銳利度改用從起點開始 20 毫秒、能量加權的重心（bodyHz）：7 毫秒的量法把低沉量得比喀噠還脆。
  前一下仍用 7 毫秒振幅重心判斷 click／bump。為什麼改、改了什麼，見 .vibe/手感對照-2026-12-10-震動/聲音量測.md。
"""

import json
import re
import statistics
import sys
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import find_peaks

ROOT = Path(__file__).resolve().parent.parent
SOUNDS = ROOT / "KeyboardExtension" / "Resources" / "KeySounds"
OUT_DIR = ROOT / ".vibe" / "手感對照-2026-12-10-震動"

MECHANICAL = ["thocky", "asmr", "creamy", "blue", "firstclick", "mad", "verve", "mini"]
OTHERS = ["beep", "beans", "woodblock", "typewriter", "laptop"]
PACKS = MECHANICAL + OTHERS

# KeySoundPlayer.trimHold / trimEnd
TRIM_HOLD_S = 0.04
TRIM_END_S = 0.08
OTHER_MAX_S = 0.2

ENV_WIN_S = 0.001
ENV_HOP_S = 0.00025
WITHIN_DB = 15.0
MIN_APART_S = 0.004
# 兩下之間包絡至少要掉這麼多，才算分開的兩下
PROMINENCE_DB = 4.0
# 起點：從峰值往回找，包絡第一次低於峰值這麼多的地方（最多往回 5 毫秒）
ONSET_BELOW_DB = 12.0
ONSET_MAX_S = 0.005
CENTROID_WIN_S = 0.007
BODY_WIN_S = 0.020
CENTROID_LO_HZ = 20.0
CENTROID_HI_HZ = 16000.0
DECAY_DB = 20.0
ATTACK_S = 0.010

# 6 毫秒，留一格包絡（0.25 毫秒）的誤差，不然剛好 6.0 毫秒的會被小數吃掉
PRE_MIN_S = 0.00575
PRE_MAX_S = 0.040
CLICK_CENTROID_HZ = 3000.0
# 題目給 5 毫秒；但前一下後面 6～9 毫秒就接主撞擊，喀噠那套的喀聲在主撞擊來之前只掉 12～16 dB，
# 照掉的速度推到 -20 dB 是 7.6～9.8 毫秒，5 毫秒會把真的喀聲全判成悶的，所以放寬到 10 毫秒
CLICK_DECAY_MS = 10.0
# 最大聲的在前、後面那下要換成觸底時，後面那下最多比它小這麼多
SWAP_WITHIN_DB = 10.0
# 而且要在 15 毫秒內（喀噠、喀啦的喀聲都在觸底前 7 毫秒左右；隔 20 幾毫秒的是另一聲，不是同一下的兩段）
SWAP_MAX_S = 0.015
# 低於這個能量重心的峰當成嗡聲，不當前一下
HUM_HZ = 150.0

SHARP_LO_HZ = 300.0
SHARP_HI_HZ = 6000.0
INTENSITY_LO = 0.5
INTENSITY_HI = 0.85


def r05(v):
    return round(round(v / 0.05) * 0.05, 2)


def r5(v):
    return int(round(v / 5.0) * 5)


def clamp(v, lo, hi):
    return min(max(v, lo), hi)


def load(path, pack):
    rate, data = wavfile.read(path)
    if data.ndim > 1:
        data = data[:, 0]
    if data.dtype.kind == "i":
        x = data.astype(np.float64) / float(np.iinfo(data.dtype).max)
    elif data.dtype.kind == "u":
        x = (data.astype(np.float64) - 128.0) / 128.0
    else:
        x = data.astype(np.float64)
    if pack in MECHANICAL:
        hold = int(rate * TRIM_HOLD_S)
        end = int(rate * TRIM_END_S)
        x = x[: min(len(x), end)].copy()
        if len(x) > hold:
            i = np.arange(hold, len(x))
            x[hold:] *= np.cos((i - hold) / (end - hold) * np.pi / 2) ** 2
    else:
        x = x[: int(rate * OTHER_MAX_S)].copy()
    return rate, x


def envelope(x, rate):
    hop = max(1, int(rate * ENV_HOP_S))
    half = max(1, int(rate * ENV_WIN_S / 2))
    a = np.abs(x)
    centers = np.arange(0, len(x), hop)
    env = np.array([a[max(0, c - half): c + half + 1].max() for c in centers])
    db = 20 * np.log10(np.maximum(env, 1e-9))
    return centers, db


def centroid(x, rate, start, length, power=False):
    """頻譜重心（Hz）。power=False 用振幅加權（一般的算法），True 用能量加權（比較不會被高頻雜訊拉高）"""
    seg = x[start: start + length]
    if len(seg) < 16:
        return float("nan")
    seg = seg * np.hanning(len(seg))
    n = 8192
    mag = np.abs(np.fft.rfft(seg, n))
    f = np.fft.rfftfreq(n, 1 / rate)
    band = (f >= CENTROID_LO_HZ) & (f <= CENTROID_HI_HZ)
    m = mag[band] ** 2 if power else mag[band]
    if m.sum() <= 0:
        return float("nan")
    return float((f[band] * m).sum() / m.sum())


def analyze(path, pack):
    rate, x = load(path, pack)
    centers, db = envelope(x, rate)
    hop_s = ENV_HOP_S
    top = db.max()
    # 頭尾補一格很小的值，第一格或最後一格是峰也找得到
    padded = np.concatenate([[top - 120], db, [top - 120]])
    idx, props = find_peaks(
        padded,
        height=top - WITHIN_DB,
        distance=max(1, int(MIN_APART_S / hop_s)),
        prominence=PROMINENCE_DB,
    )
    idx = idx - 1
    events = []
    for k, p in enumerate(idx):
        peak_db = db[p]
        # 起點
        o = p
        lim = max(0, p - int(ONSET_MAX_S / hop_s))
        while o > lim and db[o] > peak_db - ONSET_BELOW_DB:
            o -= 1
        # 衰減到 -20 dB（包含後面接著來的撞擊，主撞擊的尾巴用這個）
        after = np.flatnonzero(db[p:] < peak_db - DECAY_DB)
        decay_ms = float(after[0] * hop_s * 1000) if len(after) else float((len(db) - p) * hop_s * 1000)
        events.append({
            "tMs": round(centers[p] / rate * 1000, 2),
            "onsetMs": round(centers[o] / rate * 1000, 2),
            "peak": float(10 ** (peak_db / 20)),
            "peakDb": round(float(peak_db - top), 1),
            "prominenceDb": round(float(props["prominences"][k]), 1),
            "_p": int(p),
            "_o": int(o),
            "_onset": int(centers[o]),
            "decayMs": round(decay_ms, 2),
            "decayCut": len(after) == 0,
        })
    events.sort(key=lambda e: e["tMs"])
    for i, e in enumerate(events):
        nxt = events[i + 1] if i + 1 < len(events) else None
        # 自己的衰減：只看到下一下的起點為止；還沒掉到 -20 dB 就照掉下去的速度推算
        end = nxt["_o"] if nxt else len(db)
        span = db[e["_p"]: max(e["_p"] + 1, end)]
        peak_db = db[e["_p"]]
        hit = np.flatnonzero(span < peak_db - DECAY_DB)
        if len(hit):
            own = float(hit[0] * hop_s * 1000)
        else:
            j = int(np.argmin(span))
            drop = float(peak_db - span[j])
            own = float(j * hop_s * 1000 * DECAY_DB / drop) if drop >= 6 and j > 0 else 99.0
        e["ownDecayMs"] = round(own, 2)
        # 頻譜重心（題目給的量法）：振幅加權、從起點開始 7 毫秒，碰到下一下的起點就停
        length = int(rate * CENTROID_WIN_S)
        if nxt:
            length = min(length, max(16, nxt["_onset"] - e["_onset"]))
        e["centroidHz"] = round(centroid(x, rate, e["_onset"], length))
        # 主撞擊的銳利度用這個：能量加權、從起點開始 20 毫秒（不切），低沉那幾套的低頻要 10～20 毫秒才長出來
        e["bodyHz"] = round(centroid(x, rate, e["_onset"], int(rate * BODY_WIN_S), power=True))
    file_peak = float(np.abs(x).max())
    return rate, x, events, file_peak


def is_clicky(e):
    return e["centroidHz"] > CLICK_CENTROID_HZ and e["ownDecayMs"] < CLICK_DECAY_MS


def pick(events):
    """回傳（主撞擊, 前一下或 None, 說明）"""
    loud = max(events, key=lambda e: e["peak"])
    # 能量重心低於 HUM_HZ 的不算前一下：那是低頻嗡聲每一圈的波峰（輕脆有幾個放開聲約 90 Hz，每 10 毫秒一個峰）
    before = [
        e for e in events
        if PRE_MIN_S * 1000 <= loud["tMs"] - e["tMs"] <= PRE_MAX_S * 1000 and e["bodyHz"] >= HUM_HZ
    ]
    after = [e for e in events if PRE_MIN_S * 1000 <= e["tMs"] - loud["tMs"] <= PRE_MAX_S * 1000]
    note = ""
    if not before and after and is_clicky(loud):
        # 最大聲的是前面那下又尖又短的喀，後面那一下比較悶、而且沒小太多（SWAP_WITHIN_DB 內）的才是觸底
        close = [e for e in after if e["tMs"] - loud["tMs"] <= SWAP_MAX_S * 1000]
        follow = max(close, key=lambda e: e["peak"]) if close else None
        if follow is None:
            return loud, None, "最大聲在前，後面隔超過 15 毫秒還有一下，照最大聲當觸底"
        if follow["centroidHz"] < loud["centroidHz"] and follow["peakDb"] >= loud["peakDb"] - SWAP_WITHIN_DB:
            return follow, loud, "最大聲在前且像喀，後面較悶的當觸底"
    if not before and after:
        note = "最大聲在前，後面還有一下，照最大聲當觸底"
    pre = max(before, key=lambda e: e["peak"]) if before else None
    return loud, pre, note


def attack_db(x, rate, onset, file_peak):
    seg = x[onset: onset + int(rate * ATTACK_S)]
    if len(seg) == 0 or file_peak <= 0:
        return float("-inf")
    rms = float(np.sqrt(np.mean(seg ** 2)))
    return 20 * np.log10(max(rms, 1e-9) / file_peak)


def files_of(pack, kind):
    pattern = {
        "down": rf"^keysound-{pack}-(\d+)\.wav$",
        "fn": rf"^keysound-{pack}-fn-(\d+)\.wav$",
        "up": rf"^keysound-{pack}-up-(\d+)\.wav$",
        "fnup": rf"^keysound-{pack}-fn-up-(\d+)\.wav$",
    }[kind]
    rx = re.compile(pattern)
    return sorted(p for p in SOUNDS.iterdir() if rx.match(p.name))


def measure_file(path, pack):
    rate, x, events, file_peak = analyze(path, pack)
    main, pre, note = pick(events)
    rec = {
        "file": path.name,
        "events": [{k: v for k, v in e.items() if not k.startswith("_")} for e in events],
        "main": {k: v for k, v in main.items() if not k.startswith("_")},
        "attackDb": round(attack_db(x, rate, main["_onset"], file_peak), 2),
        "filePeak": file_peak,
        "note": note,
    }
    if pre is not None:
        rec["pre"] = {k: v for k, v in pre.items() if not k.startswith("_")}
        rec["pre"]["kind"] = "click" if is_clicky(pre) else "bump"
        rec["pre"]["gapMs"] = round(main["tMs"] - pre["tMs"], 2)
        rec["pre"]["ratio"] = pre["peak"] / main["peak"]
    return rec


def med(values):
    return float(statistics.median(values))


def sharp(hz):
    v = np.log(hz / SHARP_LO_HZ) / np.log(SHARP_HI_HZ / SHARP_LO_HZ)
    return clamp(float(v), 0.1, 1.0)


def tail(decay_ms):
    return clamp(r5(decay_ms - 5), 0, 40)


def summarize(recs):
    """一組檔（同一套同一種）→ 中位數"""
    out = {
        "n": len(recs),
        "centroidHz": med([r["main"]["centroidHz"] for r in recs]),
        "bodyHz": med([r["main"]["bodyHz"] for r in recs]),
        "decayMs": med([r["main"]["decayMs"] for r in recs]),
        "attackDb": med([r["attackDb"] for r in recs]),
        "filePeak": med([r["filePeak"] for r in recs]),
        "mainPeak": med([r["main"]["peak"] for r in recs]),
        "mainTMs": med([r["main"]["tMs"] for r in recs]),
        "eventsMedian": med([len(r["events"]) for r in recs]),
    }
    with_pre = [r for r in recs if "pre" in r]
    out["preCount"] = len(with_pre)
    # 先把有前一下的都算出來，算不算這套有在 main() 的 settle_pre 決定
    if with_pre:
        clicks = [r for r in with_pre if r["pre"]["kind"] == "click"]
        kind = "click" if len(clicks) * 2 >= len(with_pre) else "bump"
        out["pre"] = {
            "kind": kind,
            "clickVotes": len(clicks),
            "centroidHz": med([r["pre"]["centroidHz"] for r in with_pre]),
            "decayMs": med([r["pre"]["ownDecayMs"] for r in with_pre]),
            "gapMs": med([r["pre"]["gapMs"] for r in with_pre]),
            "ratio": med([r["pre"]["ratio"] for r in with_pre]),
        }
    return out


def settle_pre(s):
    """這套的字鍵／放開算不算有前一下：過半的檔有就算；剛好一半時，要同一套別種檔（字鍵、大鍵、放開）也過半有才算。
    喀啦只有 2 個字鍵檔、1 個有，但大鍵和放開的檔都有，算；低沉的放開 10 個裡 5 個有，但字鍵 4/20、大鍵 1/3，不算。
    沒算的把 pre 拿掉，記在 preDropped"""
    def majority(kind):
        k = s.get(kind)
        return bool(k) and k["preCount"] * 2 > k["n"]

    def half(kind):
        k = s.get(kind)
        return bool(k) and k["preCount"] * 2 == k["n"]

    for kind in ["down", "fn", "up", "fnup"]:
        k = s.get(kind)
        if not k or "pre" not in k:
            continue
        others = [o for o in ["down", "fn", "up", "fnup"] if o != kind]
        if majority(kind):
            k["preRule"] = "過半"
        elif half(kind) and any(majority(o) for o in others):
            k["preRule"] = "剛好一半，別種檔過半有，算"
        else:
            k["preRule"] = "剛好一半，別種檔沒有過半，不算" if half(kind) else "沒過半，不算"
            k["preDropped"] = k.pop("pre")


def main():
    dump = "--dump" in sys.argv
    per_file = {}
    stats = {}
    for pack in PACKS:
        per_file[pack] = {}
        stats[pack] = {}
        for kind in ["down", "fn", "up", "fnup"]:
            recs = [measure_file(p, pack) for p in files_of(pack, kind)]
            per_file[pack][kind] = recs
            if recs:
                stats[pack][kind] = summarize(recs)
            if dump:
                for r in recs:
                    evs = "  ".join(
                        f"{e['tMs']:.1f}ms {e['peakDb']:+.1f}dB p{e['prominenceDb']:.0f} {e['centroidHz']}/{e['bodyHz']}Hz d{e['decayMs']:.1f}/{e['ownDecayMs']:.1f}"
                        for e in r["events"]
                    )
                    pre = r.get("pre")
                    pre_s = f" PRE {pre['kind']} gap {pre['gapMs']:.1f}" if pre else ""
                    print(f"{r['file']:34s} main {r['main']['tMs']:.1f}ms att {r['attackDb']:.1f}{pre_s} {r['note']} | {evs}")

    for pack in PACKS:
        settle_pre(stats[pack])

    # 力道：主撞擊前 10 毫秒的 RMS 比整檔峰值（dB），字鍵與大鍵放在一起排名
    pool = []
    for pack in PACKS:
        for kind in ["down", "fn"]:
            if kind in stats[pack]:
                pool.append((stats[pack][kind]["attackDb"], pack, kind))
    pool.sort()
    rank = {}
    for i, (_, pack, kind) in enumerate(pool):
        # 一樣的值拿平均名次
        same = [j for j, (v, _, _) in enumerate(pool) if abs(v - pool[i][0]) < 1e-9]
        rank[(pack, kind)] = statistics.mean(same) / (len(pool) - 1)

    def intensity(pack, kind):
        return INTENSITY_LO + (INTENSITY_HI - INTENSITY_LO) * rank[(pack, kind)]

    result = {}
    debug = {}
    for pack in PACKS:
        s = stats[pack]
        down = s["down"]
        letter_i = intensity(pack, "down")
        letter = {
            "intensity": r05(letter_i),
            "sharpness": r05(sharp(down["bodyHz"])),
            "tailMs": tail(down["decayMs"]),
        }
        if "fn" in s:
            fn = s["fn"]
            big = {
                "intensity": r05(intensity(pack, "fn")),
                "sharpness": r05(sharp(fn["bodyHz"])),
                "tailMs": tail(fn["decayMs"]),
            }
        else:
            big = {
                "intensity": r05(min(1.0, letter_i + 0.1)),
                "sharpness": r05(clamp(sharp(down["bodyHz"]) - 0.1, 0.1, 1.0)),
                "tailMs": letter["tailMs"],
            }
        if "pre" in down:
            p = down["pre"]
            pre = {
                "kind": p["kind"],
                "intensity": r05(clamp(letter_i * p["ratio"], 0.15, 0.75)),
                "sharpness": r05(sharp(p["centroidHz"])),
                "gapMs": int(round(p["gapMs"])),
            }
        else:
            pre = {"kind": "none", "intensity": 0, "sharpness": 0, "gapMs": 0}
        if "up" in s:
            up = s["up"]
            ratio = up["filePeak"] / down["filePeak"]
            rel_i = clamp(letter_i * ratio, 0.15, 0.5)
            release = {
                "intensity": r05(rel_i),
                "sharpness": r05(sharp(up["bodyHz"])),
                "tailMs": tail(up["decayMs"]),
            }
            if "pre" in up:
                p = up["pre"]
                release_pre = {
                    "kind": p["kind"],
                    "intensity": r05(clamp(rel_i * p["ratio"], 0.15, 0.75)),
                    "sharpness": r05(sharp(p["centroidHz"])),
                    "gapMs": int(round(p["gapMs"])),
                }
            else:
                release_pre = {"kind": "none", "intensity": 0, "sharpness": 0, "gapMs": 0}
        else:
            ratio = None
            release = {"intensity": 0, "sharpness": 0, "tailMs": 0}
            release_pre = {"kind": "none", "intensity": 0, "sharpness": 0, "gapMs": 0}
        result[pack] = {
            "letter": letter,
            "big": big,
            "pre": pre,
            "release": release,
            "releasePre": release_pre,
            "repeatIntensity": r05(0.6 * letter_i),
        }
        debug[pack] = {"stats": s, "upDownPeakRatio": ratio, "rank": {k: rank.get((pack, k)) for k in ["down", "fn"]}}

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    (OUT_DIR / "聲音量測.json").write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (OUT_DIR / "聲音量測-逐檔.json").write_text(
        json.dumps({"summary": debug, "files": per_file}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8"
    )
    for pack in PACKS:
        s = stats[pack]
        line = []
        for kind in ["down", "fn", "up", "fnup"]:
            if kind in s:
                k = s[kind]
                pre = k.get("pre")
                pre_s = f" pre[{pre['kind']} {pre['clickVotes']}/{k['preCount']} gap{pre['gapMs']:.1f} {pre['centroidHz']:.0f}Hz d{pre['decayMs']:.1f} r{pre['ratio']:.2f}]" if pre else f" pre{k['preCount']}/{k['n']}"
                line.append(f"{kind}: n{k['n']} t{k['mainTMs']:.1f} c{k['centroidHz']:.0f}/{k['bodyHz']:.0f} d{k['decayMs']:.1f} a{k['attackDb']:.1f} ev{k['eventsMedian']:.0f}{pre_s}")
        print(pack, "|", " | ".join(line))
    print(json.dumps(result, ensure_ascii=False))


if __name__ == "__main__":
    main()
