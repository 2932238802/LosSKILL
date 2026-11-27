#!/usr/bin/env bash
# 生成可直接粘贴给角色的派单简报；只读项目状态，不写任何文件。
#
# 用法：
#   ./scripts/dispatch.sh <文档根目录> --role dev --task T-012 --check
#   ./scripts/dispatch.sh <文档根目录> --role review --task T-012 --project-root /path/to/project
#   ./scripts/dispatch.sh <文档根目录> --role dev --task T-012 --preheat
#
# 选项：
#   --role ROLE       dev / review / meta / doc（必填；--preheat 时固定 dev）
#   --task ID         任务编号；缺省使用 STATUS 的当前 CR
#   --project-root DIR 项目根（默认文档根目录的父目录）
#   --size S|M|L      阅读预算；缺省读 04-tasks 的「规模」，再缺省 M
#   --parallel PG-x   并行组；缺省读 STATUS 的「并行组」
#   --worktree DIR    指定隔离工作区；缺省按 wt/<task> 自动探测，找不到写「主工作区（未隔离）」
#   --check           运行角色前置门禁检查，并把退出码与关键错误写进简报
#   --preheat         生成 G1 前的 A0 只读调研简报（不要求 G1）
#   --model NAME      覆盖模型建议
#   -h, --help
#
# 退出码：0 = 已输出简报；2 = 用法/路径错误。

set -uo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
check_docs="$repo_root/scripts/check-docs.sh"

usage() {
  awk '
    NR == 1 { next }
    /^#/ { while (pending > 0) { print ""; pending-- }
           line = $0; sub(/^# ?/, "", line); print line; started = 1; next }
    /^[[:space:]]*$/ { if (started) pending++; next }
    { exit }
  ' "$0"
}

doc_root=""
project_root=""
role=""
task=""
size_arg=""
parallel_arg=""
worktree_arg=""
model_arg=""
do_check=0
preheat=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    --role)         [ "$#" -ge 2 ] || { echo "Error: --role 需要值" >&2; exit 2; }; role="$2"; shift ;;
    --task)         [ "$#" -ge 2 ] || { echo "Error: --task 需要值" >&2; exit 2; }; task="$2"; shift ;;
    --project-root) [ "$#" -ge 2 ] || { echo "Error: --project-root 需要路径" >&2; exit 2; }; project_root="$2"; shift ;;
    --size)         [ "$#" -ge 2 ] || { echo "Error: --size 需要 S/M/L" >&2; exit 2; }; size_arg="$2"; shift ;;
    --parallel)     [ "$#" -ge 2 ] || { echo "Error: --parallel 需要值" >&2; exit 2; }; parallel_arg="$2"; shift ;;
    --worktree)     [ "$#" -ge 2 ] || { echo "Error: --worktree 需要路径" >&2; exit 2; }; worktree_arg="$2"; shift ;;
    --model)        [ "$#" -ge 2 ] || { echo "Error: --model 需要值" >&2; exit 2; }; model_arg="$2"; shift ;;
    --check)        do_check=1 ;;
    --preheat)      preheat=1 ;;
    -h|--help)      usage; exit 0 ;;
    -*)             echo "Error: 未知选项 $1" >&2; exit 2 ;;
    *)
      if [ -z "$doc_root" ]; then doc_root="$1"; else echo "Error: 多余参数 $1" >&2; exit 2; fi
      ;;
  esac
  shift
done

[ -n "$doc_root" ] || { echo "Error: 缺少文档根目录" >&2; usage >&2; exit 2; }
[ -d "$doc_root" ] || { echo "Error: 文档根目录不存在：$doc_root" >&2; exit 2; }
doc_root="$(cd "$doc_root" && pwd)"

if [ -z "$project_root" ]; then project_root="$(dirname "$doc_root")"; fi
[ -d "$project_root" ] || { echo "Error: 项目根不存在：$project_root" >&2; exit 2; }
project_root="$(cd "$project_root" && pwd)"

if [ "$preheat" -eq 1 ]; then
  if [ -n "$role" ] && [ "$role" != "dev" ]; then
    echo "Error: --preheat 只用于 Dev 的 A0 只读调研（--role dev 或省略）" >&2; exit 2
  fi
  role="dev"
fi
[ -n "$role" ] || { echo "Error: 缺少 --role（dev / review / meta / doc）" >&2; exit 2; }
case "$role" in dev|review|meta|doc) ;; *) echo "Error: --role 只能是 dev / review / meta / doc" >&2; exit 2 ;; esac

# 记录根：默认项目根；存量项目允许文档根
record_file() {
  local n="$1"
  [ -f "$project_root/$n" ] && { printf '%s' "$project_root/$n"; return 0; }
  [ -f "$doc_root/$n" ] && { printf '%s' "$doc_root/$n"; return 0; }
  return 1
}

