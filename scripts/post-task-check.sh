#!/usr/bin/env bash
# 提交/推送前硬门禁：文档同步 + 分支/临时文件清理自检。
#
# 用法：
#   ./scripts/post-task-check.sh <文档根目录> [选项]
#
# 选项：
#   --project-root DIR     项目根（用于查找 PROJECT_BRAIN.md、运行 git 检查）
#   --gate g1|g2|g3|g4|g2.5|g3.5|none   调用 check-docs.sh 指定门禁（默认 g3）
#   --repo DIR[=BRANCH]    待检查仓库；可重复；=BRANCH 指定期望当前分支
#   --branch NAME          对所有 --repo 指定期望当前分支（--repo=BRANCH 优先）
#   --keep-branch NAME     额外允许保留的本地分支；可重复
#   --temp PATH            本任务临时路径（必须已清理/不存在）；可重复
#   --achievement FILE     本任务留痕卡（achievements/.../README.md，必须存在且非空）；文档根存在 achievements/README.md 时必填
#   --forbid-remote NAME   不允许存在的远端分支；可重复
#   --require-clean        要求每个仓库 git status --porcelain 为空
#   --allow-stale          放宽“过期状态字样”检查（产生 WARN 而非 ERROR）
#   --check-remote         打印远端分支清单供人工复核（不自动判错）
#   -h, --help             查看帮助
#
# 退出码：0 = 通过；1 = 有 ERROR；2 = 参数/环境错误
#
# 硬规则（dev-workflow）：
#   - 每次 commit/push 前必须运行本脚本；退出码非 0 不得提交/推送/宣布完成。
#   - 文档索引（STATUS/00-requirements-intake/CHANGELOG/PROJECT_BRAIN 等）不得残留
#     “工作树未提交/待提交/待打 tag/处理中”等当前任务状态字样。
#   - 只保留当前交付分支与 main/master/develop；自己创建的旧分支/临时分支须清理。
#   - 本任务临时目录（D:/Temp/<task> 等）必须清空或在报告中列出保留证据。
#   - 完成了用户可见/交付任务必须提供 achievements 留痕卡（--achievement），且不得删除媒体证据。

set -u

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
tool="$repo_root/scripts/check-docs.sh"

usage() {
  awk '
    NR == 1 { next }
    /^#/ { while (pending > 0) { print ""; pending-- }
           line = $0; sub(/^# ?/, "", line); print line; started = 1; next }
    /^[[:space:]]*$/ { if (started) pending++; next }
    { exit }
  ' "$0"
}

if [ "$#" -lt 1 ]; then
  usage >&2
  exit 2
fi
case "$1" in
  -h|--help) usage; exit 0 ;;
  -*) echo "Error: 第一个参数必须是文档根目录" >&2; exit 2 ;;
esac

doc_root="$1"; shift
project_root=""
gate="g3"
repos=()
expected_branch=""
keep_branches=()
temp_paths=()
achievement_paths=()
forbid_remotes=()
require_clean=0
allow_stale=0
check_remote=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    --project-root) [ "$#" -ge 2 ] || { echo "Error: --project-root 需要值" >&2; exit 2; }; project_root="$2"; shift 2 ;;
    --gate) [ "$#" -ge 2 ] || { echo "Error: --gate 需要值" >&2; exit 2; }; gate="$2"; shift 2 ;;
    --repo) [ "$#" -ge 2 ] || { echo "Error: --repo 需要值" >&2; exit 2; }; repos+=("$2"); shift 2 ;;
    --branch) [ "$#" -ge 2 ] || { echo "Error: --branch 需要值" >&2; exit 2; }; expected_branch="$2"; shift 2 ;;
    --keep-branch) [ "$#" -ge 2 ] || { echo "Error: --keep-branch 需要值" >&2; exit 2; }; keep_branches+=("$2"); shift 2 ;;
    --temp) [ "$#" -ge 2 ] || { echo "Error: --temp 需要值" >&2; exit 2; }; temp_paths+=("$2"); shift 2 ;;
    --achievement) [ "$#" -ge 2 ] || { echo "Error: --achievement 需要值" >&2; exit 2; }; achievement_paths+=("$2"); shift 2 ;;
    --forbid-remote) [ "$#" -ge 2 ] || { echo "Error: --forbid-remote 需要值" >&2; exit 2; }; forbid_remotes+=("$2"); shift 2 ;;
    --require-clean) require_clean=1; shift ;;
    --allow-stale) allow_stale=1; shift ;;
    --check-remote) check_remote=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Error: 未知选项 $1" >&2; exit 2 ;;
  esac
