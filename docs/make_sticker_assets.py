#!/usr/bin/env python3
"""把成就貼紙原圖縮成 App 用的大小，放進 App/Assets.xcassets/Stickers/<代號>.imageset。

用法（在 repo 根目錄跑）：
    python -I docs/make_sticker_assets.py [邊長像素]

- 原圖在 .uiux/成就原型-2026-12-09/貼紙/<代號>.png（1024px、透明、含白邊），不改原檔；<代號>-v1.png 是舊版，不用。
- 預設縮成 640px（詳情頁貼紙約 220pt 寬，以 3x 算）；29 張加起來超過 4 MB 就依序改 512、480、448px 再做一次。
- 每張一個 imageset，只放一份 universal，Contents.json 照 AppLogo.imageset 的寫法。
- Stickers 資料夾 provides-namespace，App 裡用 Image("Stickers/T01") 取圖。
"""
from __future__ import annotations

import json
import os
import re
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, ".uiux", "成就原型-2026-12-09", "貼紙")
DST = os.path.join(ROOT, "App", "Assets.xcassets", "Stickers")
LIMIT = 4 * 1024 * 1024
CODE = re.compile(r"^[TSZG]\d\d\.png$")


def codes() -> list[str]:
    names = sorted(n for n in os.listdir(SRC) if CODE.match(n))
    return [n[:-4] for n in names]


def write_json(path: str, data: dict) -> None:
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(data, ensure_ascii=False, indent=2) + "\n")


def build(size: int) -> int:
    os.makedirs(DST, exist_ok=True)
    write_json(
        os.path.join(DST, "Contents.json"),
        {"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": True}},
    )
    total = 0
    for code in codes():
        folder = os.path.join(DST, f"{code}.imageset")
        os.makedirs(folder, exist_ok=True)
        image = Image.open(os.path.join(SRC, f"{code}.png")).convert("RGBA")
        image = image.resize((size, size), Image.LANCZOS)
        out = os.path.join(folder, f"{code}.png")
        image.save(out, format="PNG", optimize=True)
        write_json(
            os.path.join(folder, "Contents.json"),
            {"images": [{"filename": f"{code}.png", "idiom": "universal"}], "info": {"author": "xcode", "version": 1}},
        )
        total += os.path.getsize(out)
    return total


def main() -> None:
    first = int(sys.argv[1]) if len(sys.argv) > 1 else 640
    found = codes()
    if len(found) != 29:
        sys.exit(f"[make_sticker_assets] 應該有 29 張，找到 {len(found)} 張：{found}")
    # 2026-12-09 實測：640px 6.2 MB、512px 4.3 MB 都超過，480px 3.8 MB 才放得下
    sizes = [s for s in (first, 512, 480, 448) if s <= first]
    for size in sizes:
        total = build(size)
        if total <= LIMIT:
            break
        print(f"[make_sticker_assets] {size}px 共 {total / 1048576:.2f} MB，超過 4 MB，再縮一級")
    print(f"[make_sticker_assets] {len(found)} 張、{size}px、共 {total / 1048576:.2f} MB")


if __name__ == "__main__":
    main()
