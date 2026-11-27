#!/usr/bin/env bash
# 为并行任务创建独立 git worktree，提供物理隔离与可回退的工作区。
#
# 用法：
#   ./scripts/worktree.sh create T-012 --project-root <项目>
#   ./scripts/worktree.sh list --project-root <项目>
#   ./scripts/worktree.sh path T-012 --project-root <项目>
#   ./scripts/worktree.sh remove T-012 --project-root <项目> [--force] [--keep-branch]
#   ./scripts/worktree.sh cleanup --project-root <项目> [--base main] [--dry-run] [--force]
#
# 选项：
#   --project-root DIR  目标项目根（默认当前目录）
#   --base BRANCH       基线分支（create / cleanup 用；默认当前分支）
#   --root DIR          create 的 worktree 根（默认 <项目根>-worktrees；也可用 LOSSKILL_WORKTREE_ROOT）
#   --force             remove / cleanup 时忽略未提交改动（会丢失）
#   --keep-branch       remove 时保留分支
#   --dry-run           cleanup 只打印将做什么
#   -h, --help
#
# 约定：
#   - 分支名 wt/<任务>，短生命周期；remove / cleanup 删除，不 push。
#   - worktree 默认建在项目根同级，不污染仓库。
#   - 脚本不合入；合流由主会话在目标项目 cherry-pick / merge。
#   - 并行写代理默认上限见 references/07-speed.md（3 个）。
#
# 退出码：0 = 成功；1 = 状态冲突（已存在 / 未合入 / 有未提交改动）；2 = 用法 / 路径错误。

set -uo pipefail

usage() {
  awk '
    NR == 1 { next }
    /^#/ { while (pending > 0) { print ""; pending-- }
           line = $0; sub(/^# ?/, "", line); print line; started = 1; next }
    /^[[:space:]]*$/ { if (started) pending++; next }
    { exit }
  ' "$0"
}

die() { echo "Error: $*" >&2; exit 2; }
conflict() { echo "Error: $*" >&2; exit 1; }

normalize_task() {
  local raw="$1" safe
  [ -n "$raw" ] || die "缺少任务编号"
  safe="$(printf '%s' "$raw" | sed -E 's#[^A-Za-z0-9._-]+#-#g')"
  case "$safe" in
    ""|-*|.*) die "非法任务编号：$raw" ;;
  esac
  printf '%s' "$safe"
}

cmd="${1:-}"
case "$cmd" in
  create|list|path|remove|cleanup) shift ;;
  -h|--help) usage; exit 0 ;;
  "") usage >&2; exit 2 ;;
  *) die "未知子命令：$cmd（可用 create / list / path / remove / cleanup）" ;;
esac

task_raw=""
project_root=""
base=""
wt_root=""
force=0
keep_branch=0
dry_run=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    --project-root) [ "$#" -ge 2 ] || die "--project-root 需要路径"; project_root="$2"; shift ;;
    --base)         [ "$#" -ge 2 ] || die "--base 需要分支名";   base="$2"; shift ;;
    --root)         [ "$#" -ge 2 ] || die "--root 需要路径";     wt_root="$2"; shift ;;
    --force)        force=1 ;;
    --keep-branch)  keep_branch=1 ;;
    --dry-run)      dry_run=1 ;;
    -h|--help)      usage; exit 0 ;;
    -*)             die "未知选项 $1" ;;
    *)
      if [ -z "$task_raw" ]; then task_raw="$1"; else die "多余参数 $1"; fi
      ;;
  esac
  shift
done

case "$cmd" in
  create|path|remove) [ -n "$task_raw" ] || die "$cmd 需要任务编号（如 T-012）" ;;
  list|cleanup)       [ -z "$task_raw" ] || die "$cmd 不接受任务编号" ;;
esac

task=""
if [ -n "$task_raw" ]; then
  task="$(normalize_task "$task_raw")" || exit 2
fi
branch="wt/$task"

[ -n "$project_root" ] || project_root="$PWD"
[ -d "$project_root" ] || die "项目根不存在：$project_root"
project_root="$(cd "$project_root" && pwd)"
repo_root="$(git -C "$project_root" rev-parse --show-toplevel 2>/dev/null)" \
  || die "不是 git 仓库：$project_root"
