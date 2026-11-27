#!/usr/bin/env bash
# 按改动文件清单判定 S/M/L、流程通道与门禁路由；只读，不写文件。
#
# 用法：
#   ./scripts/route-change.sh --project-root /path/to/project
#   ./scripts/route-change.sh --project-root . --staged
#   ./scripts/route-change.sh --files "src/a.ts src/b.ts"
#   ./scripts/route-change.sh --project-root . --docs-root LosAngelousDocs
#
# 选项：
#   --project-root DIR 项目根（--files 模式下可省略，默认当前目录）
#   --docs-root DIR    文档根目录（用于输出下一步命令）
#   --staged           只检查已暂存改动（git diff --cached）
#   --files "..."      显式给文件清单（空格分隔），不调用 git
#   --quiet            只输出一行结论
#   -h, --help
#
# 退出码：0 = 已输出路由建议（无改动也返回 0）；2 = 用法/路径错误。
#
# 判定顺序：文档/文案 → 迁移/鉴权/部署 → 依赖/构建 → 接口/跨模块 → 文件数。
# 拿不准时输出完整流程，不放宽门禁。

set -uo pipefail

LOSSKILL_HOME="${LOSSKILL_HOME:-$(cd "$(dirname "$0")/.." && pwd)}"

project_root=""
docs_root=""
files_arg=""
staged=0
quiet=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    --project-root) [ "$#" -ge 2 ] || { echo "Error: --project-root 需要路径" >&2; exit 2; }; project_root="$2"; shift ;;
    --docs-root)    [ "$#" -ge 2 ] || { echo "Error: --docs-root 需要路径" >&2; exit 2; }; docs_root="$2"; shift ;;
    --files)        [ "$#" -ge 2 ] || { echo "Error: --files 需要文件清单" >&2; exit 2; }; files_arg="$2"; shift ;;
    --staged)       staged=1 ;;
    --quiet)        quiet=1 ;;
    -h|--help)
      awk '
        NR == 1 { next }
        /^#/ { while (pending > 0) { print ""; pending-- }
               line = $0; sub(/^# ?/, "", line); print line; started = 1; next }
        /^[[:space:]]*$/ { if (started) pending++; next }
        { exit }
      ' "$0"
      exit 0 ;;
    *) echo "Error: 未知选项 $1" >&2; exit 2 ;;
  esac
  shift
done

[ -n "$project_root" ] || project_root="$(pwd)"
[ -d "$project_root" ] || { echo "Error: 项目根不存在：$project_root" >&2; exit 2; }
project_root="$(cd "$project_root" && pwd)"

if [ -n "$files_arg" ]; then
  files="$(printf '%s' "$files_arg" | tr ' ' '\n' | sed '/^[[:space:]]*$/d')"
else
  command -v git >/dev/null 2>&1 || { echo "Error: 需要 git，或改用 --files" >&2; exit 2; }
  git -C "$project_root" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
    || { echo "Error: 不是 git 仓库：$project_root（或改用 --files）" >&2; exit 2; }
  if [ "$staged" -eq 1 ]; then
    files="$(git -C "$project_root" diff --cached --name-only 2>/dev/null)"
  else
    files="$(git -C "$project_root" diff --name-only HEAD 2>/dev/null)"
    untracked="$(git -C "$project_root" ls-files --others --exclude-standard 2>/dev/null)"
    files="$(printf '%s\n%s\n' "$files" "$untracked" | sed '/^[[:space:]]*$/d' | sort -u)"
  fi
fi

n="$(printf '%s\n' "$files" | sed '/^[[:space:]]*$/d' | wc -l | tr -d ' ')"
if [ "$n" -eq 0 ]; then
  echo "未检测到改动（工作区干净，或无暂存文件）。"
  exit 0
fi

low="$(printf '%s\n' "$files" | tr '[:upper:]' '[:lower:]')"
hit() { printf '%s\n' "$low" | grep -Eq "$1"; }

auth_hit=0; data_hit=0; deploy_hit=0; deps_hit=0; build_hit=0; interface_hit=0
hit '(^|/)(auth|permission|permissions|rbac|acl)(/|\.|_|-)' && auth_hit=1
hit '(^|/)(migrations?|schema|seeds?)(/|\.|_|-)|\.sql$' && data_hit=1
hit '(^|/)deploy(/|$)|(^|/)\.env(\.|$)' && deploy_hit=1
hit '(^|/)(package(-lock)?\.json|pnpm-lock\.yaml|yarn\.lock|cargo\.(toml|lock)|go\.(mod|sum)|requirements[^/]*\.txt|poetry\.lock|pipfile(\.lock)?|pyproject\.toml|composer\.(json|lock)|gemfile(\.lock)?)$' && deps_hit=1
hit '(^|/)\.github/workflows/|(^|/)(dockerfile|docker-compose[^/]*|makefile|build\.gradle|pom\.xml|\.gitlab-ci\.yml|jenkinsfile)(\.|/|$)' && build_hit=1
hit '(^|/)(api|routes?|controllers?|dto|proto|graphql|openapi|schemas?)(/|\.)|(^|/)(api|dto)[-_]|\.(proto|graphql|gql)$' && interface_hit=1

