#!/usr/bin/env bash
# 脚本自测：在 mktemp 沙箱中回归 CR-002 的脚本行为，不修改仓库文件。
#
# 覆盖：
#   - worklog 追加 / 全键去重 / --time 格式 / 同秒 -2 后缀
#   - finish-report 回填（带后缀标题）/ 幂等 / 无锚点 WARN / 不同报告不去重
#   - 无 python3 时的相对链接（realpath 回退）/ python3 与 realpath 都无时 exit 2
#   - usage 完整性（17 个脚本 -h，含头部插行后仍完整）
#   - capability_index query 空结果（T-001 回归）
#   - init-docs 骨架生成与幂等（不覆盖已有文件）
#   - check-docs 树契约 / G1 门禁 / 未登记路径 / 报告命名 / 拆分目录
#   - workflow-status 按当前 CR 选信封 / 无活动 CR（CR-008）
#   - dispatch / route-change / new-report 的简报、分级与报告骨架
#   - worktree 创建/幂等/清理、脏工作区与未合入分支保护
#   - context-pack 四层切片、摘要抽取、预算警告与落盘
#   - guard 守卫：段首解析 / 拆分选项 / 大小写 / 凭据读 / 审计脱敏
#   - check-docs current_cr 空值不回落候选、缺字段才回退（CR-008）
#   - find_latest_report 按 mtime 取最新 -rN（CR-008）
#
# 用法：
#   ./scripts/selftest.sh
#   SELFTEST_SRC_DIR=/tmp/broken/scripts ./scripts/selftest.sh   # 指定待测脚本目录（故障注入演示）
#
# 选项：
#   -h, --help   显示本帮助
#
# 已知限制（CR-002 评审 P3，不在本自测范围，未改行为）：
#   --force 重跑会追加 AUTH；--time 帮助文案未展开；CHANGELOG 缺失未断言。

set -uo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
src_dir="${SELFTEST_SRC_DIR:-$repo_root/scripts}"

