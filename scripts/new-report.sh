#!/usr/bin/env bash
# 按角色生成标准报告骨架，预填 report-meta；不覆盖已有报告。
#
# 用法：
#   ./scripts/new-report.sh <文档根目录> --role dev --task T-012
#   ./scripts/new-report.sh <文档根目录> --role review --task T-012 --light
#   ./scripts/new-report.sh <文档根目录> --role meta --task CR-009 --gate G4
#   ./scripts/new-report.sh <文档根目录> --role doc --task CR-009 --dry-run
#
# 选项：
#   --role ROLE       doc / dev / review / meta / steward / spike（必填）
#   --task ID         任务或范围编号（默认用 STATUS 的当前 CR）
#   --gate Gx         门禁（默认：doc=G1、dev=G2、review=G3、meta=G4、steward=G4、spike=G0）
#   --project-root DIR 项目根（默认文档根目录的父目录；用于读 STATUS）
#   --light           S 通道精简骨架（只保留结论、证据与交接）
#   --force           覆盖已存在的同名报告
#   --dry-run         只打印路径与内容，不写入
#   -h, --help
#
# 退出码：0 = 已创建（或 dry-run）；1 = 报告已存在；2 = 用法/路径错误。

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

doc_root=""
project_root=""
role=""
task=""
gate=""
light=0
force=0
dry_run=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    --role)         [ "$#" -ge 2 ] || { echo "Error: --role 需要值" >&2; exit 2; }; role="$2"; shift ;;
    --task)         [ "$#" -ge 2 ] || { echo "Error: --task 需要值" >&2; exit 2; }; task="$2"; shift ;;
    --gate)         [ "$#" -ge 2 ] || { echo "Error: --gate 需要值" >&2; exit 2; }; gate="$2"; shift ;;
    --project-root) [ "$#" -ge 2 ] || { echo "Error: --project-root 需要路径" >&2; exit 2; }; project_root="$2"; shift ;;
    --light)        light=1 ;;
    --force)        force=1 ;;
    --dry-run)      dry_run=1 ;;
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
[ -d "$doc_root/reports" ] || { echo "Error: 缺少 $doc_root/reports（先运行 init-docs.sh）" >&2; exit 2; }

[ -n "$role" ] || { echo "Error: 缺少 --role" >&2; exit 2; }
case "$role" in
  doc|dev|review|meta|steward|spike) ;;
  *) echo "Error: --role 只能是 doc / dev / review / meta / steward / spike" >&2; exit 2 ;;
esac

if [ -z "$project_root" ]; then project_root="$(dirname "$doc_root")"; fi
[ -d "$project_root" ] || project_root="$doc_root"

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

cr="$(current_cr)"
[ -n "$cr" ] || cr="待确认"

if [ -z "$gate" ]; then
  case "$role" in
    doc) gate="G1" ;;
    dev) gate="G2" ;;
    review) gate="G3" ;;
    meta) gate="G4" ;;
    steward) gate="G4" ;;
    spike) gate="G0" ;;
  esac
fi

case "$role" in
  doc) title="Doc Agent 交付报告" ;;
  dev) title="Dev Agent 开发报告" ;;
  review) title="Review Agent 评审报告" ;;
  meta) title="Meta Review 总审报告" ;;
  steward) title="Steward 工作记录" ;;
  spike) title="Spike 调研笔记" ;;
esac

status="完成"
case "$role" in
  review) status="待判定" ;;
  meta) status="待总审" ;;
esac

scope="${task:-$cr}"
scope_safe="$(printf '%s' "$scope" | sed -E 's#[^A-Za-z0-9._-]+#-#g')"
case "$scope_safe" in ""|-*) scope_safe="unscoped" ;; esac
today="$(date +%Y-%m-%d)"
path="$doc_root/reports/$role-$today-$scope_safe.md"

if [ -e "$path" ] && [ "$force" -ne 1 ]; then
  echo "Error: 报告已存在：$path（需要覆盖时加 --force）" >&2
  exit 1
fi

meta_block() {
  cat <<EOF
<!-- report-meta
role: $role
gate: $gate
cr: $cr
task: ${task:--}
status: $status
action: 待填写
commit: -
auth_level: -
auth_action: -
auth_policy: -
auth_evidence: -
auth_scope: -
auth_expires: 随 CR 结束
auth_key: -
-->

- 工作日志：待生成（交付前运行 finish-report.sh）
EOF
}

full_sections() {
  case "$role" in
    doc) cat <<'EOF'

## 本次范围
## G0 / G1 摘要
## 影响分析（模块 / 不变量 / 契约 / 测试）
## 文档与追溯变更
## 上下文增量
## 下一步交接
EOF
    ;;
    dev) cat <<'EOF'

## 变更清单
## AC 验证
## 执行过的命令与结果
## 回归与影响面
## 偏差与假设
## 上下文增量
## 下一步交接
EOF
    ;;
    review) cat <<'EOF'

## 评审基线
## 结论
## AC 判定
## 验证执行
## 缺陷清单（按严重度降序）
## 影响面覆盖
## 上下文增量
## 下一步交接
EOF
    ;;
    meta) cat <<'EOF'

## 材料与缺失
## 结论
## 五层总审（文档 / 实现 / 评审 / 流程 / 结果）
## 返工指令（按优先级）
## 上下文增量
## 下一步交接
EOF
    ;;
    steward) cat <<'EOF'

## 本次合并 / 检查
## 结论
## 上下文增量
## 下一步交接
EOF
    ;;
    spike) cat <<'EOF'

## 调研目标
## 改动面 / 调用方 / 测试
## 风险与未知
## 建议
## 上下文增量
## 下一步交接
EOF
    ;;
  esac
}

light_sections() {
  case "$role" in
    doc) cat <<'EOF'

## 本次范围
## 影响分析（仅改动面）
## 下一步交接
EOF
    ;;
    dev) cat <<'EOF'

## 变更清单
## AC 验证
## 执行过的命令与结果
## 下一步交接
EOF
    ;;
    review) cat <<'EOF'

## 结论
## AC 判定
## 验证执行
## 下一步交接
EOF
    ;;
    meta) cat <<'EOF'

## 结论
## 返工指令（按优先级）
## 下一步交接
EOF
    ;;
    steward) cat <<'EOF'

## 本次合并 / 检查
## 结论
## 下一步交接
EOF
    ;;
    spike) cat <<'EOF'

## 调研目标
## 关键发现
## 下一步交接
EOF
    ;;
  esac
}

content="$(
  printf '# %s\n\n' "$title"
  meta_block
  if [ "$light" -eq 1 ]; then light_sections; else full_sections; fi
)"

if [ "$dry_run" -eq 1 ]; then
  echo "报告路径：$path"
  echo "---"
  printf '%s\n' "$content"
  exit 0
fi

printf '%s\n' "$content" > "$path"
echo "已创建：$path"
echo "下一步：填写 report-meta 的 action，交付前运行 finish-report.sh。"
