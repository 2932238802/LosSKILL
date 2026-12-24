#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""内容与版式分离的简历渲染器：content.yml -> index.html (-> pdf)。

设计目的只有一个：**补料只改内容，不动版式**。
content.yml 里没有字号、边距、颜色，那些在 templates/style.css 里冻结；
所以第二版、第三版的网格与第一版完全一致，只有文字变了。

用法
----
    python build.py content.yml --out build/
    python build.py content.yml --out build/ --mask
    python build.py content.yml --out build/ --mask --pdf build/resume-masked.pdf

选项
----
    --css PATH     用指定样式覆盖默认网格（套客户模板时用）
    --mask         使用 content.yml 里的 mask 块渲染打码版
    --pdf PATH     顺带打印成 PDF（找 Edge / Chrome 的 headless）
    --check        只校验 content.yml 结构，不产出

content.yml 结构
----------------
    meta:                     # 真实信息；--mask 时被 mask 覆盖
      name: 张三
      tagline: 求职意向：C++ 杭州
      contacts: [13800000000, zs@example.com]
    mask:                     # 可选，打码版用
      name: 张**
      contacts: [138****00, z***@example.com]
    pages:                    # 显式分页：每页一个 section 列表
      - - title: 教育背景
          items:
            - line: 浙江工业大学 · 计算机科学与技术 · 本科      # 无 bullet 的单行条
              time: 2023-09 ~ 2027-06
        - title: 实习经历
          items:
            - org: 恒生电子
              role: 智能客服产品开发实习生
              stack: C++ / Java / Python
              time: 2026.07 - 2026.08
              subhead: 可选的小标题
              bullets:
                - 一句话一条，控制在 42-48 字
      - - title: 项目经历
          items: [...]