usage() {
  # 截取开头连续注释块（直到第一行代码），不依赖固定行号（设计 §6.4）
  awk '
    NR == 1 { next }
    /^#/ { while (pending > 0) { print ""; pending-- }
           line = $0; sub(/^# ?/, "", line); print line; started = 1; next }
    /^[[:space:]]*$/ { if (started) pending++; next }
    { exit }
  ' "$0"
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    *) echo "Error: 未知选项 $1" >&2; exit 2 ;;
  esac
done

[ -d "$src_dir" ] || { echo "Error: 待测脚本目录不存在：$src_dir" >&2; exit 2; }
for f in worklog.sh finish-report.sh; do
  [ -f "$src_dir/$f" ] || { echo "Error: 缺少 $src_dir/$f" >&2; exit 2; }
done

sandbox="$(mktemp -d "${TMPDIR:-/tmp}/losskill-selftest.XXXXXX")" || exit 2
cleanup() {
  if [ "${SELFTEST_KEEP:-0}" = "1" ]; then
    echo "保留下沙箱：$sandbox" >&2
  else
    rm -rf "$sandbox"
  fi
}
trap cleanup EXIT INT TERM

pass_n=0
fail_n=0
pass() { printf 'PASS  %s\n' "$1"; pass_n=$((pass_n + 1)); }
fail() { printf 'FAIL  %s\n' "$1" >&2; fail_n=$((fail_n + 1)); }
skip() { printf 'SKIP  %s\n' "$1"; }

count_rows() {
  [ -f "$1" ] || { echo 0; return; }
  local n
  n="$(grep -cE '^\| LOG-' "$1" 2>/dev/null)" || n=0
  echo "${n:-0}"
}
count_log_lines() {
  [ -f "$1" ] || { echo 0; return; }
  local n
  n="$(grep -cE '^- 工作日志：' "$1" 2>/dev/null)" || n=0
  echo "${n:-0}"
}

# ---- 沙箱：复制待测脚本与最小夹具 ----
sb_scripts="$sandbox/scripts"
work="$sandbox/work"
mkdir -p "$sb_scripts" "$work"
cp "$src_dir/worklog.sh" "$src_dir/finish-report.sh" "$sb_scripts/"
chmod +x "$sb_scripts/worklog.sh" "$sb_scripts/finish-report.sh"
wlog="$sb_scripts/worklog.sh"
freport="$sb_scripts/finish-report.sh"

meta_block() {
  printf '<!-- report-meta\n'
  printf 'role: dev\n'
  printf 'gate: G2\n'
  printf 'cr: CR-002\n'
  printf 'task: T-099\n'
  printf 'status: 完成\n'
  printf 'action: %s\n' "$1"
  printf 'commit: -\n'
  printf 'auth_level: -\n'
  printf 'auth_action: -\n'
  printf 'auth_policy: -\n'
  printf 'auth_evidence: -\n'
  printf 'auth_scope: -\n'
  printf 'auth_expires: 随 CR 结束\n'
  printf 'auth_key: -\n'
  printf '%s\n' '-->'
}

# ---- 1. worklog 追加 ----
wl1="$work/wl-append.md"
out1="$("$wlog" --file "$wl1" --role dev --gate G2 --cr CR-002 --task T-097 \
  --action "追加测试" --report - 2>/dev/null)"
rc1=$?
if [ "$rc1" -eq 0 ] && [ "$(count_rows "$wl1")" -eq 1 ] \
  && grep -qF '追加测试' "$wl1" \
  && printf '%s' "$out1" | grep -qE '^LOG-[0-9]{8}-[0-9]{6}'; then
  pass "worklog 追加（1 行，输出 LOG ID）"
else
  fail "worklog 追加（rc=$rc1 rows=$(count_rows "$wl1") out=$out1）"
fi

# ---- 2. worklog 全键去重 ----
wl2="$work/wl-dedup.md"
"$wlog" --file "$wl2" --role dev --gate G2 --cr CR-002 --task T-096 \
  --action "去重测试" --report "r.md" >/dev/null 2>&1
"$wlog" --file "$wl2" --role dev --gate G2 --cr CR-002 --task T-096 \
  --action "去重测试" --report "r.md" >/dev/null 2>"$work/dedup.err"
if [ "$(count_rows "$wl2")" -eq 1 ] && grep -q '\[skip\]' "$work/dedup.err"; then
  pass "worklog 全键去重（同键仅 1 行）"
else
  fail "worklog 全键去重（rows=$(count_rows "$wl2")）"
fi

# ---- 3. --time 格式统一 ----
wl3="$work/wl-time.md"
id3="$("$wlog" --file "$wl3" --role dev --gate G2 --cr CR-002 --task T-095 \
  --action "时间格式" --time "2026-11-20 10:00:00" 2>/dev/null)"
if [ "$id3" = "LOG-20261120-100000" ]; then
  pass "--time 格式（LOG-YYYYMMDD-HHMMSS）"
else
  fail "--time 格式（got=$id3）"
fi

# ---- 4. 同秒 -2 后缀 ----
wl4="$work/wl-suffix.md"
id4a="$("$wlog" --file "$wl4" --role dev --gate G2 --cr CR-002 --task T-094 \
  --action "同秒甲" --time "2026-11-20 11:11:11" 2>/dev/null)"
id4b="$("$wlog" --file "$wl4" --role dev --gate G2 --cr CR-002 --task T-094 \
  --action "同秒乙" --time "2026-11-20 11:11:11" 2>/dev/null)"
if [ "$id4a" = "LOG-20261120-111111" ] && [ "$id4b" = "LOG-20261120-111111-2" ]; then
  pass "同秒 -2 后缀"
else
  fail "同秒 -2 后缀（a=$id4a b=$id4b）"
fi

# ---- 5. finish-report 带后缀标题回填 + 幂等 ----
repA="$work/repA.md"
wlA="$work/wl-A.md"
{
  printf '## Dev Agent 交付报告 — T-099\n\n'
  meta_block "带后缀标题回填"
  printf '正文开始。\n'
} > "$repA"
"$freport" --report "$repA" --worklog "$wlA" --no-auth >/dev/null 2>"$work/errA1"
"$freport" --report "$repA" --worklog "$wlA" --no-auth >/dev/null 2>"$work/errA2"
if [ "$(count_rows "$wlA")" -eq 1 ] && [ "$(count_log_lines "$repA")" -eq 1 ]; then
  pass "finish-report 带后缀标题回填 + 幂等（1 行 / 1 条）"
else
  fail "finish-report 带后缀标题回填 + 幂等（rows=$(count_rows "$wlA") loglines=$(count_log_lines "$repA")）"
fi

# ---- 6. finish-report 无后缀标题回填 + 幂等（回归） ----
repB="$work/repB.md"
wlB="$work/wl-B.md"
{
  printf '## 报告\n\n'
  meta_block "无后缀标题回填"
  printf '\n正文。\n'
} > "$repB"
"$freport" --report "$repB" --worklog "$wlB" --no-auth >/dev/null 2>&1
"$freport" --report "$repB" --worklog "$wlB" --no-auth >/dev/null 2>&1
if [ "$(count_rows "$wlB")" -eq 1 ] && [ "$(count_log_lines "$repB")" -eq 1 ]; then
  pass "finish-report 无后缀标题回填 + 幂等（1 行 / 1 条）"
else
  fail "finish-report 无后缀标题回填 + 幂等（rows=$(count_rows "$wlB") loglines=$(count_log_lines "$repB")）"
fi

# ---- 7. finish-report 无锚点 WARN，WORKLOG 仍 1 行 ----
repC="$work/repC.md"
wlC="$work/wl-C.md"
{
  meta_block "无锚点 WARN"
  printf '正文直接开始，无空行、无标题。\n'
} > "$repC"
"$freport" --report "$repC" --worklog "$wlC" --no-auth >/dev/null 2>"$work/errC1"
"$freport" --report "$repC" --worklog "$wlC" --no-auth >/dev/null 2>"$work/errC2"
if [ "$(count_rows "$wlC")" -eq 1 ] \
  && grep -q '未找到日志插入点' "$work/errC1" \
  && grep -q '未找到日志插入点' "$work/errC2"; then
  pass "finish-report 无锚点 WARN + 幂等（1 行）"
else
  fail "finish-report 无锚点 WARN + 幂等（rows=$(count_rows "$wlC")）"
fi

# ---- 8. 不同报告（不同 action）不误去重 ----
repD="$work/repD.md"
repE="$work/repE.md"
wlDE="$work/wl-DE.md"
{ printf '## 报告\n\n'; meta_block "动作甲"; printf '\n正文。\n'; } > "$repD"
{ printf '## 报告\n\n'; meta_block "动作乙"; printf '\n正文。\n'; } > "$repE"
"$freport" --report "$repD" --worklog "$wlDE" --no-auth >/dev/null 2>&1
"$freport" --report "$repE" --worklog "$wlDE" --no-auth >/dev/null 2>&1
if [ "$(count_rows "$wlDE")" -eq 2 ]; then
  pass "不同报告不误去重（2 行）"
else
  fail "不同报告不误去重（rows=$(count_rows "$wlDE")）"
fi

# ---- 9/10. 受限 PATH 夹具 ----
make_bin() { # $1=目标目录 $2=是否包含 realpath(1/0)
  local dir="$1" want_realpath="$2" c p
  mkdir -p "$dir"
  for c in bash dirname basename awk grep sed date mktemp cat mv rm tr mkdir head tail wc cut sort uniq; do
    p="$(command -v "$c" 2>/dev/null || true)"
    if [ -n "$p" ]; then
      printf '#!/bin/sh\nexec "%s" "$@"\n' "$p" > "$dir/$c"
      chmod +x "$dir/$c"
    fi
  done
  if [ "$want_realpath" = "1" ]; then
    p="$(command -v realpath 2>/dev/null || true)"
    if [ -n "$p" ]; then
      printf '#!/bin/sh\nexec "%s" "$@"\n' "$p" > "$dir/realpath"
      chmod +x "$dir/realpath"
    fi
  fi
}

# ---- 9. 无 python3、有 realpath → 相对链接 ----
bin_rp="$sandbox/bin-realpath"
make_bin "$bin_rp" 1
if [ -e "$bin_rp/realpath" ]; then
  wlP="$work/wl-P.md"
  mkdir -p "$work/reports"
  { printf '## 报告\n\n'; meta_block "无 python3 路径"; printf '\n正文。\n'; } > "$work/reports/repP.md"
  PATH="$bin_rp" "$freport" --report "$work/reports/repP.md" --worklog "$wlP" \
    --no-auth >/dev/null 2>"$work/errP"
  rcP=$?
  linkP="$(grep -oE '\[[^]]*\]\([^)]*\)' "$wlP" 2>/dev/null | head -1)"
  if [ "$rcP" -eq 0 ] && [ "$(count_rows "$wlP")" -eq 1 ] \
    && [ -n "$linkP" ] && ! printf '%s' "$linkP" | grep -q '](/'; then
    pass "无 python3、有 realpath → 相对链接"
  else
    fail "无 python3、有 realpath（rc=$rcP link=$linkP）"
  fi
else
  skip "无 python3 相对链接（本机缺少 realpath）"
fi

# ---- 10. python3 与 realpath 都无 → exit 2 ----
bin_norp="$sandbox/bin-nonerealpath"
make_bin "$bin_norp" 0
repQ="$work/repQ.md"
{ printf '## 报告\n\n'; meta_block "两者都无"; printf '\n正文。\n'; } > "$repQ"
PATH="$bin_norp" "$freport" --report "$repQ" --worklog "$work/wl-Q.md" \
  --no-auth >/dev/null 2>"$work/errQ"
rcQ=$?
if [ "$rcQ" -eq 2 ] && grep -qE '无法计算相对路径|缺少 python3 与 realpath' "$work/errQ" \
  && [ ! -s "$work/wl-Q.md" ]; then
  pass "python3 与 realpath 都无 → exit 2 且不写链接"
else
  fail "python3 与 realpath 都无（rc=$rcQ）"
fi

# ---- 11. usage 完整性（17 个脚本 -h） ----
usage_scripts=(
  "$repo_root/scripts/bootstrap-project.sh"
  "$repo_root/scripts/check-docs.sh"
  "$repo_root/scripts/context-pack.sh"
  "$repo_root/scripts/dispatch.sh"
  "$repo_root/scripts/finish-report.sh"
  "$repo_root/scripts/init-docs.sh"
  "$repo_root/scripts/install-claude-config.sh"
  "$repo_root/scripts/install-git-hooks.sh"
  "$repo_root/scripts/install-vscode-config.sh"
  "$repo_root/scripts/new-report.sh"
  "$repo_root/scripts/new-skill.sh"
  "$repo_root/scripts/route-change.sh"
  "$repo_root/scripts/sync-skills.sh"
  "$repo_root/scripts/worklog.sh"
  "$repo_root/scripts/workflow-status.sh"
  "$repo_root/scripts/worktree.sh"
  "$repo_root/setup.sh"
)
usage_bad=""
for s in "${usage_scripts[@]}"; do
  [ -f "$s" ] || { usage_bad="$usage_bad ${s##*/}:missing"; continue; }
  hout="$("$s" -h 2>/dev/null)"
  hrc=$?
  [ "$hrc" -eq 0 ] && [ -n "$hout" ] || usage_bad="$usage_bad ${s##*/}:rc=$hrc"
done
fin_h="$("$repo_root/scripts/finish-report.sh" -h 2>/dev/null)"
wlog_h="$("$repo_root/scripts/worklog.sh" -h 2>/dev/null)"
ws_h="$("$repo_root/scripts/workflow-status.sh" -h 2>/dev/null)"
dsp_h="$("$repo_root/scripts/dispatch.sh" -h 2>/dev/null)"
rch_h="$("$repo_root/scripts/route-change.sh" -h 2>/dev/null)"
nrp_h="$("$repo_root/scripts/new-report.sh" -h 2>/dev/null)"
wt_h="$("$repo_root/scripts/worktree.sh" -h 2>/dev/null)"
cpk_h="$("$repo_root/scripts/context-pack.sh" -h 2>/dev/null)"
if [ -z "$usage_bad" ] \
  && printf '%s' "$fin_h" | grep -q -- '--backfill' \
  && printf '%s' "$fin_h" | grep -q -- '--project-root' \
  && printf '%s' "$wlog_h" | grep -q -- '--time' \
  && printf '%s' "$ws_h" | grep -q -- '--check' \
  && printf '%s' "$dsp_h" | grep -q -- '--preheat' \
  && printf '%s' "$rch_h" | grep -q -- '--files' \
  && printf '%s' "$nrp_h" | grep -q -- '--light' \
  && printf '%s' "$wt_h" | grep -q -- '--root' \
  && printf '%s' "$cpk_h" | grep -q -- '--brain-lines'; then
  pass "usage 完整性（17 个脚本 -h 且关键选项齐全）"
else
  fail "usage 完整性（问题：${usage_bad:-关键选项缺失}）"
fi

# ---- 12. usage 头部插行后仍完整（不依赖固定行号） ----
head_fr="$sandbox/scripts/finish-report-head.sh"
{
  head -1 "$src_dir/finish-report.sh"
  printf '# 测试：额外插入的头部注释行，应不影响 usage 截取。\n'
  tail -n +2 "$src_dir/finish-report.sh"
} > "$head_fr"
chmod +x "$head_fr"
hout2="$("$head_fr" -h 2>/dev/null)"
if printf '%s' "$hout2" | grep -q -- '--force' \
  && printf '%s' "$hout2" | grep -q -- '--dry-run'; then
  pass "usage 头部插行后仍完整"
else
  fail "usage 头部插行（关键选项缺失）"
fi

# ---- 13. query 空结果（T-001 回归） ----
cap_py="$repo_root/skills/leverage-protocol/scripts/capability_index.py"
if command -v python3 >/dev/null 2>&1 && python3 -c "pass" >/dev/null 2>&1 && [ -f "$cap_py" ]; then
  idx_out="$sandbox/index.json"
  qout="$(python3 "$cap_py" query qqqzzz --roots "$repo_root/skills" --out "$idx_out" 2>&1)"
  qrc=$?
  if [ "$qrc" -eq 1 ] \
    && printf '%s' "$qout" | grep -q '没有匹配' \
    && ! printf '%s' "$qout" | grep -q 'Traceback'; then
    pass "query qqqzzz 空结果（无匹配，exit 1，无 traceback）"
  else
    fail "query qqqzzz 空结果（rc=$qrc）"
  fi
else
  skip "query 空结果（缺少 python3 或 capability_index.py）"
fi

# ---- 14. init-docs 生成完整骨架 ----
docs_sb="$sandbox/docs-init"
mkdir -p "$docs_sb"
"$repo_root/scripts/init-docs.sh" "$docs_sb" --name Demo >"$work/init1.out" 2>"$work/init1.err"
rc_init=$?
if [ "$rc_init" -eq 0 ] && [ -f "$docs_sb/DOCS_CONTRACT.md" ] && [ -f "$docs_sb/04-tasks.md" ] \
  && [ -f "$docs_sb/reports/review-index.md" ] && [ -d "$docs_sb/reports/archive" ] \
  && [ -d "$docs_sb/assets" ]; then
  pass "init-docs 生成完整骨架"
else
  fail "init-docs 生成完整骨架（rc=$rc_init）"
fi

# ---- 15. init-docs 幂等（不覆盖已有文件） ----
printf 'SENTINEL\n' >> "$docs_sb/STATUS.md"
"$repo_root/scripts/init-docs.sh" "$docs_sb" --name Demo >/dev/null 2>&1
if grep -q SENTINEL "$docs_sb/STATUS.md"; then
  pass "init-docs 幂等（不覆盖已有文件）"
else
  fail "init-docs 幂等（已存在文件被覆盖）"
fi

# ---- 16. check-docs 骨架树检查通过 ----
"$repo_root/scripts/check-docs.sh" "$docs_sb" >"$work/check1.out" 2>&1
rc_tree=$?
if [ "$rc_tree" -eq 0 ] && grep -q 'OK' "$work/check1.out"; then
  pass "check-docs 骨架树检查通过"
else
  fail "check-docs 骨架树检查（rc=$rc_tree）"
fi

# ---- 17. check-docs G1 拦截空骨架 ----
"$repo_root/scripts/check-docs.sh" "$docs_sb" --gate g1 >"$work/check2.out" 2>&1
rc_g1empty=$?
if [ "$rc_g1empty" -ne 0 ] && grep -q 'G1' "$work/check2.out"; then
  pass "check-docs G1 拦截空骨架"
else
  fail "check-docs G1 空骨架（rc=$rc_g1empty）"
fi

# ---- 18. 补齐 CR/R/AC/T 与 STATUS 后 G1 通过 ----
printf '\n### CR-001 Demo\n- 状态：已确认\n' >> "$docs_sb/00-requirements-intake.md"
printf '\n### R-001 Demo\n- AC-001-1 demo\n' >> "$docs_sb/01-requirements.md"
printf '\n### T-001 Demo\n- DoR: ok\n' >> "$docs_sb/04-tasks.md"
sed -i 's/G1 已确认：否/G1 已确认：是/' "$docs_sb/STATUS.md"
"$repo_root/scripts/check-docs.sh" "$docs_sb" --gate g1 >"$work/check3.out" 2>&1
rc_g1ok=$?
if [ "$rc_g1ok" -eq 0 ]; then
  pass "check-docs G1 补齐后通过"
else
  fail "check-docs G1 补齐后（rc=$rc_g1ok）：$(tr '\n' ' ' < "$work/check3.out")"
fi

# ---- 19. 未登记目录报错 ----
mkdir -p "$docs_sb/plans"; : > "$docs_sb/plans/x.md"
"$repo_root/scripts/check-docs.sh" "$docs_sb" >"$work/check4.out" 2>&1
rc_unknown=$?
if [ "$rc_unknown" -ne 0 ] && grep -q '未登记目录' "$work/check4.out"; then
  pass "check-docs 拦截未登记目录"
else
  fail "check-docs 未登记目录（rc=$rc_unknown）"
fi
rm -rf "$docs_sb/plans"

# ---- 20. 报告命名不规范报错 ----
: > "$docs_sb/reports/progress.md"
"$repo_root/scripts/check-docs.sh" "$docs_sb" >"$work/check5.out" 2>&1
rc_badname=$?
if [ "$rc_badname" -ne 0 ] && grep -q '命名不规范' "$work/check5.out"; then
  pass "check-docs 拦截不规范报告名"
else
  fail "check-docs 报告命名（rc=$rc_badname）"
fi
rm -f "$docs_sb/reports/progress.md"

# ---- 21. 允许 assets/ 与规范报告名 ----
mkdir -p "$docs_sb/assets"; : > "$docs_sb/assets/diagram.png"
: > "$docs_sb/reports/dev-2026-11-25-T-001.md"
"$repo_root/scripts/check-docs.sh" "$docs_sb" >"$work/check6.out" 2>&1
rc_allow=$?
if [ "$rc_allow" -eq 0 ]; then
  pass "check-docs 允许 assets/ 与规范报告名"
else
  fail "check-docs 允许路径（rc=$rc_allow）：$(tr '\n' ' ' < "$work/check6.out")"
fi

# ---- 22. 编号文档不能同时是文件与目录 ----
mkdir -p "$docs_sb/04-tasks"; : > "$docs_sb/04-tasks/README.md"
"$repo_root/scripts/check-docs.sh" "$docs_sb" >"$work/check7.out" 2>&1
rc_dup=$?
if [ "$rc_dup" -ne 0 ] && grep -q '同时存在' "$work/check7.out"; then
  pass "check-docs 拦截同编号文件+目录"
else
  fail "check-docs 同编号文件+目录（rc=$rc_dup）"
fi
rm -rf "$docs_sb/04-tasks"

# ---- 23. 核心文件缺失报错 ----
mv "$docs_sb/00-overview.md" "$docs_sb/00-overview.bak"
"$repo_root/scripts/check-docs.sh" "$docs_sb" >"$work/check8.out" 2>&1
rc_missing=$?
if [ "$rc_missing" -ne 0 ] && grep -q '不存在' "$work/check8.out"; then
  pass "check-docs 拦截缺失核心文件"
else
  fail "check-docs 缺失核心文件（rc=$rc_missing）"
fi
mv "$docs_sb/00-overview.bak" "$docs_sb/00-overview.md"

# ---- 23b. 任务总览与任务卡状态一致 ----
task_mm="$work/task-mismatch"
cp -r "$docs_sb" "$task_mm"
# 先补一条真实总览行与带状态的卡片，再把总览改成 DONE 制造不一致
sed -i 's/^### T-001 Demo$/### T-001 Demo（状态：TODO）/' "$task_mm/04-tasks.md"
sed -i '/^| T-xxx | 待填写 | TODO |/a | T-001 | Demo | TODO | R-001 | S | Dev | — | |' "$task_mm/04-tasks.md"
sed -i 's/^| T-001 | Demo | TODO |/| T-001 | Demo | DONE |/' "$task_mm/04-tasks.md"
"$repo_root/scripts/check-docs.sh" "$task_mm" >"$work/check-task-mismatch.out" 2>&1
rc_task_mm=$?
if [ "$rc_task_mm" -ne 0 ] && grep -q '任务卡' "$work/check-task-mismatch.out"; then
  pass "check-docs 拦截任务总览与任务卡状态不一致"
else
  fail "check-docs 任务总览一致性（rc=$rc_task_mm）"
fi

# ---- 24. finish-report A1w 只记 WORKLOG，不写台账 ----
auth_root="$work/authroot"
mkdir -p "$auth_root"
auth_ledger="$auth_root/AUTHORIZATIONS.md"
auth_wl="$auth_root/WORKLOG.md"
printf '# 授权台账\n<!-- auth:rows -->\n' > "$auth_ledger"
repW="$work/rep-A1w.md"
cat > "$repW" <<'EOF'
## Dev Agent 开发报告
<!-- report-meta
role: dev
gate: G2
cr: CR-002
task: T-100
status: 完成
action: A1w 写入改动
commit: -
auth_level: A1w
auth_action: 改代码
auth_policy: POLICY-CR-002
auth_evidence: validate 通过
auth_scope: src/
auth_expires: 随 CR 结束
auth_key: CR-002:T-100:改代码:A1w
-->
- 结论：完成
EOF
"$freport" --report "$repW" --project-root "$auth_root" >/dev/null 2>"$work/errA1w"
if [ "$(grep -cE '^## AUTH-' "$auth_ledger")" -eq 0 ] \
  && [ "$(count_rows "$auth_wl")" -eq 1 ] \
  && grep -q 'A1w' "$work/errA1w"; then
  pass "finish-report A1w 只记 WORKLOG、不写台账"
else
  fail "finish-report A1w（auth=$(grep -cE '^## AUTH-' "$auth_ledger") rows=$(count_rows "$auth_wl")）"
fi

# ---- 25. finish-report A1c 由 Review 写台账 ----
repR="$work/rep-A1c.md"
cat > "$repR" <<'EOF'
## Review Agent 评审报告
<!-- report-meta
role: review
gate: G3
cr: CR-002
task: T-100
status: 通过
action: 评审通过并批准提交
commit: -
auth_level: A1c
auth_action: 提交 T-100 的 2 个文件
auth_policy: POLICY-CR-002
auth_evidence: git diff --stat 2 files
auth_scope: branch=feat/x, commit=待生成
auth_expires: 随 CR 结束
auth_key: CR-002:T-100:提交:A1c
-->
- 结论：通过
EOF
"$freport" --report "$repR" --project-root "$auth_root" >/dev/null 2>&1
authid="$(grep -oE '^## AUTH-[0-9-]+' "$auth_ledger" | head -1 | sed 's/^## //')"
if [ -n "$authid" ] && grep -q '级别：A1c' "$auth_ledger"; then
  pass "finish-report A1c 写台账（$authid）"
else
  fail "finish-report A1c 写台账"
fi

# ---- 26. finish-report --backfill 回填 commit 且幂等 ----
"$freport" --backfill --auth "$authid" --commit deadbee --project-root "$auth_root" >/dev/null 2>&1
"$freport" --backfill --auth "$authid" --commit deadbee --project-root "$auth_root" >/dev/null 2>&1
if [ "$(grep -c -- '- Commit：deadbee' "$auth_ledger")" -eq 1 ]; then
  pass "finish-report --backfill 回填 commit（幂等）"
else
  fail "finish-report --backfill（count=$(grep -c -- '- Commit：deadbee' "$auth_ledger")）"
fi

# ---- 27. 旧值 A1 按 A1c 处理并提示 ----
repLegacy="$work/rep-A1.md"
sed 's/auth_level: A1c/auth_level: A1/; s/提交 T-100 的 2 个文件/提交旧值/; s/auth_key: .*/auth_key: CR-002:T-100:旧值:A1/' "$repR" > "$repLegacy"
"$freport" --report "$repLegacy" --project-root "$auth_root" >/dev/null 2>"$work/errLegacy"
if grep -q '已废弃' "$work/errLegacy" && grep -q '级别：A1c' "$auth_ledger"; then
  pass "finish-report 旧值 A1 → A1c 并提示"
else
  fail "finish-report 旧值 A1 兼容"
fi

# ---- 28. check-docs g2.5 / g3.5 ----
wsproj="$work/wsproj"
mkdir -p "$wsproj"
# 模板默认「当前 CR：无」；CR-008 起空值在 g2.5/g3.5 会 ERROR，这里显式写当前 CR
sed -i 's/^- 当前 CR：.*/- 当前 CR：CR-001/' "$docs_sb/STATUS.md"
printf '# 工作日志\n| ID | 时间 | 角色 | 门禁 | CR / T | 做了什么 | 报告 | Commit | AUTH | 状态 |\n|---|---|---|---|---|---|---|---|---|---|\n<!-- worklog:rows -->\n' > "$docs_sb/WORKLOG.md"
"$repo_root/scripts/check-docs.sh" "$docs_sb" --gate g2.5 --project-root "$wsproj" >"$work/check-g25-miss.out" 2>&1
rc_g25_miss=$?
printf '| LOG-9 | 2026-11-26 | steward | G2.5 | CR-001 / T-001 | 合并增量 | - | - | - | 完成 |\n' >> "$docs_sb/WORKLOG.md"
"$repo_root/scripts/check-docs.sh" "$docs_sb" --gate g2.5 --project-root "$wsproj" >"$work/check-g25-ok.out" 2>&1
rc_g25_ok=$?
"$repo_root/scripts/check-docs.sh" "$docs_sb" --gate g3.5 --project-root "$wsproj" >"$work/check-g35-miss.out" 2>&1
rc_g35_miss=$?
printf '\n- G3.5 豁免：单模块\n' >> "$docs_sb/STATUS.md"
"$repo_root/scripts/check-docs.sh" "$docs_sb" --gate g3.5 --project-root "$wsproj" >"$work/check-g35-ok.out" 2>&1
rc_g35_ok=$?
if [ "$rc_g25_miss" -ne 0 ] && [ "$rc_g25_ok" -eq 0 ] \
  && [ "$rc_g35_miss" -ne 0 ] && [ "$rc_g35_ok" -eq 0 ]; then
  pass "check-docs g2.5/g3.5 门禁检查与豁免"
else
  fail "check-docs g2.5/g3.5（g25=$rc_g25_miss/$rc_g25_ok g35=$rc_g35_miss/$rc_g35_ok）"
fi

# ---- 28b. check-docs g2.5 取 STATUS 当前 CR，而非 intake 最大 CR（回归 P1） ----
docs_cr="$work/docs-cr"
cp -r "$docs_sb" "$docs_cr"
wsproj_cr="$work/wsproj-cr"
mkdir -p "$wsproj_cr"
# STATUS 显式写当前 CR=CR-001（覆盖模板的「当前 CR：无」，确保走到 sed 分支）
sed -i 's/^- 当前 CR：.*/- 当前 CR：CR-001/' "$docs_cr/STATUS.md"
# intake 追加一个编号更大的候选，复现「回退取最大 CR」会被误判的场景
printf '\n### CR-999 候选（未受理）\n- 状态：候选\n' >> "$docs_cr/00-requirements-intake.md"
printf '# 工作日志\n| ID | 时间 | 角色 | 门禁 | CR / T | 做了什么 | 报告 | Commit | AUTH | 状态 |\n|---|---|---|---|---|---|---|---|---|---|\n' > "$docs_cr/WORKLOG.md"
printf '| LOG-9 | 2026-11-26 | steward | G2.5 | CR-001 / T-001 | 合并增量 | - | - | - | 完成 |\n' >> "$docs_cr/WORKLOG.md"
"$repo_root/scripts/check-docs.sh" "$docs_cr" --gate g2.5 --project-root "$wsproj_cr" >"$work/check-g25-cr.out" 2>&1
rc_g25_cr=$?
# 通过即证明取到的是 CR-001；若误取 CR-999，WORKLOG 无匹配行，必然非零
if [ "$rc_g25_cr" -eq 0 ]; then
  pass "check-docs g2.5 取 STATUS 当前 CR（不误取 intake 最大 CR-999）"
else
  fail "check-docs g2.5 当前 CR（rc=$rc_g25_cr）：$(tr '\n' ' ' < "$work/check-g25-cr.out")"
fi

# ---- 29. workflow-status 只读诊断 ----
"$repo_root/scripts/workflow-status.sh" "$docs_sb" --project-root "$sandbox" >"$work/ws.out" 2>&1
rc_ws=$?
if [ "$rc_ws" -eq 0 ] && grep -q '当前门禁' "$work/ws.out" && grep -q '下一步' "$work/ws.out"; then
  pass "workflow-status 输出门禁与下一步"
else
  fail "workflow-status（rc=$rc_ws）"
fi

# ---- 30. workflow-status 按当前 CR 选信封（CR-008 / AC-012-1） ----
env_docs="$work/env-docs"
env_proj="$work/env-proj"
mkdir -p "$env_docs" "$env_proj"
printf '# STATUS\n\n- 当前 CR：CR-008\n- 当前门禁：G2\n- G1 已确认：是\n' > "$env_docs/STATUS.md"
printf '### CR-001\n- 状态：已完成\n### CR-008\n- 状态：进行中\n' > "$env_docs/00-requirements-intake.md"
cat > "$env_proj/AUTHORIZATIONS.md" <<'EOF'
## 范围信封（CR-001）
policy: POLICY-CR-001
expires: 2026-11-27
max_commits: 3

## 范围信封（CR-008）
policy: POLICY-CR-008
expires: 2026-12-03
max_commits: 1
EOF
"$repo_root/scripts/workflow-status.sh" "$env_docs" --project-root "$env_proj" >"$work/ws-env1.out" 2>&1
rc_env1=$?
if [ "$rc_env1" -eq 0 ] && grep -q 'POLICY-CR-008' "$work/ws-env1.out" \
  && ! grep -q 'POLICY-CR-001' "$work/ws-env1.out"; then
  pass "workflow-status 按当前 CR 选信封（CR-008，不取首条 CR-001）"
else
  fail "workflow-status 选信封（rc=$rc_env1）：$(tr '\n' ' ' < "$work/ws-env1.out")"
fi

# ---- 31. workflow-status 当前 CR 为「无」→ 无活动 CR（AC-012-2 / AC-013-1） ----
sed -i 's/^- 当前 CR：.*/- 当前 CR：无/' "$env_docs/STATUS.md"
"$repo_root/scripts/workflow-status.sh" "$env_docs" --project-root "$env_proj" >"$work/ws-env2.out" 2>&1
rc_env2=$?
if [ "$rc_env2" -eq 0 ] && grep -q '当前 CR：无' "$work/ws-env2.out" \
  && grep -q '无活动 CR' "$work/ws-env2.out" \
  && ! grep -q 'POLICY-CR-' "$work/ws-env2.out"; then
  pass "workflow-status 当前 CR 为「无」→ 无活动 CR，不回退候选 policy"
else
  fail "workflow-status 无活动 CR（rc=$rc_env2）：$(tr '\n' ' ' < "$work/ws-env2.out")"
fi

# ---- 32. workflow-status 单条 policy 正常显示 + 无匹配回退标注（AC-012-3） ----
cat > "$env_proj/AUTHORIZATIONS.md" <<'EOF'
## 范围信封（CR-008）
policy: POLICY-CR-008
expires: 2026-12-03
max_commits: 1
EOF
sed -i 's/^- 当前 CR：.*/- 当前 CR：CR-008/' "$env_docs/STATUS.md"
"$repo_root/scripts/workflow-status.sh" "$env_docs" --project-root "$env_proj" >"$work/ws-env3.out" 2>&1
rc_env3=$?
if [ "$rc_env3" -eq 0 ] && grep -q 'POLICY-CR-008' "$work/ws-env3.out" \
  && ! grep -q '回退' "$work/ws-env3.out"; then
  pass "workflow-status 单条 policy 正常显示"
else
  fail "workflow-status 单条 policy（rc=$rc_env3）：$(tr '\n' ' ' < "$work/ws-env3.out")"
fi
# 无匹配：当前 CR=CR-005，只有 CR-008 信封 → 回退并标注
sed -i 's/^- 当前 CR：.*/- 当前 CR：CR-005/' "$env_docs/STATUS.md"
"$repo_root/scripts/workflow-status.sh" "$env_docs" --project-root "$env_proj" >"$work/ws-env4.out" 2>&1
if grep -q 'POLICY-CR-008' "$work/ws-env4.out" && grep -q '回退' "$work/ws-env4.out"; then
  pass "workflow-status 无匹配信封回退最后一条并标注"
else
  fail "workflow-status 无匹配回退：$(tr '\n' ' ' < "$work/ws-env4.out")"
fi

# ---- 33. check-docs g2.5 当前 CR 为空 → ERROR，不回退候选（AC-013-2） ----
g25_empty_docs="$work/g25-empty-docs"
cp -r "$docs_sb" "$g25_empty_docs"
sed -i 's/^- 当前 CR：.*/- 当前 CR：无/' "$g25_empty_docs/STATUS.md"
printf '\n### CR-999 候选（未受理）\n- 状态：候选\n' >> "$g25_empty_docs/00-requirements-intake.md"
g25_empty_proj="$work/g25-empty-proj"
mkdir -p "$g25_empty_proj"
printf '# 工作日志\n| ID | 时间 | 角色 | 门禁 | CR / T | 做了什么 | 报告 | Commit | AUTH | 状态 |\n|---|---|---|---|---|---|---|---|---|---|\n' > "$g25_empty_docs/WORKLOG.md"
printf '| LOG-9 | 2026-11-26 | steward | G2.5 | CR-999 / T-001 | 合并增量 | - | - | - | 完成 |\n' >> "$g25_empty_docs/WORKLOG.md"
"$repo_root/scripts/check-docs.sh" "$g25_empty_docs" --gate g2.5 --project-root "$g25_empty_proj" >"$work/g25-empty.out" 2>&1
rc_g25_empty=$?
if [ "$rc_g25_empty" -ne 0 ] && grep -q '未给出当前 CR' "$work/g25-empty.out"; then
  pass "check-docs g2.5 当前 CR 为空 → ERROR（不回退候选 CR-999）"
else
  fail "check-docs g2.5 空当前 CR（rc=$rc_g25_empty）"
fi

# ---- 34. check-docs current_cr 缺字段时回退 intake 最大编号（AC-013-3） ----
fb_docs="$work/fallback-docs"
cp -r "$docs_sb" "$fb_docs"
sed -i '/^- 当前 CR：/d' "$fb_docs/STATUS.md"
printf '\n### CR-002\n- 状态：进行中\n' >> "$fb_docs/00-requirements-intake.md"
fb_proj="$work/fallback-proj"
mkdir -p "$fb_proj"
printf '# 工作日志\n| ID | 时间 | 角色 | 门禁 | CR / T | 做了什么 | 报告 | Commit | AUTH | 状态 |\n|---|---|---|---|---|---|---|---|---|---|\n' > "$fb_docs/WORKLOG.md"
printf '| LOG-9 | 2026-11-26 | steward | G2.5 | CR-002 / T-001 | 合并增量 | - | - | - | 完成 |\n' >> "$fb_docs/WORKLOG.md"
"$repo_root/scripts/check-docs.sh" "$fb_docs" --gate g2.5 --project-root "$fb_proj" >"$work/fallback.out" 2>&1
rc_fb=$?
if [ "$rc_fb" -eq 0 ]; then
  pass "check-docs 缺「当前 CR」字段 → 回退 intake 最大编号"
else
  fail "check-docs 缺字段回退（rc=$rc_fb）：$(tr '\n' ' ' < "$work/fallback.out")"
fi

# ---- 35. find_latest_report 按 mtime 取最新，-r2 优于 base（AC-014-1） ----
lr_docs="$work/lr-docs"
cp -r "$docs_sb" "$lr_docs"
rm -f "$lr_docs"/reports/review-[0-9]*.md
printf '正文没有结论。\n' > "$lr_docs/reports/review-2026-11-25-T-001.md"
printf '结论：有条件通过\n' > "$lr_docs/reports/review-2026-11-25-T-001-r2.md"
touch -t 202611251000 "$lr_docs/reports/review-2026-11-25-T-001.md"
touch -t 202611251200 "$lr_docs/reports/review-2026-11-25-T-001-r2.md"
"$repo_root/scripts/check-docs.sh" "$lr_docs" --gate g3 >"$work/lr-r2.out" 2>&1
rc_lr_r2=$?
if [ "$rc_lr_r2" -eq 0 ] && ! grep -q '缺少合法结论' "$work/lr-r2.out"; then
  pass "check-docs G3 按 mtime 读取最新 -r2 报告（base 无结论不误判）"
else
  fail "check-docs 最新报告 r2（rc=$rc_lr_r2）：$(tr '\n' ' ' < "$work/lr-r2.out")"
fi

# ---- 36. 无 -rN 时仍取唯一/最新报告（AC-014-2） ----
rm -f "$lr_docs/reports/review-2026-11-25-T-001-r2.md"
printf '结论：通过\n' > "$lr_docs/reports/review-2026-11-25-T-001.md"
"$repo_root/scripts/check-docs.sh" "$lr_docs" --gate g3 >"$work/lr-base.out" 2>&1
rc_lr_base=$?
if [ "$rc_lr_base" -eq 0 ] && ! grep -q '缺少合法结论' "$work/lr-base.out"; then
  pass "check-docs G3 无 -rN 时取唯一报告"
else
  fail "check-docs 无 rN 报告（rc=$rc_lr_base）：$(tr '\n' ' ' < "$work/lr-base.out")"
fi

# ---- 37. dispatch 生成简报并提取任务/信封 ----
dsp_script="$repo_root/scripts/dispatch.sh"
d_docs="$work/dispatch-docs"
d_proj="$work/dispatch-proj"
mkdir -p "$d_docs/reports" "$d_proj"
cat > "$d_docs/STATUS.md" <<'EOF'
# STATUS

- 当前 CR：CR-008
- 当前门禁：G2
- G1 已确认：是
- 并行组：PG-1 = T-012
EOF
cat > "$d_docs/04-tasks.md" <<'EOF'
## T-012 实现限流（状态：TODO）

- 规模：M
- 验证方式：
  - `cargo test`
- 涉及文件/模块：`src/api/`
EOF
cat > "$d_proj/PROJECT_BRAIN.md" <<'EOF'
# PROJECT_BRAIN
> 状态：L2 已验证
EOF
cat > "$d_proj/AUTHORIZATIONS.md" <<'EOF'
## 范围信封（CR-008）
policy: POLICY-CR-008
expires: 2026-12-03
max_commits: 2
EOF
dsp_out="$(bash "$dsp_script" "$d_docs" --role dev --task T-012 --project-root "$d_proj" 2>&1)"
dsp_rc=$?
if [ "$dsp_rc" -eq 0 ] \
  && printf '%s' "$dsp_out" | grep -qF '【项目路径】' \
  && printf '%s' "$dsp_out" | grep -qF 'CR-008' \
  && printf '%s' "$dsp_out" | grep -qF 'T-012' \
  && printf '%s' "$dsp_out" | grep -qF 'POLICY-CR-008' \
  && printf '%s' "$dsp_out" | grep -qF '规模 M' \
  && printf '%s' "$dsp_out" | grep -qF 'cargo test' \
  && printf '%s' "$dsp_out" | grep -qF '主模型' \
  && printf '%s' "$dsp_out" | grep -qF 'reports/dev-'; then
  pass "dispatch 生成简报（CR/T/信封/任务字段/模型/报告路径）"
else
  fail "dispatch 简报（rc=$dsp_rc）：$(printf '%s' "$dsp_out" | tr '\n' ' ' | head -c 300)"
fi

# ---- 38. dispatch 缺大脑标缺失、无活动 CR 不声称已确认 ----
d2_docs="$work/dispatch2-docs"
d2_proj="$work/dispatch2-proj"
mkdir -p "$d2_docs" "$d2_proj"
printf '# STATUS\n\n- 当前 CR：无\n- 当前门禁：G0\n- G1 已确认：否\n' > "$d2_docs/STATUS.md"
dsp2_out="$(bash "$dsp_script" "$d2_docs" --role dev --task T-099 --project-root "$d2_proj" 2>&1)"
if printf '%s' "$dsp2_out" | grep -qF '【项目大脑】缺失' \
  && printf '%s' "$dsp2_out" | grep -qF '无活动 CR' \
  && ! printf '%s' "$dsp2_out" | grep -qF '用户已确认 G1'; then
  pass "dispatch 缺大脑/无活动 CR 时不编造授权"
else
  fail "dispatch 缺大脑/无 CR（out=$(printf '%s' "$dsp2_out" | tr '\n' ' ' | head -c 300)）"
fi

# ---- 39. dispatch --preheat 只读 ----
dsp3_out="$(bash "$dsp_script" "$d_docs" --role dev --task T-012 --project-root "$d_proj" --preheat 2>&1)"
if printf '%s' "$dsp3_out" | grep -qF 'A0 只读调研' \
  && printf '%s' "$dsp3_out" | grep -qF '不写代码' \
  && printf '%s' "$dsp3_out" | grep -qF '快模型'; then
  pass "dispatch --preheat 生成 A0 调研简报"
else
  fail "dispatch --preheat（out=$(printf '%s' "$dsp3_out" | tr '\n' ' ' | head -c 300)）"
fi

# ---- 40. route-change 分级路由 ----
rch_script="$repo_root/scripts/route-change.sh"
r_docs_out="$(bash "$rch_script" --files "LosAngelousDocs/01-requirements.md AGENTS.md")"
r_src_out="$(bash "$rch_script" --files "src/a.ts src/b.ts src/c.ts src/d.ts")"
r_auth_out="$(bash "$rch_script" --files "migrations/001.sql")"
r_dep_out="$(bash "$rch_script" --files "package.json")"
if printf '%s' "$r_docs_out" | grep -qF '分级：S' \
  && printf '%s' "$r_docs_out" | grep -qF '可豁免' \
  && printf '%s' "$r_src_out" | grep -qF '分级：M' \
  && printf '%s' "$r_src_out" | grep -qF '完整流程' \
  && printf '%s' "$r_auth_out" | grep -qF '分级：L' \
  && printf '%s' "$r_auth_out" | grep -qF 'A3' \
  && printf '%s' "$r_auth_out" | grep -qF '必须启动' \
  && printf '%s' "$r_dep_out" | grep -qF 'A2'; then
  pass "route-change 分级（文档 S / 4 文件 M / 迁移 L+A3 / 依赖 A2）"
else
  fail "route-change 分级（docs=$(printf '%s' "$r_docs_out" | tr '\n' ' ' | head -c 120)）"
fi

# ---- 41. new-report 生成/拒绝覆盖/--light ----
nrp_script="$repo_root/scripts/new-report.sh"
nr_task="T-777"
nr_path="$docs_sb/reports/dev-$(date +%Y-%m-%d)-$nr_task.md"
bash "$nrp_script" "$docs_sb" --role dev --task "$nr_task" >/dev/null 2>&1
nr_rc=$?
bash "$nrp_script" "$docs_sb" --role dev --task "$nr_task" >/dev/null 2>&1
nr_rc2=$?
nr_light="T-778"
bash "$nrp_script" "$docs_sb" --role dev --task "$nr_light" --light >/dev/null 2>&1
nr_light_path="$docs_sb/reports/dev-$(date +%Y-%m-%d)-$nr_light.md"
light_sections="$(grep -c '^## ' "$nr_light_path" 2>/dev/null || echo 0)"
if [ "$nr_rc" -eq 0 ] && [ -f "$nr_path" ] \
  && grep -qF 'role: dev' "$nr_path" && grep -qF 'cr: CR-001' "$nr_path" \
  && [ "$nr_rc2" -ne 0 ] && [ "$light_sections" -eq 4 ]; then
  pass "new-report 生成/拒绝覆盖/--light 精简"
else
  fail "new-report（rc=$nr_rc rc2=$nr_rc2 light=$light_sections path=$nr_path）"
fi

# ---- 42. new-report 骨架可被 finish-report 解析 ----
sed -i 's/^action: 待填写/action: 骨架联调/' "$nr_path"
fr_out="$("$repo_root/scripts/finish-report.sh" --report "$nr_path" --worklog "$work/wl-nr.md" --no-auth --dry-run 2>&1)"
fr_rc=$?
if [ "$fr_rc" -eq 0 ] && printf '%s' "$fr_out" | grep -q 'WORKLOG (dry-run)' \
  && printf '%s' "$fr_out" | grep -qF 'CR-001'; then
  pass "new-report 骨架可被 finish-report 解析"
else
  fail "new-report 骨架联调（rc=$fr_rc）：$fr_out"
fi

# ---- 43. worktree 创建 / 幂等 / 列表 / path ----
wt_script="$repo_root/scripts/worktree.sh"
wt_proj="$sandbox/wt-project"
wt_root="$sandbox/wt-root"
mkdir -p "$wt_proj"
git -C "$wt_proj" init -q -b main >/dev/null 2>&1
git -C "$wt_proj" config user.email selftest@example.com
git -C "$wt_proj" config user.name Selftest
git -C "$wt_proj" config core.autocrlf false
printf 'base\n' > "$wt_proj/base.txt"
git -C "$wt_proj" add base.txt >/dev/null 2>&1
git -C "$wt_proj" commit -q -m base >/dev/null 2>&1

wt_create_out="$(bash "$wt_script" create T-900 --project-root "$wt_proj" --root "$wt_root" 2>&1)"
wt_create_rc=$?
wt_create_again="$(bash "$wt_script" create T-900 --project-root "$wt_proj" --root "$wt_root" 2>&1)"
wt_again_rc=$?
wt_list_out="$(bash "$wt_script" list --project-root "$wt_proj" 2>&1)"
wt_path_out="$(bash "$wt_script" path T-900 --project-root "$wt_proj" 2>&1)"
if [ "$wt_create_rc" -eq 0 ] && [ "$wt_again_rc" -eq 0 ] \
  && printf '%s' "$wt_create_again" | grep -qF '[skip]' \
  && [ -f "$wt_root/T-900/base.txt" ] \
  && printf '%s' "$wt_list_out" | grep -qF 'wt/T-900' \
  && [ -f "$wt_path_out/base.txt" ]; then
  pass "worktree 创建 / 幂等 / 列表 / path"
else
  fail "worktree 创建（rc=$wt_create_rc/$wt_again_rc out=$(printf '%s' "$wt_create_out" | tr '\n' ' ' | head -c 160)）"
fi

# ---- 44. worktree 拒绝非法任务号与非 git 目录 ----
bash "$wt_script" create '../evil' --project-root "$wt_proj" >/dev/null 2>&1
wt_bad_rc=$?
mkdir -p "$sandbox/not-git"
bash "$wt_script" list --project-root "$sandbox/not-git" >/dev/null 2>&1
wt_nongit_rc=$?
if [ "$wt_bad_rc" -eq 2 ] && [ "$wt_nongit_rc" -eq 2 ]; then
  pass "worktree 拒绝非法任务号与非 git 目录（exit 2）"
else
  fail "worktree 输入校验（bad=$wt_bad_rc nongit=$wt_nongit_rc）"
fi

# ---- 45. worktree 脏工作区拒绝 remove ----
printf 'dirty\n' > "$wt_root/T-900/dirty.txt"
bash "$wt_script" remove T-900 --project-root "$wt_proj" >/dev/null 2>&1
wt_dirty_rc=$?
[ -d "$wt_root/T-900" ] && wt_dirty_kept=1 || wt_dirty_kept=0
rm -f "$wt_root/T-900/dirty.txt"
if [ "$wt_dirty_rc" -eq 1 ] && [ "$wt_dirty_kept" -eq 1 ]; then
  pass "worktree 脏工作区拒绝 remove，保留目录"
else
  fail "worktree 脏工作区（rc=$wt_dirty_rc kept=$wt_dirty_kept）"
fi

# ---- 46. worktree cleanup 只清已合入 ----
bash "$wt_script" create T-901 --project-root "$wt_proj" --root "$wt_root" >/dev/null 2>&1
wt_p900="$(bash "$wt_script" path T-900 --project-root "$wt_proj")"
wt_p901="$(bash "$wt_script" path T-901 --project-root "$wt_proj")"
printf 'a\n' > "$wt_p900/a.txt"
git -C "$wt_p900" add a.txt >/dev/null 2>&1
git -C "$wt_p900" commit -q -m t900 >/dev/null 2>&1
git -C "$wt_proj" merge -q --no-ff wt/T-900 -m merge900 >/dev/null 2>&1
printf 'b\n' > "$wt_p901/b.txt"
git -C "$wt_p901" add b.txt >/dev/null 2>&1
git -C "$wt_p901" commit -q -m t901 >/dev/null 2>&1
wt_clean_out="$(bash "$wt_script" cleanup --project-root "$wt_proj" 2>&1)"
wt_clean_rc=$?
if [ "$wt_clean_rc" -eq 0 ] \
  && ! git -C "$wt_proj" show-ref --verify --quiet refs/heads/wt/T-900 \
  && git -C "$wt_proj" show-ref --verify --quiet refs/heads/wt/T-901 \
  && printf '%s' "$wt_clean_out" | grep -qF '未合入'; then
  pass "worktree cleanup 只清已合入，保留未合入"
else
  fail "worktree cleanup（rc=$wt_clean_rc out=$(printf '%s' "$wt_clean_out" | tr '\n' ' ' | head -c 160)）"
fi

# ---- 47. worktree remove --force 清理未合入分支 ----
bash "$wt_script" remove T-901 --project-root "$wt_proj" --force >/dev/null 2>&1
wt_force_rc=$?
wt_left="$(bash "$wt_script" list --project-root "$wt_proj" 2>&1)"
if [ "$wt_force_rc" -eq 0 ] && printf '%s' "$wt_left" | grep -qF '无 wt/* worktree'; then
  pass "worktree remove --force 清理未合入分支"
else
  fail "worktree remove --force（rc=$wt_force_rc out=$(printf '%s' "$wt_left" | tr '\n' ' ' | head -c 160)）"
fi

# ---- 47b. worktree cherry-pick 补丁等价 / 目录缺失清理 ----
bash "$wt_script" create T-910 --project-root "$wt_proj" --root "$wt_root" >/dev/null 2>&1
wt_p910="$(bash "$wt_script" path T-910 --project-root "$wt_proj")"
printf 'c\n' > "$wt_p910/c.txt"
git -C "$wt_p910" add c.txt >/dev/null 2>&1
git -C "$wt_p910" commit -q -m t910 >/dev/null 2>&1
wt_h910="$(git -C "$wt_p910" rev-parse HEAD)"
GIT_COMMITTER_DATE="2030-01-01T00:00:00+0000" git -C "$wt_proj" cherry-pick "$wt_h910" >/dev/null 2>&1
git -C "$wt_proj" merge-base --is-ancestor refs/heads/wt/T-910 main 2>/dev/null
wt_cp_anc=$?
bash "$wt_script" remove T-910 --project-root "$wt_proj" >/dev/null 2>&1

bash "$wt_script" create T-911 --project-root "$wt_proj" --root "$wt_root" >/dev/null 2>&1
wt_p911="$(bash "$wt_script" path T-911 --project-root "$wt_proj")"
printf 'd\n' > "$wt_p911/d.txt"
git -C "$wt_p911" add d.txt >/dev/null 2>&1
git -C "$wt_p911" commit -q -m t911 >/dev/null 2>&1
wt_h911="$(git -C "$wt_p911" rev-parse HEAD)"
GIT_COMMITTER_DATE="2030-01-02T00:00:00+0000" git -C "$wt_proj" cherry-pick "$wt_h911" >/dev/null 2>&1
bash "$wt_script" cleanup --project-root "$wt_proj" >/dev/null 2>&1

bash "$wt_script" create T-912 --project-root "$wt_proj" --root "$wt_root" >/dev/null 2>&1
rm -rf "$wt_root/T-912"
bash "$wt_script" cleanup --project-root "$wt_proj" >/dev/null 2>&1

if [ "$wt_cp_anc" -ne 0 ] \
  && ! git -C "$wt_proj" show-ref --verify --quiet refs/heads/wt/T-910 \
  && ! git -C "$wt_proj" show-ref --verify --quiet refs/heads/wt/T-911 \
  && ! git -C "$wt_proj" show-ref --verify --quiet refs/heads/wt/T-912 \
  && ! git -C "$wt_proj" worktree list 2>/dev/null | grep -q 'T-912'; then
  pass "worktree cherry-pick 补丁等价与目录缺失清理"
else
  fail "worktree cherry-pick/缺失目录（anc=$wt_cp_anc）"
fi

# ---- 48. guard 守卫：拦截 / 询问 / 放行 / 审计脱敏 ----
guard_sh="$repo_root/configs/claude/hooks/guard.sh"
guard_py="$repo_root/configs/claude/hooks/guard.py"
guard_python=""
if command -v py >/dev/null 2>&1 && py -3 -c 'import json' >/dev/null 2>&1; then
  guard_python="py -3"
elif command -v python3 >/dev/null 2>&1 && python3 -c 'import json' >/dev/null 2>&1; then
  guard_python="python3"
fi
if [ -z "$guard_python" ] || [ ! -f "$guard_sh" ] || [ ! -f "$guard_py" ]; then
  skip "guard 守卫（无 Python 3 或缺少 guard.sh/guard.py）"
else
  guard_audit="$sandbox/guard-audit.jsonl"
  guard_run() {
    printf '%s' "$1" | LOSSKILL_AUDIT_LOG="$guard_audit" bash "$guard_sh" 2>/dev/null
  }
  g_rm="$(guard_run '{"session_id":"g","cwd":"/tmp","hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"rm -rf /"}}')"
  g_push="$(guard_run '{"session_id":"g","cwd":"/tmp","hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"git push origin main --force"}}')"
  g_env="$(guard_run '{"session_id":"g","cwd":"/tmp","hook_event_name":"PreToolUse","tool_name":"Write","tool_input":{"file_path":"/tmp/p/.env","content":"X=1"}}')"
  g_read="$(guard_run '{"session_id":"g","cwd":"/tmp","hook_event_name":"PreToolUse","tool_name":"Read","tool_input":{"file_path":"/tmp/p/.env.local"}}')"
  g_src="$(guard_run '{"session_id":"g","cwd":"/tmp","hook_event_name":"PreToolUse","tool_name":"Write","tool_input":{"file_path":"/tmp/p/src/app.ts","content":"x"}}')"
  g_cfg="$(guard_run "{\"session_id\":\"g\",\"cwd\":\"/tmp\",\"hook_event_name\":\"PreToolUse\",\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"$HOME/.claude/settings.json\"}}")"
  g_proj="$(guard_run '{"session_id":"g","cwd":"/tmp","hook_event_name":"PreToolUse","tool_name":"Edit","tool_input":{"file_path":"/tmp/p/.claude/settings.json"}}')"
  g_bad="$(guard_run 'not json')"
  g_bad_rc=$?
  g_word="$(guard_run '{"session_id":"g","cwd":"/tmp","hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"git commit -m \"fix: reboot loop\""}}')"
  g_upper="$(guard_run '{"session_id":"g","cwd":"/tmp","hook_event_name":"PreToolUse","tool_name":"Read","tool_input":{"file_path":"/tmp/p/.ENV"}}')"
  g_cred="$(guard_run '{"session_id":"g","cwd":"/tmp","hook_event_name":"PreToolUse","tool_name":"Read","tool_input":{"file_path":"/tmp/p/credentials.json"}}')"
  g_sep_deny=0
  g_sep_total=0
  for g_cmd in 'rm -r -f /' 'rm --recursive --force /' 'git clean -d -f' 'git clean --force -d' \
    'for f in a; do rm -rf /; done' 'xargs rm -rf /' '$(rm -rf /)'; do
    g_sep_total=$((g_sep_total + 1))
    g_payload="$(printf '{"session_id":"g","cwd":"/tmp","hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"%s"}}' "$g_cmd")"
    if guard_run "$g_payload" | grep -q '"permissionDecision": "deny"'; then
      g_sep_deny=$((g_sep_deny + 1))
    fi
  done
  g_nested="$(guard_run '{"session_id":"g","cwd":"/tmp","hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"bash -c \"rm -rf /\""}}')"
  guard_run '{"session_id":"g","cwd":"/tmp","hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"export API_KEY=supersecret123"}}' >/dev/null
  guard_run '{"session_id":"g","cwd":"/tmp","hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"curl -H \"Authorization: Bearer sk-selftest-secret\" https://x"}}' >/dev/null

  if printf '%s' "$g_rm" | grep -q '"permissionDecision": "deny"' \
    && printf '%s' "$g_push" | grep -q '"permissionDecision": "deny"' \
    && printf '%s' "$g_env" | grep -q '"permissionDecision": "deny"' \
    && printf '%s' "$g_read" | grep -q '"permissionDecision": "ask"' \
    && printf '%s' "$g_cfg" | grep -q '"permissionDecision": "deny"' \
    && [ -z "$g_proj" ] && [ -z "$g_src" ] && [ -z "$g_bad" ] && [ "$g_bad_rc" -eq 0 ] \
    && [ -z "$g_word" ] && [ "$g_sep_deny" -eq "$g_sep_total" ] \
    && printf '%s' "$g_nested" | grep -q '"permissionDecision": "deny"' \
    && printf '%s' "$g_upper" | grep -q '"permissionDecision": "ask"' \
    && printf '%s' "$g_cred" | grep -q '"permissionDecision": "deny"' \
    && grep -qF 'API_KEY=***' "$guard_audit" \
    && ! grep -qF 'supersecret123' "$guard_audit" \
    && ! grep -qF 'sk-selftest-secret' "$guard_audit" \
    && grep -qF '"category": "parse_error"' "$guard_audit"; then
    pass "guard 守卫：高危 deny / 拆分选项 / 文本不误伤 / 大小写 / 审计脱敏"
  else
    fail "guard 守卫（rm=$(printf '%s' "$g_rm" | head -c 80) sep=$g_sep_deny/$g_sep_total word=$(printf '%s' "$g_word" | head -c 40)）"
  fi