field() {
  sed -nE "s/^[[:space:]]*-?[[:space:]]*\**$1\**[[:space:]]*(：|:)[[:space:]]*(.*)$/\2/p" "$doc_root/STATUS.md" 2>/dev/null | head -1
}

current_cr() {
  local raw val
  raw="$(grep -E '^[[:space:]]*-?[[:space:]]*\**[[:space:]]*当前 CR[[:space:]]*\**[[:space:]]*(：|:)' "$doc_root/STATUS.md" 2>/dev/null | head -1)"
  if [ -n "$raw" ]; then
    val="$(printf '%s' "$raw" | sed -E 's/^[[:space:]]*-?[[:space:]]*\**[[:space:]]*当前 CR[[:space:]]*\**[[:space:]]*(：|:)[[:space:]]*//')"
    val="$(printf '%s' "$val" | tr -d '*')"
    val="$(printf '%s' "$val" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
    case "$val" in
      CR-*) printf '%s' "$(printf '%s' "$val" | grep -oE 'CR-[0-9]+' | head -1)"; return 0 ;;
      *) printf ''; return 0 ;;
    esac
  fi
  grep -oE 'CR-[0-9]+' "$doc_root/00-requirements-intake.md" 2>/dev/null | sort -t- -k2 -n | tail -1
}

# 输出 TSV：MATCH/FALLBACK <policy> <expires> <max_commits> [<tag>]
envelope_for_cr() {
  local auth="$1" cr="$2"
  awk -v want="$cr" '
    function flush() {
      if (policy != "") {
        if (cr_tag == want && !matched) { m_policy = policy; m_exp = expy; m_max = maxc; matched = 1 }
        l_policy = policy; l_exp = expy; l_max = maxc; l_tag = cr_tag
      }
    }
    /^## / {
      flush()
      policy = ""; expy = ""; maxc = ""; cr_tag = ""
      if (match($0, /CR-[0-9]+/)) cr_tag = substr($0, RSTART, RLENGTH)
      next
    }
    policy == "" && /^policy:[[:space:]]*/ { line = $0; sub(/^policy:[[:space:]]*/, "", line); sub(/[[:space:]]+$/, "", line); policy = line; next }
    expy == "" && /^expires:[[:space:]]*/ { line = $0; sub(/^expires:[[:space:]]*/, "", line); sub(/[[:space:]]+$/, "", line); expy = line; next }
    maxc == "" && /^max_commits:[[:space:]]*/ { line = $0; sub(/^max_commits:[[:space:]]*/, "", line); sub(/[[:space:]]+$/, "", line); maxc = line; next }
    END {
      flush()
      if (matched) printf "MATCH\t%s\t%s\t%s\n", m_policy, m_exp, m_max
      else if (l_policy != "") printf "FALLBACK\t%s\t%s\t%s\t%s\n", l_policy, l_exp, l_max, l_tag
    }
  ' "$auth"
}

task_block() {
  local file="$1" t="$2"
  [ -f "$file" ] || return 0
  awk -v t="$t" '
    $0 ~ ("^###?[[:space:]]+" t "([[:space:]]|（|$)") { inblock = 1; print; next }
    inblock && /^###?[[:space:]]/ { exit }
    inblock { print }
  ' "$file"
}

# 取字段值；支持 `- 字段：值`、`- **字段**：值`，以及字段下方的缩进列表
block_field() {
  local text="$1" key="$2"
  printf '%s\n' "$text" | awk -v k="$key" '
    function strip_key(s,    rest, p) {
      sub(/^-[[:space:]]+/, "", s)
      if (substr(s, 1, 2) == "**") s = substr(s, 3)
      if (substr(s, 1, length(k)) != k) return ""
      rest = substr(s, length(k) + 1)
      sub(/^\*\*/, "", rest)
      p = index(rest, "：")
      if (p == 1) return substr(rest, 4)
      p = index(rest, ":")
      if (p == 1) return substr(rest, 2)
      return ""
    }
    function emit() {
      if (found && value != "") {
        n++
        lines[n] = value
      }
      value = ""
    }
    /^- / {
      if (found) { emit(); exit }
      v = strip_key($0)
      if (v != "" || index($0, k) > 0) {
        found = 1; value = v; next
      }
    }
    found {
      line = $0
      sub(/^[[:space:]]*-?[[:space:]]*/, "", line)
      if (line != "") {
        if (value == "") value = line
        else value = value "；" line
      }
    }
    END {
      emit()
      out = ""
      for (i = 1; i <= n; i++) out = out (i > 1 ? "；" : "") lines[i]
      printf "%s", out
    }
  '
}