"""

from __future__ import annotations

import argparse
import html
import os
import re
import subprocess
import sys
from pathlib import Path

try:
    import yaml
except ImportError:  # pragma: no cover
    sys.stderr.write("需要 PyYAML：pip install pyyaml\n")
    raise

SKILL_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_CSS = SKILL_ROOT / "templates" / "style.css"

HTML_HEAD = """<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<title>{title}</title>
<link rel="stylesheet" href="{css}">
</head>
<body>
"""
HTML_TAIL = "</body>\n</html>\n"


def esc(value) -> str:
    return html.escape("" if value is None else str(value), quote=False)


def rich(value) -> str:
    """转义 + 支持 **重点** 行内轻加粗。"""
    s = esc(value)
    return re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", s)


def render_header(meta: dict, photo_href: str | None = None) -> str:
    contacts = meta.get("contacts") or []
    spans = "".join(f"<span>{esc(c)}</span>" for c in contacts)
    cls = "header has-photo" if photo_href else "header"
    out = [f'<div class="{cls}">']
    if photo_href:
        out.append(f'  <img class="photo" src="{esc(photo_href)}" alt="">')
    if meta.get("name"):
        out.append(f'  <div class="name">{esc(meta["name"])}</div>')
    if meta.get("tagline"):
        out.append(f'  <div class="tagline">{esc(meta["tagline"])}</div>')
    if contacts:
        out.append(f'  <div class="contacts">{spans}</div>')
    out.append("</div>")
    return "\n".join(out)


def render_item(item: dict) -> str:
    parts = ['<div class="item">']

    # 条目行：time / org / role 三个 span 顺序排列，靠 CSS 决定左对齐还是分列。
    # 没有 time 的条目（荣誉、证书这类）不占时间列，直接从版心左边界起排 ——
    # 否则会被网格塞进第 2 列，看起来像一段莫名缩进。
    head_parts = []
    if item.get("time"):
        head_parts.append(f'<span class="time">{esc(item["time"])}</span>')
    if item.get("line"):
        head_parts.append(f'<span class="org line-text">{rich(item["line"])}</span>')
    elif any(item.get(k) for k in ("org", "role", "stack")):
        if item.get("org"):
            head_parts.append(f'<span class="org"><span class="org-main">{rich(item["org"])}</span>'
                              + (f'<span class="stack">{rich(item["stack"])}</span>' if item.get("stack") else "")
                              + "</span>")
        if item.get("role"):
            head_parts.append(f'<span class="role">{rich(item["role"])}</span>')

    if head_parts:
        parts.append(f'  <div class="head">{"".join(head_parts)}</div>')

    if item.get("subhead"):
        parts.append(f'  <div class="subhead">{rich(item["subhead"])}</div>')

    bullets = item.get("bullets") or []
    if bullets:
        parts.append("  <ul>")
        for b in bullets:
            # 圆点是行内 span 而不是 ::before —— CSS 伪元素会被排到句子末尾，
            # 招聘系统按位置重建文本时就成了「…逻辑·」，读起来是坏的。
            parts.append(f'    <li><span class="dot">·</span>{rich(b)}</li>')
        parts.append("  </ul>")

    parts.append("</div>")
    return "\n".join(parts)


def render_section(sec: dict) -> str:
    out = [f'<div class="sec-title">{esc(sec.get("title", ""))}</div>']
    for item in sec.get("items") or []:
        out.append(render_item(item))
    return "\n".join(out)


def render_page(sections: list, header_html: str = "") -> str:
    """一页一个 .page 容器；头部只在第一页，且必须落在容器内，
    否则会多出一块高度把整页顶下去。"""
    out = ['<div class="page">']
    if header_html:
        out.append(header_html)
    for sec in sections or []:
        out.append(render_section(sec))
    out.append("</div>")
    return "\n".join(out)


def build_html(doc: dict, mask: bool, css_href: str, photo_href: str | None = None) -> str:
    meta = dict(doc.get("meta") or {})
    if mask:
        m = doc.get("mask") or {}
        for key in ("name", "tagline", "contacts"):
            if key in m:
                meta[key] = m[key]
        # 打码版一律不放头像
        photo_href = None

    pages = doc.get("pages") or []
    parts = []
    for idx, sections in enumerate(pages):
        parts.append(render_page(sections, render_header(meta, photo_href) if idx == 0 else ""))
    title = esc(meta.get("name") or "简历")
    return HTML_HEAD.format(title=title, css=css_href) + "\n".join(parts) + HTML_TAIL


def validate_doc(doc: dict) -> list[str]:
    problems = []
    if not isinstance(doc.get("pages"), list) or not doc["pages"]:
        problems.append("缺少 pages，且必须是非空列表")
        return problems
    for pi, sections in enumerate(doc["pages"], 1):
        if not isinstance(sections, list):
            problems.append(f"第 {pi} 页的 sections 不是列表")
            continue
        for sec in sections:
            if not sec.get("title"):
                problems.append(f"第 {pi} 页有 section 缺 title")
            for item in sec.get("items") or []:
                if not any(item.get(k) for k in ("org", "line", "bullets")):
                    problems.append(f"第 {pi} 页「{sec.get('title')}」下有条目既没有 org/line 也没有 bullets")
                for b in item.get("bullets") or []:
                    if len(b) > 60:
                        problems.append(
                            f"第 {pi} 页有一条 {len(b)} 字，超出一行（≤50 字）：{b[:20]}…")
    return problems


def find_browser() -> str | None:
    candidates = [
        r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
        r"C:\Program Files\Microsoft\Edge\Application\msedge.exe",
        r"C:\Program Files\Google\Chrome\Application\chrome.exe",
        r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe",
    ]
    for c in candidates:
        if os.path.exists(c):
            return c
    return None


def print_pdf(html_path: Path, pdf_path: Path) -> None:
    browser = find_browser()
    if not browser:
        raise SystemExit("找不到 Edge / Chrome，无法打印 PDF")
    pdf_path.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        browser,
        "--headless=new",
        "--disable-gpu",
        "--no-pdf-header-footer",
        "--print-to-pdf-no-header",
        f"--print-to-pdf={pdf_path}",
        html_path.resolve().as_uri(),
    ]
    subprocess.run(cmd, check=True, capture_output=True, timeout=120)
    if not pdf_path.exists() or pdf_path.stat().st_size < 1000:
        raise SystemExit(f"PDF 生成失败或为空：{pdf_path}")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("content")
    ap.add_argument("--out", default="build")
    ap.add_argument("--css", default=str(DEFAULT_CSS))
    ap.add_argument("--mask", action="store_true")
    ap.add_argument("--pdf", default=None)
    ap.add_argument("--check", action="store_true")
    a = ap.parse_args()

    src = Path(a.content)
    doc = yaml.safe_load(src.read_text(encoding="utf-8")) or {}

    problems = validate_doc(doc)
    if problems:
        sys.stderr.write("content.yml 有问题：\n")
        for p in problems:
            sys.stderr.write(f"  - {p}\n")
        return 1
    if a.check:
        print(f"ok: {src} ({len(doc['pages'])} 页)")
        return 0

    out_dir = Path(a.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    css_src = Path(a.css)
    css_dst = out_dir / "style.css"
    if css_src.resolve() != css_dst.resolve():
        css_dst.write_text(css_src.read_text(encoding="utf-8"), encoding="utf-8")

    # 头像：相对 content.yml 解析，复制进产物目录，HTML 用相对路径引用
    photo_href = None
    photo = (doc.get("meta") or {}).get("photo")
    if photo:
        photo_src = (src.parent / photo)
        if not photo_src.exists():
            sys.stderr.write(f"头像找不到：{photo_src}\n")
            return 1
        assets = out_dir / "assets"
        assets.mkdir(exist_ok=True)
        (assets / photo_src.name).write_bytes(photo_src.read_bytes())
        photo_href = f"assets/{photo_src.name}"

    suffix = "-masked" if a.mask else ""
    html_path = out_dir / f"index{suffix}.html"
    html_path.write_text(build_html(doc, a.mask, "style.css", photo_href), encoding="utf-8")
    print(f"html: {html_path}")

    if a.pdf:
        print_pdf(html_path, Path(a.pdf))
        print(f"pdf:  {a.pdf}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