repo_root="$(cd "$repo_root" && pwd)"

# 输出 TSV：<worktree 路径>\t<分支 ref>
worktree_records() {
  git -C "$repo_root" worktree list --porcelain 2>/dev/null | awk '
    /^worktree / { if (p != "") print p "\t" b; p = substr($0, 10); b = ""; next }
    /^branch /   { b = $2; next }
    END          { if (p != "") print p "\t" b }
  '
}

# 只取 wt/* 分支的 worktree（排除主工作区与临时 detached）
wt_records() {
  worktree_records | awk -F'\t' '$2 ~ /^refs\/heads\/wt\//'
}

find_path_for_branch() {
  worktree_records | awk -F'\t' -v b="refs/heads/$1" '$2 == b { print $1; exit }'
}

# 分支是否已进基线：先看祖先关系，再用 git cherry 识别 cherry-pick 的补丁等价
branch_merged() {
  local br="$1" base="$2" out
  [ -n "$base" ] || return 1
  git -C "$repo_root" merge-base --is-ancestor "$br" "$base" 2>/dev/null && return 0
  out="$(git -C "$repo_root" cherry "$base" "$br" 2>/dev/null)" || return 1
  [ -n "$out" ] || return 0
  ! printf '%s\n' "$out" | grep -q '^+'
}

