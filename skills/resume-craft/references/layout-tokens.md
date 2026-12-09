# 版式令牌：把 A4 简历的网格落成 CSS 变量

这份文件解决一个问题：**不要每次重画版式，也不要每处硬编码尺寸。**
把下面一组变量贴进 `style.css`，之后所有调整只改这一个块。

## 1. 变量表

```css
:root {
  /* ---- 纸张 ---- */
  --page-w: 210mm;
  --page-h: 297mm;
  --pad-t: 16mm;
  --pad-b: 14mm;
  --pad-x: 16mm;
  /* 正文宽 = 210 - 16 - 16 = 178mm ≈ 504pt */

  /* ---- 字号阶梯（最多三档 + 一档次要） ---- */
  --fs-name: 19pt;
  --fs-sec: 11.5pt;
  --fs-body: 10pt;
  --fs-meta: 9pt;

  /* ---- 行距与间距 ---- */
  --lh-body: 1.5;
  --gap-sec: 9pt;      /* 模块之间 */
  --gap-item: 3.5pt;   /* 同一机构下的条目之间 */
  --gap-head: 2pt;     /* 机构名与第一条 bullet 之间 */

  /* ---- 缩进 ---- */
  --indent-bullet: 12pt;  /* ul 左缩进 */
  --indent-text: 10pt;    /* bullet 点与正文之间 */

  /* ---- 色彩（一个主色 + 中性灰） ---- */
  --ink: #1a1a1a;
  --sub: #666666;      /* 不低于 #666，否则打印发虚 */
  --line: #d8d8d8;
  --accent: #2c4a6e;

  /* ---- 字体 ---- */
  --font-cjk: "Source Han Sans SC", "Noto Sans SC", "Microsoft YaHei", sans-serif;
  --font-lat: Inter, "Source Han Sans SC", sans-serif;
}
```

## 2. 页面骨架

```css
@page { size: A4; margin: 0; }

body {
  margin: 0;
  font: var(--fs-body)/var(--lh-body) var(--font-cjk);
  color: var(--ink);
  -webkit-font-smoothing: antialiased;
}

.page {
  width: var(--page-w);
  height: var(--page-h);
  padding: var(--pad-t) var(--pad-x) var(--pad-b);
  overflow: hidden;          /* 溢出必须被发现，不许静默裁掉 */
  position: relative;
  break-after: page;
}
.page:last-child { break-after: auto; }
```

`overflow: hidden` 的用途是让溢出「看得见地消失」，配合验收时人工检查；
更好的做法是先给容器加临时 `outline: 1px solid red` 看是否顶边。

## 3. 条目结构

```css
.sec-title {
  font-size: var(--fs-sec);
  font-weight: 700;
  color: var(--accent);
  border-bottom: 1px solid var(--line);
  padding-bottom: 3px;
  margin: var(--gap-sec) 0 5px;
}

.item { margin-bottom: var(--gap-item); break-inside: avoid; }

.head {
  display: flex;
  justify-content: space-between;  /* 机构名左、时间右 */
  align-items: baseline;
  gap: 8px;
  margin-bottom: var(--gap-head);
}
.org { font-weight: 700; }
.stack { font-size: var(--fs-meta); color: var(--sub); font-weight: 400; }
.time  { font-size: var(--fs-meta); color: var(--sub); white-space: nowrap; }

ul { margin: 0 0 0 var(--indent-bullet); padding: 0; list-style: none; }
li { position: relative; padding-left: var(--indent-text); }
li::before {
  content: "·";
  position: absolute; left: 0;
  color: var(--accent);
}
```

## 4. 字宽换算（决定每条写多少字）

| 正文宽 | 字号 | 每行汉字数 | 单行条建议 | 两行条末行最少 |
|---|---|---|---|---|
| 178mm（边距 16mm） | 10pt | 48–50 | 42–48 字 | 36 字 |
| 178mm | 10.5pt | 46–48 | 40–46 字 | 35 字 |
| 170mm（边距 20mm） | 10pt | 46–48 | 40–46 字 | 35 字 |

英文与数字按半角计（约为汉字一半宽）。公式：**目标字数 ≈ 每行汉字数 × 期望行数**，再上下留 3 字余量。

## 5. 打印成 PDF

用 Chromium 内核（Edge / Chrome）的 headless 打印，命令形如：

```
msedge --headless=new --disable-gpu --no-pdf-header-footer ^
       --print-to-pdf="out.pdf" "file:///绝对路径/index.html"
```

注意：

- `--no-pdf-header-footer` 与 `--print-to-pdf-no-header` 二者按浏览器版本二选一，
  打印完先看页眉页脚有没有被带上。
- `@page { margin: 0 }` 必须写，否则会和浏览器默认页边距叠加，正文宽比设计值窄。
- 字体默认子集嵌入；交付前确认中文没有变成方块（换个没装该字体的机器打开看一眼）。
- 不要用图片代替文字，招聘系统解析不了 PDF 里的图片文字。