latest_report() {
  local want_role="$1" want_task="$2" dirs=("$doc_root/reports") latest=""
  [ -d "$doc_root/reports/archive" ] && dirs+=("$doc_root/reports/archive")
  [ -d "$doc_root/reports" ] || { printf ''; return 0; }
  if [ -n "$want_task" ]; then
    latest="$(find "${dirs[@]}" -maxdepth 1 -type f -name "$want_role-*.md" -name "*$want_task*" 2>/dev/null | sort | tail -1)"
  else
    if find "$doc_root/reports" -maxdepth 0 -printf '%p\n' >/dev/null 2>&1; then
      latest="$(find "${dirs[@]}" -maxdepth 1 -type f -name "$want_role-[0-9][0-9][0-9][0-9]-*.md" \
        -printf '%T@ %p\n' 2>/dev/null | sort -n | tail -1 | sed -E 's/^[^ ]+ //')"
    fi
    if [ -z "$latest" ]; then
      latest="$(find "${dirs[@]}" -maxdepth 1 -type f -name "$want_role-[0-9][0-9][0-9][0-9]-*.md" -print 2>/dev/null | sort | tail -1)"
    fi
  fi
  printf '%s' "$latest"
}

cr="$(current_cr)"
status_gate="$(field '当前门禁')"
g1="$(field 'G1 已确认')"
status_parallel="$(field '并行组')"

auth_file="$(record_file AUTHORIZATIONS.md || true)"
policy=""; policy_expires=""; policy_commits=""
if [ -n "$auth_file" ] && [ -n "$cr" ]; then
  env_line="$(envelope_for_cr "$auth_file" "$cr")"
  if [ -n "$env_line" ]; then
    IFS=$'\t' read -r _env_kind policy policy_expires policy_commits _env_tag <<< "$env_line"
  fi
fi

brain="$(record_file PROJECT_BRAIN.md || true)"
brain_disp="${brain:-缺失}"

scope="${task:-${cr:-未定}}"
scope_safe="$(printf '%s' "$scope" | sed -E 's#[^A-Za-z0-9._-]+#-#g')"
case "$scope_safe" in ""|-*) scope_safe="unscoped" ;; esac
today="$(date +%Y-%m-%d)"
if [ "$preheat" -eq 1 ]; then
  report_path="$doc_root/reports/spike-$today-$scope_safe.md"
else
  report_path="$doc_root/reports/$role-$today-$scope_safe.md"
fi

tasks_file="$doc_root/04-tasks.md"
task_text=""
[ -n "$task" ] && task_text="$(task_block "$tasks_file" "$task")"
task_size="$(block_field "$task_text" '规模')"
task_verify="$(block_field "$task_text" '验证方式')"
task_files="$(block_field "$task_text" '涉及文件/模块')"

size="${size_arg:-$task_size}"
case "$size" in S|M|L) ;; *) size="M" ;; esac
case "$size" in
  S) budget="S ≤ 5 个代码文件（超出说明原因）" ;;
  M) budget="M ≤ 15 个代码文件（分阶段：先接口/调用方，再实现/测试）" ;;
  L) budget="L 分阶段（每阶段结束写一次增量与下一步）" ;;
esac

if [ -n "$model_arg" ]; then
  model="$model_arg"
elif [ "$preheat" -eq 1 ]; then
  model="快模型 / 搜索代理"
else
  case "$role" in
    dev) model="主模型" ;;
    review|meta) model="强模型（判断类任务不降级）" ;;
    doc) model="快模型（文档整理）" ;;
  esac
fi

case "$role" in
  dev) check_gate="g1" ;;
  review) check_gate="g2" ;;
  meta) check_gate="g3" ;;
  *) check_gate="" ;;
esac

check_line="未运行（需要时加 --check）"
if [ "$preheat" -eq 1 ]; then
  check_line="不要求（A0 只读调研；写操作等 G1）"
elif [ "$do_check" -eq 1 ] && [ -n "$check_gate" ]; then
  cout="$("$check_docs" "$doc_root" --gate "$check_gate" --project-root "$project_root" 2>&1)"
  crc=$?
  clast="$(printf '%s\n' "$cout" | tail -1)"
  check_line="check-docs --gate $check_gate：退出码 $crc（$clast）"
  if [ "$crc" -ne 0 ]; then
    errs="$(printf '%s\n' "$cout" | grep -E '\[ERROR\]' | head -5 | sed 's/^/    /')"
    [ -n "$errs" ] && check_line="$check_line"$'\n'"$errs"
  fi
fi

if [ "$preheat" -eq 1 ]; then
  auth_line="只读（A0）：不写代码、不改文档、不 commit；写操作等 G1 确认 + 信封"
elif [ -z "$cr" ]; then
  auth_line="无活动 CR：先走 G0/G1 并在 STATUS 写「当前 CR」；在此之前不得写入"
elif [ "$role" = "dev" ]; then
  case "$g1" in
    是*) auth_line="用户已确认 G1${policy:+（信封 $policy）}；可在信封内 A1w 写入，不得 commit" ;;
    *) auth_line="G1 未确认：不得写入，只能做 A0 只读调研" ;;
  esac
