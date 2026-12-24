#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""生成简历修改前后对比图：原 PDF（可多页） vs 成果 PDF（1 页）。

用法
----
    python make_compare.py 原件.pdf 成果.pdf --out compare.png
    python make_compare.py 原件.pdf 成果.pdf --out compare.png --title "简历修改前后对比"

依赖
----
    pip install pymupdf pillow

说明
----
- 左侧放原 PDF 的全部页，右侧放成果 PDF；两侧按同一高度缩放。
- 图里含真实姓名 / 手机 / 邮箱 / 头像，交付时放客户私有目录，不要入库。
"""

from __future__ import annotations

import argparse
import os

try:
    import pymupdf
except ImportError:  # pragma: no cover
    raise SystemExit("需要 PyMuPDF：pip install pymupdf")

from PIL import Image, ImageDraw, ImageFont


def render(path: str, zoom: float):
    doc = pymupdf.open(path)
    pages = []
    for page in doc:
        pix = page.get_pixmap(matrix=pymupdf.Matrix(zoom, zoom), alpha=False)
        pages.append(Image.frombytes("RGB", (pix.width, pix.height), pix.samples))
    return pages


def fit_h(img: Image.Image, h: int) -> Image.Image:
    w = round(img.width * h / img.height)
    return img.resize((w, h), Image.LANCZOS)


def pick_font(path: str | None) -> str:
    candidates = [path] if path else []
    candidates += [
        r"C:\Windows\Fonts\msyh.ttc",
        r"C:\Windows\Fonts\simhei.ttf",
        "/System/Library/Fonts/PingFang.ttc",
        "/usr/share/fonts/truetype/noto/NotoSansCJK-Regular.ttc",
    ]
    for c in candidates:
        if c and os.path.exists(c):
            return c
    return ""


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("before", help="原简历 PDF")
    ap.add_argument("after", help="成果 PDF")
    ap.add_argument("--out", required=True, help="输出 PNG")
    ap.add_argument("--title", default="简历修改前后对比")
    ap.add_argument("--height", type=int, default=1600, help="单页渲染高度（px）")
    ap.add_argument("--zoom", type=float, default=3.0, help="PDF 渲染倍率")
    ap.add_argument("--font", default=None, help="中文字体路径，默认自动查找")
    a = ap.parse_args()

    H = a.height
    orig = [fit_h(p, H) for p in render(a.before, a.zoom)]
    new = [fit_h(p, H) for p in render(a.after, a.zoom)]

    margin, gap, label_h = 60, 22, 58
    top = margin + label_h
    left_w = sum(p.width for p in orig) + gap * (len(orig) - 1)
    divider_w = 96
    canvas_w = margin + left_w + divider_w + new[0].width + margin
    canvas_h = top + H + margin

    bg = (238, 241, 246)
    img = Image.new("RGB", (canvas_w, canvas_h), bg)
    d = ImageDraw.Draw(img)

    font_path = pick_font(a.font)
    def font(size: int):
        return ImageFont.truetype(font_path, size) if font_path else ImageFont.load_default()

    title_font, label_font = font(44), font(30)
    arrow_font = font(52)

    tw = d.textlength(a.title, font=title_font)
    d.text(((canvas_w - tw) / 2, 22), a.title, font=title_font, fill=(34, 40, 49))

    def paste_page(page: Image.Image, x: int, y: int) -> None:
        shadow = Image.new("RGB", (page.width + 10, page.height + 10), (208, 214, 222))
        img.paste(shadow, (x - 5, y - 5))
        img.paste(page, (x, y))
        d.rectangle([x - 1, y - 1, x + page.width, y + page.height], outline=(198, 204, 212))

    # 左侧：原简历全部页
    x = margin
    for page in orig:
        paste_page(page, x, top)
        x += page.width + gap
    left_center = margin + left_w / 2
    left_label = f"原简历 · {len(orig)} 页"
    lw = d.textlength(left_label, font=label_font)
    d.text((left_center - lw / 2, top - label_h + 8), left_label, font=label_font, fill=(90, 98, 110))

    # 中间箭头
    div_x = margin + left_w + divider_w / 2
    d.line([div_x, top + 10, div_x, top + H - 10], fill=(200, 206, 214), width=2)
    cy = top + H / 2
    r = 26
    d.ellipse([div_x - r, cy - r, div_x + r, cy + r], fill=(86, 149, 195))
    aw = d.textlength("→", font=arrow_font)
    d.text((div_x - aw / 2, cy - 38), "→", font=arrow_font, fill=(255, 255, 255))

    # 右侧：成果
    nx = margin + left_w + divider_w
    paste_page(new[0], nx, top)
    right_center = nx + new[0].width / 2
    right_label = f"修改后 · {len(new)} 页"
    rw = d.textlength(right_label, font=label_font)
    d.text((right_center - rw / 2, top - label_h + 8), right_label, font=label_font, fill=(46, 125, 82))

    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    img.save(a.out, "PNG")
    print(a.out, img.size)


if __name__ == "__main__":
    main()
