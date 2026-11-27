#!/usr/bin/env bash
# 生成有界的上下文包：把 L3 语义记忆、L2 情节摘要与当前任务拼成一份可读切片。
#
# 用法：
#   ./scripts/context-pack.sh <文档根目录> --task T-012
#   ./scripts/context-pack.sh <文档根目录> --task T-012 --out /tmp/pack.md
#   ./scripts/context-pack.sh <文档根目录> --budget 300 --brain-lines 80
#
# 选项：
#   --task ID          任务编号；缺省用 STATUS 的当前 CR
#   --project-root DIR 项目根（默认文档根目录的父目录）
#   --budget N         行数预算（默认 400；超出只在 stderr 警告，不截断）
#   --brain-lines N    大脑最多取多少行（默认 120）
#   --out FILE         写入文件；缺省打印到 stdout（不自动创建父目录）
#   --no-reports       不附报告摘要
#   -h, --help
#
# 设计：
#   - 只读；只有 --out 时写一个文件。
#   - 不复制整份大脑/报告：大脑取前 N 行，报告只取「结论」「上下文增量」。
#   - 不承诺 Prompt Caching；缓存由宿主/网关决定。
#
# 退出码：0 = 已输出；2 = 用法/路径错误。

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

doc_root=""
project_root=""
task=""
budget=400
brain_lines=120
out_file=""
no_reports=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    --task)         [ "$#" -ge 2 ] || die "--task 需要值"; task="$2"; shift ;;
    --project-root) [ "$#" -ge 2 ] || die "--project-root 需要路径"; project_root="$2"; shift ;;
    --budget)       [ "$#" -ge 2 ] || die "--budget 需要数字"; budget="$2"; shift ;;
    --brain-lines)  [ "$#" -ge 2 ] || die "--brain-lines 需要数字"; brain_lines="$2"; shift ;;
    --out)          [ "$#" -ge 2 ] || die "--out 需要路径"; out_file="$2"; shift ;;
    --no-reports)   no_reports=1 ;;
    -h|--help)      usage; exit 0 ;;
    -*)             die "未知选项 $1" ;;
    *)
      if [ -z "$doc_root" ]; then doc_root="$1"; else die "多余参数 $1"; fi
      ;;
  esac
  shift
done

[ -n "$doc_root" ] || { usage >&2; exit 2; }
[ -d "$doc_root" ] || die "文档根目录不存在：$doc_root"
doc_root="$(cd "$doc_root" && pwd)"
case "$budget" in ''|*[!0-9]*) die "--budget 必须是非负整数" ;; esac
case "$brain_lines" in ''|*[!0-9]*) die "--brain-lines 必须是非负整数" ;; esac

[ -n "$project_root" ] || project_root="$(dirname "$doc_root")"
[ -d "$project_root" ] || die "项目根不存在：$project_root"
project_root="$(cd "$project_root" && pwd)"

if [ -n "$out_file" ]; then
  out_dir="$(dirname "$out_file")"
  [ -d "$out_dir" ] || die "--out 的父目录不存在：$out_dir"
fi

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

task_block() {
  local file="$1" t="$2"
  [ -f "$file" ] || return 0
  awk -v t="$t" '
    $0 ~ ("^###?[[:space:]]+" t "([[:space:]]|（|$)") { inblock = 1; print; next }
    inblock && /^###?[[:space:]]/ { exit }
    inblock { print }
  ' "$file"
}

extract_section() {
  local file="$1" heading="$2" max="${3:-12}"
  [ -f "$file" ] || return 0
  awk -v h="$heading" -v max="$max" '
    $0 ~ ("^##+[[:space:]]+" h "([[:space:]]|$)") { inblock = 1; print; next }
    inblock && /^##[[:space:]]/ { exit }
    inblock { print; n++; if (n >= max) { print "…（截断，见原报告）"; exit } }
  ' "$file"
}