elif [ "$role" = "review" ]; then
  auth_line="G2 已完成，等待独立评审；通过 / 有条件通过后由你批准 A1c"
elif [ "$role" = "meta" ]; then
  auth_line="G3 已通过；总审与 A2 审批；A3 仍回用户"
else
  auth_line="文档维护（A1w）；不批准执行动作"
fi

prev_role=""
case "$role" in
  dev) prev_role="review" ;;
  review) prev_role="dev" ;;
  meta) prev_role="review" ;;
esac
prev_line="无"
if [ "$preheat" -eq 1 ]; then
  prev_line="无（G1 前预热调研）"
elif [ -z "$cr" ]; then
  prev_line="无（当前无活动 CR）"
elif [ -n "$prev_role" ]; then
  prev="$(latest_report "$prev_role" "$task")"
  if [ -n "$prev" ]; then
    prev_line="$prev（请原样带回返工项编号，不重写证据链）"
  elif [ -n "$task" ]; then
    prev_line="无（reports/ 未找到含 $task 的 $prev_role 报告，请先核对上一门禁）"
  else
    prev_line="无（首轮）"
  fi
fi

if [ "$preheat" -eq 1 ]; then
  task_line="A0 只读调研（${cr:-当前 CR 未定}${task:+ / $task}）：定位改动面、调用方、测试与风险"
elif [ -n "$task" ]; then
  task_line="$task${cr:+ / $cr}${task_size:+（规模 $size）}"
else
  task_line="${cr:-未定}（未指定 --task）"
fi

parallel="${parallel_arg:-$status_parallel}"
case "$parallel" in ""|无) parallel="单任务（无并行组）" ;; esac
[ -z "$cr" ] && [ -z "$parallel_arg" ] && parallel="单任务（当前无活动 CR）"

# 隔离工作区：显式 --worktree 优先；否则按 wt/<task> 探测，找不到就明确写未隔离
worktree_disp="主工作区（未隔离；并行写先用 worktree.sh create）"
if [ -n "$worktree_arg" ]; then
  worktree_disp="$worktree_arg（worktree）"
elif [ -n "$task" ]; then
  wt_branch="wt/$(printf '%s' "$task" | sed -E 's#[^A-Za-z0-9._-]+#-#g')"
  wt_path="$(git -C "$project_root" worktree list --porcelain 2>/dev/null | awk -v b="refs/heads/$wt_branch" '
    /^worktree / { p = substr($0, 10) }
    /^branch /   { if ($2 == b) { print p; exit } }
  ')"
  [ -n "$wt_path" ] && worktree_disp="$wt_path（worktree：$wt_branch）"
fi

verify_line="${task_verify:-待确认（04-tasks 未写验证方式）}"
files_line="${task_files:-待确认（04-tasks 未写涉及文件/模块）}"

role_title="$(case "$role" in
  dev) echo "Dev Agent" ;;
  review) echo "Review Agent" ;;
  meta) echo "Meta Review Agent" ;;
  doc) echo "Doc Agent" ;;
esac)"

echo "== 派单简报：$role_title =="
if [ "$preheat" -eq 1 ]; then
  echo "（G1 前 A0 只读调研；不写代码、不改文档）"
fi
echo "复制以下内容发给对应角色（子代理或新会话）："
echo
echo "【项目路径】$project_root"
echo "【LOSSKILL_HOME】$repo_root"
echo "【文档根目录】$doc_root"
echo "【项目大脑】$brain_disp"
echo "【本次任务】$task_line"
echo "【上一轮反馈】$prev_line"
echo "【授权】$auth_line"
echo "【文档就绪】$check_line"
echo "【验证环境】$verify_line"
echo "【涉及面】$files_line"
echo "【工作区】$worktree_disp"
echo "【阅读预算】$budget"
echo "【并行组】$parallel"
echo "【模型】实现=主模型 / 评审=强模型 / 记账=快模型（本次：$model）"
echo "【报告】$report_path"
echo "【上下文包】$repo_root/scripts/context-pack.sh $doc_root --task ${task:-<T>}（可选，有界切片）"
echo
echo "== 生成依据 =="
echo "- 当前 CR：${cr:-无}"
echo "- 当前门禁：${status_gate:-未知}"
echo "- 信封：${policy:-未填写}${policy_expires:+（到期 $policy_expires，提交上限 ${policy_commits:-未填写}）}"
echo "- 任务：${task:-未指定}；报告骨架用 new-report.sh 生成"
echo "- 工作区：并行写代理必须先 worktree.sh create；简报里的【工作区】须与实际一致"
echo "- 脚本只读状态，不判断是否满足门禁；派单前仍需以 check-docs 退出码与用户确认为准。"