fi

# ---- 49. context-pack 四层切片 / 预算 / 落盘 / 缺任务 ----
cpk="$repo_root/scripts/context-pack.sh"
cp_docs="$sandbox/cp-docs"
mkdir -p "$cp_docs"
"$repo_root/scripts/init-docs.sh" "$cp_docs" --name PackDemo >/dev/null 2>&1
cp_today="$(date +%Y-%m-%d)"
{
  printf '# Pack Demo Brain\n'
  printf '> 状态：L2 已验证 ｜ 最后验证：%s ｜ 维护：Steward\n\n' "$cp_today"
  printf '## 1. 项目\n- 入口：src/index.ts\n'
} > "$cp_docs/PROJECT_BRAIN.md"
cat > "$cp_docs/04-tasks.md" <<'EOF'
# 任务

### T-001 登录接口
- 规模：M
- AC：AC-001-1 登录成功返回 token
EOF
sed -i 's/- 当前 CR：.*/- 当前 CR：CR-001/; s/- 当前门禁：.*/- 当前门禁：G2/; s/- G1 已确认：.*/- G1 已确认：是/' "$cp_docs/STATUS.md"
{
  printf '\n## 结论\n通过，AC-001-1 已验证。\n\n'
  printf '## 上下文增量\n- 触及模块：auth\n'
} > "$cp_docs/reports/dev-$cp_today-T-001.md"
printf '# WORKLOG\n\n| ID | 时间 | 角色 | 门禁 | CR | T | 做了什么 | 报告 | Commit | AUTH | 状态 |\n|---|---|---|---|---|---|---|---|---|---|---|\n| LOG-20260101-000000 | 01-01 | dev | G2 | CR-001 | T-001 | 实现登录 | r.md | - | - | 完成 |\n' > "$cp_docs/WORKLOG.md"
printf '# AUTH\n\n## AUTH-1 CR-001\npolicy: A1w\nexpires: 2026-12-31\nmax_commits: 3\n' > "$cp_docs/AUTHORIZATIONS.md"