docs_only=1
while IFS= read -r f; do
  [ -z "$f" ] && continue
  case "$(printf '%s' "$f" | tr '[:upper:]' '[:lower:]')" in
    *.md|losangelousdocs/*|docs/*|assets/*) ;;
    *) docs_only=0 ;;
  esac
done <<< "$files"

top_dirs="$(printf '%s\n' "$files" | sed '/^[[:space:]]*$/d' | awk -F/ 'NF>1{print tolower($1)}' | sort -u | grep -vE '^(losangelousdocs|docs|assets|tests?|__tests__|reports)$' || true)"
top_n="$(printf '%s\n' "$top_dirs" | sed '/^[[:space:]]*$/d' | wc -l | tr -d ' ')"
cross=0
[ "$top_n" -gt 1 ] && cross=1

level=""; channel=""; g4=""; merge=""; auth=""; reasons=()

if [ "$docs_only" -eq 1 ]; then
  level="S"; reasons+=("全部为文档/文案改动（$n 个文件）")
  channel="S 快车道"
  g4="可豁免（需用户同意）"
  merge="跳过 G0 选项讨论 / G2.5 / G3.5 / G4"
  auth="A1w（G1 信封）；commit 走 A1c（Review）"
elif [ "$deploy_hit" -eq 1 ] || [ "$auth_hit" -eq 1 ] || [ "$data_hit" -eq 1 ]; then
  level="L"; reasons+=("命中高风险路径：迁移/schema、鉴权/权限或部署")
  channel="完整流程"
  g4="必须启动"
  merge="不允许合流"
  auth="A3（用户本人：迁移 / 鉴权 / 生产）；commit 走 A1c"
elif [ "$deps_hit" -eq 1 ] || [ "$build_hit" -eq 1 ]; then
  level="L"; reasons+=("命中依赖清单或构建/CI 配置")
  channel="完整流程"
  g4="必须启动"
  merge="不允许合流"
  auth="A2（Steward：依赖 / 构建 / CI）；commit 走 A1c"
elif [ "$interface_hit" -eq 1 ]; then
  level="M"; reasons+=("命中接口/契约相关路径")
  channel="完整流程"
  g4="建议启动；仅当 G3 通过且无 P0/P1 时可豁免"
  merge="G0+G1 可一次确认；G2.5 可并入 G3；G3.5 单模块可豁免"
  auth="A1w（G1 信封）；契约变更需用户确认；commit 走 A1c"
elif [ "$cross" -eq 1 ]; then
  level="M"; reasons+=("改动跨越 $top_n 个顶层目录（跨模块，需人工确认）")
  channel="完整流程"
  g4="按 §2.2：跨模块默认必须启动"
  merge="G0+G1 可一次确认；G2.5 可并入 G3"
  auth="A1w（G1 信封）；commit 走 A1c"
elif [ "$n" -le 3 ]; then
  level="S"; reasons+=("$n 个文件，未命中接口/数据/鉴权/依赖/构建规则")
  channel="S 快车道"
  g4="可豁免（需用户同意）"
  merge="跳过 G0 选项讨论 / G2.5 / G3.5 / G4"
  auth="A1w（G1 信封）；commit 走 A1c（Review）"
elif [ "$n" -le 15 ]; then
  level="M"; reasons+=("$n 个文件，未命中高风险规则")
  channel="完整流程"
  g4="建议启动；仅当 G3 通过且无 P0/P1 时可豁免"
  merge="G0+G1 可一次确认；G2.5 可并入 G3；G3.5 单模块可豁免"
  auth="A1w（G1 信封）；commit 走 A1c（Review）"
else
  level="L"; reasons+=("$n 个文件，超过 M 的 15 文件上限")
  channel="完整流程"
  g4="必须启动"
  merge="不允许合流"
  auth="A1w（G1 信封）；commit 走 A1c（Review）"
fi

[ "$cross" -eq 1 ] && reasons+=("顶层目录：$(printf '%s' "$top_dirs" | tr '\n' ',' | sed 's/,$//')")

docs="${docs_root:-<文档根目录>}"
next_cmds=""
if [ "$docs_only" -eq 1 ]; then
  next_cmds="  $LOSSKILL_HOME/scripts/dispatch.sh $docs --role doc --task T-xxx"
elif [ "$level" = "S" ]; then
  next_cmds="  $LOSSKILL_HOME/scripts/dispatch.sh $docs --role dev --task T-xxx"
else
  next_cmds="  $LOSSKILL_HOME/scripts/check-docs.sh $docs --gate g1 --project-root $project_root"
  next_cmds="$next_cmds"$'\n'"  $LOSSKILL_HOME/scripts/dispatch.sh $docs --role dev --task T-xxx --check"
fi

if [ "$quiet" -eq 1 ]; then
  echo "$level / $channel / G4=$g4 / $auth"
  exit 0
fi

echo "== 改动路由 =="
echo "文件数：$n"
echo "分级：$level（与 AGENTS.md 的 S/M/L 对齐）"
echo "通道：$channel"
echo "G4：$g4"
echo "可合流：$merge"
echo "授权：$auth"
echo "跨模块：$([ "$cross" -eq 1 ] && echo 是 || echo 否)"
echo "依据："
for r in "${reasons[@]}"; do echo "  - $r"; done
echo "下一步："
printf '%s\n' "$next_cmds"
echo
echo "以上为脚本建议；拿不准时按完整流程，最终以用户确认与 check-docs 退出码为准。"
