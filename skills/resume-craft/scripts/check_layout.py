#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""简历版式体检：量化「每一行是否填到行末」「整页是否填满」。

用法:
    python check_layout.py <resume.pdf> [--min-fill 0.75] [--min-page-fill 0.95] [--out report.txt]

判定口径
--------
* 正文宽度 = 该页所有文字包围盒的并集宽度
* 行填充比 = 该行包围盒宽度 / 正文宽度
* point = 一条 bullet 及其折行；以 · • ● - 开头的行开启新 point，
  上一行行宽顶到右边界（>= 0.95）时，下一行算它的折行
* bullet 允许折行；判定看它的**每一行**，任一行 < min_fill 即为「不达标条」
* 姓名 / 模块标题 / 机构行 / 联系方式属于结构行，单独统计，不参与判定
* 纵向填充率 = (最高行顶 - 最低行底) / 页面高，用来判断「整页是否填满」
"""

from __future__ import annotations

import argparse
import json
import sys
from dataclasses import dataclass, field

from pdfminer.high_level import extract_pages
from pdfminer.layout import LTChar, LTTextLineHorizontal

BULLET_CHARS = ("·", "•", "●", "▪", "-", "—", "–")
CONTINUE_END = "，、；：,;:（(《「【"


@dataclass
class Line:
    text: str
    x0: float
    x1: float
    y0: float
    y1: float
    size: float
    fill: float = 0.0

    @property
    def width(self) -> float:
        return self.x1 - self.x0


@dataclass
class Point:
    lines: list[Line] = field(default_factory=list)

    @property
    def text(self) -> str:
        return "".join(l.text for l in self.lines)

    @property
    def is_bullet(self) -> bool:
        return self.lines[0].text.startswith(BULLET_CHARS)

    @property
    def n_lines(self) -> int:
        return len(self.lines)

    @property
    def last_fill(self) -> float:
        return self.lines[-1].fill


def collect_lines(page_layout) -> list[Line]:
    out: list[Line] = []

    def walk(obj):
        if isinstance(obj, LTTextLineHorizontal):
            txt = obj.get_text().strip()
            if not txt:
                return
            sizes = [c.size for c in obj if isinstance(c, LTChar)]
            size = max(sizes) if sizes else 0.0
            out.append(Line(txt, obj.x0, obj.x1, obj.y0, obj.y1, round(size, 1)))
        elif hasattr(obj, "__iter__"):
            for child in obj:
                walk(child)

    walk(page_layout)
    out.sort(key=lambda l: (-round(l.y1, 0), l.x0))
    return merge_bullet_glyphs(out)


def merge_bullet_glyphs(lines: list[Line]) -> list[Line]:
    """HTML 渲染出的 PDF 里，li::before 生成的圆点常是独立文字对象。

    它会被当成单独一行（宽 10pt、填充比 0.02），并把真正的正文挤成「结构行」。
    这里把「只有一个圆点字符」的行并回同一基线的正文行。
    """
    out: list[Line] = []
    pending: Line | None = None
    for ln in lines:
        is_glyph = len(ln.text) <= 1 and ln.text[:1] in BULLET_CHARS
        if is_glyph:
            pending = ln
            continue
        if pending is not None and abs(pending.y0 - ln.y0) < 3.0:
            ln = Line(pending.text + ln.text, min(pending.x0, ln.x0), ln.x1,
                      min(pending.y0, ln.y0), max(pending.y1, ln.y1), ln.size)
        pending = None
        out.append(ln)
    return out


def group_points(lines: list[Line], wrap_fill: float = 0.95) -> list[Point]:
    """切分 point。

    以 bullet 开头的行开启新 point；否则，只有当上一行的行宽已经顶到右边界
    （fill >= wrap_fill，说明这句是被强制折行的）时，才并入上一个 point。
    这样既能抓到「一条 bullet 折成两三行」，又不会把后面的机构行 / 模块标题
    误吞进上一条正文。
    """
    points: list[Point] = []
    for ln in lines:
        starts = ln.text.startswith(BULLET_CHARS)
        wrapped = bool(points) and points[-1].lines[-1].fill >= wrap_fill
        if starts or not points or not wrapped:
            points.append(Point([ln]))
        else:
            points[-1].lines.append(ln)
    return points


def analyse(path: str, min_fill: float, min_page_fill: float) -> dict:
    rep = {"file": path, "min_fill": min_fill, "min_page_fill": min_page_fill, "pages": []}

    for pno, page in enumerate(extract_pages(path), start=1):
        lines = collect_lines(page)
        if not lines:
            rep["pages"].append({"page": pno, "empty": True})
            continue

        pw, ph = page.bbox[2] - page.bbox[0], page.bbox[3] - page.bbox[1]
        left, right = min(l.x0 for l in lines), max(l.x1 for l in lines)
        top, bottom = max(l.y1 for l in lines), min(l.y0 for l in lines)
        tw = right - left or 1.0
        for l in lines:
            l.fill = round(l.width / tw, 3)

        points = group_points(lines)
        bullets = [p for p in points if p.is_bullet]
        struct = [p for p in points if not p.is_bullet]

        # 判定：bullet 的**每一行**都要 >= min_fill，不看它占几行
        def worst(p: Point) -> float:
            return min(l.fill for l in p.lines)

        multi = [p for p in bullets if p.n_lines > 1]
        thin = [p for p in bullets if worst(p) < min_fill]
        vfill = round((top - bottom) / ph, 3)
        secs = [l for l in lines if 11.0 <= l.size <= 14.0 and len(l.text) <= 12]

        rep["pages"].append({
            "page": pno,
            "page_size_pt": [round(pw, 1), round(ph, 1)],
            "margins_pt": {"left": round(left, 1), "right": round(pw - right, 1),
                           "top": round(ph - top, 1), "bottom": round(bottom, 1)},
            "text_width_pt": round(tw, 1),
            "font_sizes": sorted({l.size for l in lines}),
            "line_count": len(lines),
            "bullet_count": len(bullets),
            "struct_count": len(struct),
            "vertical_fill": vfill,
            "vertical_fill_ok": vfill >= min_page_fill,
            "body_fill": {
                "min": round(min((worst(p) for p in bullets), default=1.0), 3),
                "mean": round(sum(worst(p) for p in bullets) / len(bullets), 3) if bullets else 1.0,
            },
            "multi_line_bullets": [
                {"lines": p.n_lines, "fills": [round(l.fill, 3) for l in p.lines],
                 "text": p.text[:60]}
                for p in multi
            ],
            "thin_bullets": [
                {"worst": round(worst(p), 3), "lines": p.n_lines,
                 "fills": [round(l.fill, 3) for l in p.lines], "text": p.text[:60]}
                for p in sorted(thin, key=worst)
            ],
            "section_titles": [l.text for l in secs],
        })
    return rep


def render_text(rep: dict) -> str:
    out = [
        f"文件: {rep['file']}",
        f"判定: 正文末行填充比 < {rep['min_fill']} 为半截行；最后一页纵向填充 < {rep['min_page_fill']} 为没填满",
        "",
    ]
    for p in rep["pages"]:
        if p.get("empty"):
            out.append(f"=== 第 {p['page']} 页: 空页 ===")
            continue
        m = p["margins_pt"]
        bf = p["body_fill"]
        out += [
            f"=== 第 {p['page']} 页 ===",
            f"页面 {p['page_size_pt'][0]}x{p['page_size_pt'][1]}pt  "
            f"边距 L{m['left']} R{m['right']} T{m['top']} B{m['bottom']}pt  正文宽 {p['text_width_pt']}pt",
            f"字号 {p['font_sizes']}  总行 {p['line_count']}  正文条 {p['bullet_count']}  结构行 {p['struct_count']}",
            f"纵向填充 {p['vertical_fill']}  {'OK' if p['vertical_fill_ok'] else '不足'}",
            f"正文填充 min={bf['min']} mean={bf['mean']}  "
            f"折行条={len(p['multi_line_bullets'])}  不达标条={len(p['thin_bullets'])}",
        ]
        if p["section_titles"]:
            out.append("模块: " + " / ".join(p["section_titles"]))
        if p["multi_line_bullets"]:
            out.append(f"-- 折行正文 {len(p['multi_line_bullets'])} 条（允许，但每行都要 ≥{rep['min_fill']}）--")
            for b in p["multi_line_bullets"]:
                out.append(f"   [{b['lines']}行 {b['fills']}] {b['text']}")
        if p["thin_bullets"]:
            out.append(f"-- 不达标正文 {len(p['thin_bullets'])} 条（有行宽 < {rep['min_fill']}）--")
            for b in p["thin_bullets"]:
                out.append(f"   [最窄 {b['worst']}  {b['fills']}] {b['text']}")
        out.append("")
    return "\n".join(out)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("pdf")
    ap.add_argument("--min-fill", type=float, default=0.75)
    ap.add_argument("--min-page-fill", type=float, default=0.95)
    ap.add_argument("--out", default=None)
    ap.add_argument("--json", action="store_true")
    a = ap.parse_args()

    rep = analyse(a.pdf, a.min_fill, a.min_page_fill)
    body = json.dumps(rep, ensure_ascii=False, indent=2) if a.json else render_text(rep)
    if a.out:
        with open(a.out, "w", encoding="utf-8") as fh:
            fh.write(body)
        pages = len(rep["pages"])
        multi = sum(len(p.get("multi_line_bullets", [])) for p in rep["pages"])
        thin = sum(len(p.get("thin_bullets", [])) for p in rep["pages"])
        print(f"written={a.out} pages={pages} multi_line={multi} thin={thin}")
    else:
        sys.stdout.reconfigure(encoding="utf-8")
        print(body)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
