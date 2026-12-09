"""把貼紙縮成 256／大圖尺寸的 WebP，base64 塞進原型 HTML 的 `var IMG={...};` 那一行。
用法：python -I docs/embed_stickers.py <貼紙資料夾> <成就原型.html> [大圖邊長=512]
"""
import base64
import io
import json
import os
import re
import sys
from PIL import Image

src, html_path = sys.argv[1], sys.argv[2]
big = int(sys.argv[3]) if len(sys.argv) > 3 else 512
codes = sorted(f[:-4] for f in os.listdir(src) if re.fullmatch(r"[TSZG]\d\d\.png", f))
assert len(codes) == 29, codes


def webp(im, size, q):
    buf = io.BytesIO()
    im.resize((size, size), Image.LANCZOS).save(buf, "WEBP", quality=q, alpha_quality=90, method=6)
    return "data:image/webp;base64," + base64.b64encode(buf.getvalue()).decode("ascii")


data = {}
for c in codes:
    im = Image.open(os.path.join(src, c + ".png")).convert("RGBA")
    data[c] = {"s": webp(im, 256, 82), "l": webp(im, big, 80)}

line = "var IMG=" + json.dumps(data, separators=(",", ":")) + ";"
with open(html_path, "r", encoding="utf-8") as f:
    html = f.read()
new, n = re.subn(r"^var IMG=.*;$", lambda m: line, html, count=1, flags=re.M)
assert n == 1, "找不到 var IMG= 那一行"
with open(html_path, "w", encoding="utf-8", newline="\n") as f:
    f.write(new)
print("ok", len(codes), "codes, img bytes", len(line), "html bytes", len(new.encode("utf-8")))