cp_out="$(bash "$cpk" "$cp_docs" --task T-001 --budget 400 2>/dev/null)"
cp_warn="$(bash "$cpk" "$cp_docs" --task T-001 --budget 5 2>&1 >/dev/null)"
cp_outfile="$sandbox/pack.md"
bash "$cpk" "$cp_docs" --task T-001 --out "$cp_outfile" >/dev/null 2>&1
cp_missing="$(bash "$cpk" "$cp_docs" --task T-999 2>/dev/null)"
cp_notask="$(bash "$cpk" "$cp_docs" 2>/dev/null)"

if printf '%s' "$cp_out" | grep -qF 'L1 工作记忆' \
  && printf '%s' "$cp_out" | grep -qF '### T-001 登录接口' \
  && printf '%s' "$cp_out" | grep -qF '## 结论' \
  && printf '%s' "$cp_out" | grep -qF '## 上下文增量' \
  && printf '%s' "$cp_out" | grep -qF 'LOG-20260101-000000' \
  && printf '%s' "$cp_out" | grep -qF '信封：A1w' \
  && printf '%s' "$cp_warn" | grep -qF 'WARN' \
  && [ -s "$cp_outfile" ] && grep -qF 'Context Pack' "$cp_outfile" \
  && printf '%s' "$cp_missing" | grep -qF '未找到 T-999' \
  && printf '%s' "$cp_notask" | grep -qF '未指定 --task' \
  && ! printf '%s' "$cp_notask" | grep -qF '未找到 CR-001'; then
  pass "context-pack 四层切片 / 摘要 / 信封 / 预算 / 落盘 / 缺任务"
else
  fail "context-pack（sections=$(printf '%s' "$cp_out" | grep -c '^## ') warn=$(printf '%s' "$cp_warn" | head -c 80)）"
fi

# ---- 汇总 ----
echo
echo "selftest: PASS=$pass_n FAIL=$fail_n"
if [ "$fail_n" -gt 0 ]; then
  exit 1
fi
exit 0