envelope_line() {
  local cr="$1" auth
  auth="$(record_file AUTHORIZATIONS.md || true)"
  [ -n "$auth" ] && [ -n "$cr" ] || return 0
  awk -v want="$cr" '
    function flush() {
      if (policy != "" && cr_tag == want && !done) {
        printf "- 信封：%s（到期 %s，提交上限 %s）\n", policy, (expy == "" ? "?" : expy), (maxc == "" ? "?" : maxc)
        done = 1
      }
    }
    /^## / { flush(); policy = ""; expy = ""; maxc = ""; cr_tag = ""
             if (match($0, /CR-[0-9]+/)) cr_tag = substr($0, RSTART, RLENGTH); next }
    policy == "" && /^policy:[[:space:]]*/ { line = $0; sub(/^policy:[[:space:]]*/, "", line); policy = line; next }
    expy == "" && /^expires:[[:space:]]*/ { line = $0; sub(/^expires:[[:space:]]*/, "", line); expy = line; next }
    maxc == "" && /^max_commits:[[:space:]]*/ { line = $0; sub(/^max_commits:[[:space:]]*/, "", line); maxc = line; next }
    END { flush() }
  ' "$auth"
}

cr="$(current_cr)"
task_arg="$task"
[ -n "$task" ] || task="$cr"

brain_file="$(record_file PROJECT_BRAIN.md || true)"
contract_file="$doc_root/DOCS_CONTRACT.md"
worklog_file="$(record_file WORKLOG.md || true)"
tasks_file="$doc_root/04-tasks.md"

tmp="$(mktemp "${TMPDIR:-/tmp}/losskill-pack.XXXXXX")" || die "无法创建临时文件"
trap 'rm -f "$tmp"' EXIT

warnings=""
brain_last=""
if [ -n "$brain_file" ]; then
  brain_last="$(grep -m1 '最后验证' "$brain_file" 2>/dev/null | grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}' | head -1 || true)"
  if [ -n "$brain_last" ]; then
    last_s="$(date -d "$brain_last" +%s 2>/dev/null || true)"
    now_s="$(date +%s)"
    if [ -n "$last_s" ] && [ $(( (now_s - last_s) / 86400 )) -gt 90 ]; then
      warnings="${warnings}- 大脑最后验证 ${brain_last} 已超过 90 天，优先复验或标「可能过期」。"$'\n'
    fi
  fi
else
  warnings="${warnings}- 缺少 PROJECT_BRAIN.md：结论多标 [推断]，先让 Steward 补建。"$'\n'
fi

missing_digest=0
reports=""
if [ "$no_reports" -eq 0 ] && [ -d "$doc_root/reports" ]; then
  dirs=("$doc_root/reports")
  [ -d "$doc_root/reports/archive" ] && dirs+=("$doc_root/reports/archive")
  reports="$(find "${dirs[@]}" -maxdepth 1 -type f -name '*.md' 2>/dev/null \
    | grep -E '/(dev|review|meta)-[0-9]{4}-' \
    | { if [ -n "$task_arg" ]; then grep -F "$task_arg" || true; else cat; fi } \
    | sort | tail -3)"
fi