done

[ -d "$doc_root" ] || { echo "Error: 文档根目录不存在：$doc_root" >&2; exit 2; }
doc_root="$(cd "$doc_root" && pwd)"
if [ -n "$project_root" ]; then
  [ -d "$project_root" ] || { echo "Error: 项目根不存在：$project_root" >&2; exit 2; }
  project_root="$(cd "$project_root" && pwd)"
fi

errors=0
warnings=0
err() { echo "  [ERROR] $*" >&2; errors=$((errors + 1)); }
warn() { echo "  [WARN ] $*"; warnings=$((warnings + 1)); }
ok() { echo "  [OK   ] $*"; }

echo "post-task-check: $doc_root${project_root:+ (project=$project_root)}"

# 1. 必需文档（文档索引同步到场的硬前提）
echo "== 文档同步"
required_docs=(STATUS.md 04-tasks.md WORKLOG.md CHANGELOG.md 05-decisions.md 00-requirements-intake.md reports/review-index.md)
for rel in "${required_docs[@]}"; do
  if [ -f "$doc_root/$rel" ]; then ok "存在 $rel"; else err "缺少必需文档：$rel"; fi
done

brain_path=""
for cand in "$doc_root/PROJECT_BRAIN.md" "${project_root:+$project_root/PROJECT_BRAIN.md}"; do
  if [ -n "$cand" ] && [ -f "$cand" ]; then brain_path="$cand"; break; fi
done
if [ -n "$brain_path" ]; then ok "存在 PROJECT_BRAIN.md ($brain_path)"; else err "缺少 PROJECT_BRAIN.md（文档根或项目根）"; fi

# 2. 过期状态字样（当前任务文档中不得残留）
stale_files=("$doc_root/STATUS.md" "$doc_root/00-requirements-intake.md" "$doc_root/CHANGELOG.md")
[ -n "$brain_path" ] && stale_files+=("$brain_path")
stale_re='工作树未提交|工作区未提交|尚未提交|待提交|未打 tag|待打 tag|处理中'
stale_found=0
for f in "${stale_files[@]}"; do
  [ -f "$f" ] || continue
  hits="$(grep -nE "$stale_re" "$f" || true)"
  if [ -n "$hits" ]; then
    stale_found=1
    if [ "$allow_stale" -eq 1 ]; then
      warn "过期状态字样（已允许）：$f"
      printf '%s\n' "$hits" | sed 's/^/         /'
    else
      err "过期状态字样残留：$f"
      printf '%s\n' "$hits" | sed 's/^/         /'
    fi
  fi
done
[ "$stale_found" -eq 0 ] && ok "当前任务文档无“未提交/待提交/待打 tag/处理中”残留"

# 3. check-docs 门禁
if [ "$gate" != "none" ]; then
  echo "== check-docs (gate=$gate)"
  if [ -f "$tool" ]; then
    if out="$(bash "$tool" "$doc_root" --gate "$gate" 2>&1)"; then
      printf '%s\n' "$out" | tail -3 | sed 's/^/  /'
      ok "check-docs --gate $gate 通过"
    else
      printf '%s\n' "$out" | tail -12 | sed 's/^/  /'
      err "check-docs --gate $gate 失败"
    fi
  else
    err "缺少 $tool"
  fi
fi

# 4. 分支/临时文件清理
echo "== 分支与临时文件"
if [ "${#repos[@]}" -eq 0 ]; then
  warn "未传 --repo，跳过 git 分支检查"
