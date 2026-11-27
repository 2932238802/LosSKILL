#!/usr/bin/env bash
# Claude Code PreToolUse 守卫入口：选择可用的 Python 运行 guard.py。
#
# 用法（由 settings.json 的 PreToolUse 调用，不需要手工执行）：
#   bash ~/.claude/hooks/guard.sh   # 从 stdin 读 hook JSON
#
# 规则与审计字段见同目录 README-guard.md；实现在 guard.py。
# 性能：普通 Read 直接放行（不启动 Python、不记审计）；其余工具走 guard.py。
# 没有可用 Python 时降级放行并写一行 audit（宿主权限仍是最后一道）。
set -u

d="$(cd "$(dirname "$0")" && pwd)"
payload="$(cat)"

# 快速放行：普通 Read（路径不含敏感特征）不启动 Python，避免给每次读文件加 ~100ms。
# 大小写不敏感：Windows 上 .ENV / key.PEM 与 .env / key.pem 是同一个文件。
shopt -s nocasematch
if [[ $payload =~ \"tool_name\"[[:space:]]*:[[:space:]]*\"Read\" ]]; then
  if ! [[ $payload =~ \"file_path\"[[:space:]]*:[[:space:]]*\"[^\"]*(\.env|\.pem|\.key|\.p12|\.pfx|id_rsa|id_ed25519|id_ecdsa|credentials|\.ssh|\.aws|\.gnupg)[^\"]*\" ]]; then
    exit 0
  fi
fi

# 不做 `py -3 -c` 探测：那会多起一次 Python（实测 ~75ms）。直接用，失败再降级。
if command -v py >/dev/null 2>&1; then
  printf '%s' "$payload" | ( cd "$d" && py -3 guard.py ) && exit 0
fi
if command -v python3 >/dev/null 2>&1; then
  printf '%s' "$payload" | ( cd "$d" && python3 guard.py ) && exit 0
fi

tool="unknown"
[[ $payload =~ \"tool_name\"[[:space:]]*:[[:space:]]*\"([^\"]*)\" ]] && tool="${BASH_REMATCH[1]}"
log="${LOSSKILL_AUDIT_LOG:-$HOME/.claude/audit/losskill-guard.jsonl}"
if mkdir -p "$(dirname "$log")" 2>/dev/null; then
  printf '{"ts":"%s","event":"PreToolUse","tool":"%s","decision":"allow","category":"guard-unavailable","reason":"no python3"}\n' \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$tool" >>"$log" 2>/dev/null
fi
exit 0