{
  printf '<!-- context-pack: generated=%s doc_root=%s project_root=%s task=%s cr=%s budget=%s -->\n' \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$doc_root" "$project_root" "${task_arg:-未指定}" "${cr:-无}" "$budget"
  printf '# Context Pack — %s%s\n\n' "${task_arg:-未指定任务}" "${cr:+ / $cr}"

  printf '## 0. 读法（四层记忆）\n'
  printf -- '- L1 工作记忆：本任务；只读本包列出的切片，不通读全仓库。\n'
  printf -- '- L2 情节记忆：报告摘要与 WORKLOG；完整证据在下方指针路径。\n'
  printf -- '- L3 语义记忆：大脑与文档契约；与代码冲突时以代码/运行结果为准。\n'
  printf -- '- L4 程序记忆：Skill 与脚本，按需加载；本包不复制。\n\n'

  printf '## 1. 任务（L2 情节）\n'
  if [ -n "$task_arg" ]; then
    block="$(task_block "$tasks_file" "$task_arg")"
    if [ -n "$block" ]; then
      printf '%s\n' "$block"
    else
      printf -- '- 04-tasks.md 未找到 %s；先核对任务编号。\n' "$task_arg"
    fi
  elif [ -n "$cr" ]; then
    printf -- '- 未指定 --task；报告按当前 CR %s 取最近 3 份，任务细节见 04-tasks.md。\n' "$cr"
  else
    printf -- '- 未指定 --task，且 STATUS 无当前 CR。\n'
  fi
  printf '\n'

  printf '## 2. 语义记忆切片（L3）\n'
  printf '### PROJECT_BRAIN.md\n'
  if [ -n "$brain_file" ]; then
    printf '<!-- %s ；最后验证：%s -->\n' "$brain_file" "${brain_last:-未标注}"
    sed -n "1,${brain_lines}p" "$brain_file"
    total="$(wc -l < "$brain_file")"
    [ "$total" -gt "$brain_lines" ] && printf '…（共 %s 行，已截断；完整内容见 %s）\n' "$total" "$brain_file"
  else
    printf -- '- 缺失。\n'
  fi
  printf '\n### DOCS_CONTRACT.md\n'
  if [ -f "$contract_file" ]; then
    printf '<!-- %s -->\n' "$contract_file"
    sed -n '1,60p' "$contract_file"
    total="$(wc -l < "$contract_file")"
    [ "$total" -gt 60 ] && printf '…（共 %s 行，已截断）\n' "$total"
  else
    printf -- '- 缺失。\n'
  fi
  printf '\n'

  printf '## 3. 情节摘要（L2）\n'
  printf '### 状态\n'
  for key in '当前门禁' 'G1 已确认' '通道' '并行组' 'G3 已接受' '记录根'; do
    val="$(field "$key")"
    [ -n "$val" ] && printf -- '- %s：%s\n' "$key" "$val"
  done
  envelope_line "$cr"
  printf '\n'

  printf '### 最近报告（结论 / 上下文增量）\n'
  if [ -n "$reports" ]; then
    report_total="$(printf '%s\n' "$reports" | grep -c . || true)"
    printf '<!-- %s 份 -->\n' "$report_total"
    while IFS= read -r r; do
      [ -n "$r" ] || continue
      printf '#### %s\n' "$r"
      sec="$(extract_section "$r" '结论' 10)"
      dig="$(extract_section "$r" '上下文增量' 12)"
      if [ -n "$sec" ] || [ -n "$dig" ]; then
        [ -n "$sec" ] && printf '%s\n' "$sec"
        [ -n "$dig" ] && printf '%s\n' "$dig"
      else
        missing_digest=$((missing_digest + 1))
        printf -- '- 无「结论 / 上下文增量」摘要块；按原始报告读，或让角色补写。\n'
      fi
      printf '\n'
    done <<< "$reports"
  else
    printf -- '- 未找到含 %s 的报告（或 --no-reports）。\n' "${task_arg:-${cr:-当前任务}}"
    printf '\n'
  fi
  if [ -n "$worklog_file" ]; then
    printf '### WORKLOG 最近 5 条\n'
    printf '<!-- %s -->\n' "$worklog_file"
    grep -E '^\| LOG-' "$worklog_file" 2>/dev/null | head -5 || true
    printf '\n'
  fi

  printf '## 4. 风险与预算\n'
  [ -n "$warnings" ] && printf '%s' "$warnings"
  if [ "$missing_digest" -gt 0 ]; then
    printf -- '- %s 份报告缺少上下文增量；Steward 合并前先补。\n' "$missing_digest"
  fi
  [ -z "$warnings" ] && [ "$missing_digest" -eq 0 ] && printf -- '- 未发现明显过期或缺失项。\n'
} > "$tmp"

lines="$(wc -l < "$tmp")"
if [ "$lines" -gt "$budget" ]; then
  echo "WARN: context pack ${lines} 行，超过预算 ${budget}；减少 --brain-lines 或先补摘要。" >&2
fi

if [ -n "$out_file" ]; then
  cp "$tmp" "$out_file" || die "写入失败：$out_file"
  echo "[ok] context pack -> $out_file（${lines} 行，预算 ${budget}）" >&2
else
  cat "$tmp"
fi