create_wt() {
  local target existing base_ref
  existing="$(find_path_for_branch "$branch")"
  if [ -n "$existing" ]; then
    echo "[skip] worktree 已存在：$existing"
    return 0
  fi
  if git -C "$repo_root" show-ref --verify --quiet "refs/heads/$branch"; then
    conflict "分支 $branch 已存在但没有关联 worktree；先 git branch -D $branch 或换任务编号"
  fi
  wt_root="${wt_root:-${LOSSKILL_WORKTREE_ROOT:-${repo_root}-worktrees}}"
  target="$wt_root/$task"
  [ ! -e "$target" ] || conflict "目录已存在：$target（先移走或换 --root）"

  base_ref="${base:-$(git -C "$repo_root" symbolic-ref --short -q HEAD || true)}"
  [ -n "$base_ref" ] || base_ref="main"
  git -C "$repo_root" rev-parse --verify --quiet "$base_ref^{commit}" >/dev/null \
    || die "基线分支不存在：$base_ref"

  mkdir -p "$wt_root" || die "无法创建 worktree 根：$wt_root"
  git -C "$repo_root" worktree add -q -b "$branch" "$target" "$base_ref" \
    || conflict "git worktree add 失败"

  case "$target" in
    "$repo_root"/*) echo "WARN: worktree 位于仓库内，请把 ${target#"$repo_root"/} 加入 .gitignore" >&2 ;;
  esac

  cat <<EOF
[ok] worktree 已创建
  任务    : $task
  分支    : $branch
  基线    : $base_ref
  工作区  : $target
  合流    : 在 $repo_root 执行 git cherry-pick <该分支的提交>（或 git merge --no-ff $branch）
  清理    : $0 remove $task --project-root $(printf '%q' "$repo_root")
注意：分支短生命周期，不 push；有未提交改动时 remove / cleanup 会拒绝。
EOF
}

list_wt() {
  local records path br status
  records="$(wt_records)"
  if [ -z "$records" ]; then
    echo "无 wt/* worktree（主工作区不在此列）"
    return 0
  fi
  printf '%-10s %-24s %-8s %s\n' "任务" "分支" "状态" "路径"
  while IFS=$'\t' read -r path br; do
    [ -n "$path" ] || continue
    if [ -d "$path" ] && [ -n "$(git -C "$path" status --porcelain 2>/dev/null)" ]; then
      status="dirty"
    else
      status="clean"
    fi
    printf '%-10s %-24s %-8s %s\n' "${br#refs/heads/wt/}" "${br#refs/heads/}" "$status" "$path"
  done <<< "$records"
}

path_wt() {
  local p
  p="$(find_path_for_branch "$branch")"
  [ -n "$p" ] || conflict "找不到 $task 的 worktree（分支 $branch）"
  printf '%s\n' "$p"
}

remove_wt() {
  local p base_ref
  p="$(find_path_for_branch "$branch")"
  [ -n "$p" ] || conflict "找不到 $task 的 worktree（分支 $branch）"

  if [ -d "$p" ] && [ -n "$(git -C "$p" status --porcelain 2>/dev/null)" ] && [ "$force" -ne 1 ]; then
    conflict "worktree 有未提交改动：$p（确认丢弃后加 --force）"
  fi

  if [ -d "$p" ]; then
    if [ "$force" -eq 1 ]; then
      git -C "$repo_root" worktree remove --force "$p" || conflict "git worktree remove 失败"
    else
      git -C "$repo_root" worktree remove "$p" || conflict "git worktree remove 失败"
    fi
  else
    git -C "$repo_root" worktree prune
  fi

  if [ "$keep_branch" -eq 1 ]; then
    echo "[ok] worktree 已移除，保留分支 $branch"
    return 0
  fi
  base_ref="$(git -C "$repo_root" symbolic-ref --short -q HEAD || true)"
  if [ "$force" -eq 1 ]; then
    git -C "$repo_root" branch -D "$branch" >/dev/null && echo "[ok] worktree 与分支已移除：$task"
  elif branch_merged "$branch" "$base_ref"; then
    git -C "$repo_root" branch -D "$branch" >/dev/null 2>&1 \
      && echo "[ok] worktree 与分支已移除：$task" \
      || echo "[warn] 分支删除失败：$branch" >&2
  else
    echo "[warn] worktree 已移除，但分支 $branch 未合入基线，已保留；确认后 git branch -D $branch" >&2
  fi
}

cleanup_wt() {
  local base_ref records path br name current_branch acted=0
  base_ref="${base:-$(git -C "$repo_root" symbolic-ref --short -q HEAD || true)}"
  [ -n "$base_ref" ] || base_ref="main"
  current_branch="$(git -C "$repo_root" symbolic-ref --short -q HEAD || true)"

  records="$(wt_records)"
  if [ -z "$records" ]; then
    echo "无 wt/* worktree 可清理"
    return 0
  fi

  while IFS=$'\t' read -r path br; do
    [ -n "$path" ] || continue
    name="${br#refs/heads/}"

    if [ "$name" = "$current_branch" ]; then
      echo "[skip] $name：当前工作区正在使用"
      continue
    fi
    if [ -d "$path" ] && [ -n "$(git -C "$path" status --porcelain 2>/dev/null)" ] && [ "$force" -ne 1 ]; then
      echo "[skip] $name：有未提交改动（$path）"
      continue
    fi
    if [ "$force" -ne 1 ] && ! branch_merged "$br" "$base_ref"; then
      echo "[skip] $name：未合入 $base_ref"
      continue
    fi

    if [ "$dry_run" -eq 1 ]; then
      echo "[dry-run] 将移除 $name（$path）"
      acted=$((acted + 1))
      continue
    fi

    if [ -d "$path" ]; then
      if [ "$force" -eq 1 ]; then
        git -C "$repo_root" worktree remove --force "$path" \
          || { echo "[warn] 移除失败：$path" >&2; continue; }
      else
        git -C "$repo_root" worktree remove "$path" \
          || { echo "[warn] 移除失败：$path" >&2; continue; }
      fi
    else
      git -C "$repo_root" worktree prune >/dev/null 2>&1
    fi
    if ! git -C "$repo_root" branch -D "$name" >/dev/null 2>&1; then
      echo "[warn] 分支删除失败：$name" >&2
      continue
    fi
    echo "[ok] 已清理 $name"
    acted=$((acted + 1))
  done <<< "$records"

  echo "cleanup：处理 $acted 个（--dry-run 只打印；--force 可清理未合入 / 有改动）"
}

case "$cmd" in
  create)  create_wt ;;
  list)    list_wt ;;
  path)    path_wt ;;
  remove)  remove_wt ;;
  cleanup) cleanup_wt ;;
esac