fi
for spec in "${repos[@]}"; do
  if [ "${spec#*=}" != "$spec" ]; then
    repo="${spec%%=*}"
    want_branch="${spec#*=}"
  else
    repo="$spec"
    want_branch="$expected_branch"
  fi
  if [ ! -d "$repo" ]; then err "仓库目录不存在：$repo"; continue; fi
  repo_abs="$(cd "$repo" && pwd)"
  if ! git -C "$repo_abs" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    err "不是 git 仓库：$repo_abs"; continue
  fi
  cur="$(git -C "$repo_abs" branch --show-current 2>/dev/null || true)"
  if [ -z "$cur" ]; then
    err "$repo_abs 处于 detached HEAD，无法确认当前交付分支"
  else
    ok "$repo_abs 当前分支：$cur"
  fi
  if [ -n "$want_branch" ] && [ "$cur" != "$want_branch" ]; then
    err "$repo_abs 当前分支 '$cur' != 期望 '$want_branch'"
  fi
  if [ "$require_clean" -eq 1 ]; then
    dirty="$(git -C "$repo_abs" status --porcelain || true)"
    if [ -n "$dirty" ]; then
      err "$repo_abs 工作区不干净（--require-clean）"
      printf '%s\n' "$dirty" | head -10 | sed 's/^/         /'
    else
      ok "$repo_abs 工作区干净"
    fi
  fi
  allowed_branches=(main master develop)
  [ -n "$cur" ] && allowed_branches+=("$cur")
  for kb in "${keep_branches[@]}"; do allowed_branches+=("$kb"); done
  extras=""
  while IFS= read -r b; do
    [ -z "$b" ] && continue
    b="${b%$'\r'}"
    is_allowed=0
    for ab in "${allowed_branches[@]}"; do
      [ "$b" = "$ab" ] && is_allowed=1 && break
    done
    [ "$is_allowed" -eq 1 ] || extras="$extras $b"
  done < <(git -C "$repo_abs" for-each-ref --format='%(refname:short)' refs/heads | sort)
  if [ -n "$extras" ]; then
    err "$repo_abs 存在多余本地分支：$extras（仅保留当前分支 + main/master/develop）"
  else
    ok "$repo_abs 无多余本地分支"
  fi
  for fb in "${forbid_remotes[@]}"; do
    if git -C "$repo_abs" ls-remote --exit-code --heads origin "$fb" >/dev/null 2>&1; then
      err "$repo_abs 远端仍存在禁止的旧分支：origin/$fb"
    fi
  done
  if [ "$check_remote" -eq 1 ]; then
    echo "  -- 远端分支（人工确认只保留当前/共享分支）--"
    git -C "$repo_abs" ls-remote --heads origin 2>/dev/null | awk '{print $2}' | sed 's#^refs/heads/#    /#' | head -60
  fi
done
for tp in "${temp_paths[@]}"; do
  if [ -e "$tp" ]; then
    err "临时路径未清理：$tp（删除或把保留证据写进报告）"
  else
    ok "临时路径已清理：$tp"
  fi
done

# 5. 工作留痕（个人成果档案）
echo "== 工作留痕"
if [ -f "$doc_root/achievements/README.md" ] && [ "${#achievement_paths[@]}" -eq 0 ]; then
  err "文档根存在 achievements/，完成任务必须提供 --achievement <留痕卡路径>"
fi
for ap in "${achievement_paths[@]}"; do
  if [ ! -f "$ap" ]; then
    err "留痕卡不存在：$ap"
  elif [ ! -s "$ap" ]; then
    err "留痕卡为空：$ap"
  else
    ok "留痕卡存在且非空：$ap"
  fi
done
if [ "${#achievement_paths[@]}" -gt 0 ] && [ -f "$doc_root/achievements/README.md" ]; then
  if grep -q "achievements/" "$doc_root/achievements/README.md" 2>/dev/null || [ -s "$doc_root/achievements/README.md" ]; then
    ok "留痕总索引存在：$doc_root/achievements/README.md"
  else
    err "留痕总索引为空：$doc_root/achievements/README.md"
  fi
fi

echo "post-task-check: $([ "$errors" -eq 0 ] && echo PASS || echo FAIL)（$errors ERROR, $warnings WARN）"
[ "$errors" -eq 0 ]
