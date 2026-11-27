#!/usr/bin/env python3
"""Claude Code PreToolUse 守卫：拦截高危命令与敏感文件，并写 JSONL 审计。

设计边界：
- 这是宿主权限之上的第二道拦截，不是沙箱；不替代 AUTHORIZATIONS.md 的授权台账。
- 只读 stdin 的 hook JSON，不修改任何项目文件。
- 解析失败或无 Python 时放行并记审计（fail-open），宿主权限仍是最后一道。

规则分三类：
1. destructive / remote-write / privilege：rm 根目录、force push、git reset --hard、
   mkfs、dd 写设备、管道执行远程脚本等。
2. secret：写 .env / 私钥 / credentials 等；读私钥直接拒绝，读 .env 改为询问。
3. self-protect：写 .git/hooks、.git/config、~/.claude/settings*.json、~/.claude/hooks。

审计：默认 ~/.claude/audit/losskill-guard.jsonl；可用 LOSSKILL_AUDIT_LOG 覆盖。
"""

import datetime
import json
import os
import re
import sys

MAX_TARGET = 500
AUDIT_DEFAULT = os.path.expanduser("~/.claude/audit/losskill-guard.jsonl")

DENY = "deny"
ASK = "ask"
ALLOW = "allow"


def now_iso():
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def redact(text):
    """去掉命令里可能出现的凭据，避免审计日志自己变成泄密点。"""
    s = str(text)
    s = re.sub(
        r"(?i)((?:api[_-]?key|access[_-]?key|secret|token|password|passwd|authorization)"
        r"\s*[=:]\s*)([^\s'\";]+)",
        r"\1***",
        s,
    )
    s = re.sub(r"(?i)(bearer\s+)[A-Za-z0-9._\-]+", r"\1***", s)
    return s


def truncate(text, limit=MAX_TARGET):
    s = redact(text).replace("\n", "\\n")
    return s if len(s) <= limit else s[:limit] + "…"


def norm_path(raw):
    p = os.path.expandvars(os.path.expanduser(str(raw))).replace("\\", "/")
    p = os.path.normpath(p).replace("\\", "/")
    return p


def win_drive(path):
    """把 git bash 的 /c/Users/x 归一成 C:/Users/x，便于和 expanduser 比较。"""
    m = re.match(r"^/([A-Za-z])/(.*)$", path)
    if m:
        return m.group(1).upper() + ":/" + m.group(2)
    return path


def lower_win(path):
    return path.lower() if os.name == "nt" else path


HOME_CLAUDE = lower_win(win_drive(norm_path("~/.claude")))
GIT_SELF = re.compile(r"(^|/)\.git/(config|hooks)(/|$)", re.I)


def is_global_claude(path):
    low = lower_win(win_drive(path))
    prefix = HOME_CLAUDE.rstrip("/") + "/"
    if not low.startswith(prefix):
        return False
    rel = low[len(prefix):]
    return rel.startswith("hooks/") or bool(re.match(r"^settings[^/]*\.json$", rel))


def audit(entry):
    path = os.environ.get("LOSSKILL_AUDIT_LOG") or AUDIT_DEFAULT
    try:
        folder = os.path.dirname(path)
        if folder:
            os.makedirs(folder, exist_ok=True)
        if os.path.exists(path) and os.path.getsize(path) > 5 * 1024 * 1024:
            rotated = path + ".1"
            try:
                os.replace(path, rotated)
            except OSError:
                pass
        with open(path, "a", encoding="utf-8") as fh:
            fh.write(json.dumps(entry, ensure_ascii=False) + "\n")
        os.chmod(path, 0o600)
    except Exception:
        pass


def emit(decision, reason):
    if decision == ALLOW:
        return
    print(
        json.dumps(
            {
                "hookSpecificOutput": {
                    "hookEventName": "PreToolUse",
                    "permissionDecision": decision,
                    "permissionDecisionReason": reason,
                }
            },
            ensure_ascii=True,  # Windows 控制台可能是 GBK；转义后 stdout 保持纯 ASCII
        )
    )


# ---- 命令规则：顺序即优先级，deny 放在 ask 前面 ----
HOME_PATH = (
    r"(?:~/?|\$HOME/?|/home/[^/\s]+/?|"
    r"/[A-Za-z]/Users/[^/\s]+/?|[A-Za-z]:/Users/[^/\s]+/?)"
)
SELF_TARGET = (
    r"(?:/etc/|" + HOME_PATH + r"\.ssh/|" + HOME_PATH + r"\.aws/|"
    + HOME_PATH + r"\.claude/(?:settings[^/\s]*\.json|hooks/))"
)

BASH_RULES = [
    (
        r"\brm\s+(-[A-Za-z]*(?:[rR][A-Za-z]*[fF]|[fF][A-Za-z]*[rR])[A-Za-z]*)\s+"
        r"(/\*?|~/?|\$HOME/?|/home/?|/Users/?|/home/[^/\s]+/?|/Users/[^/\s]+/?|"
        r"/[A-Za-z]/Users/[^/\s]+/?|[A-Za-z]:/Users/[^/\s]+/?|[A-Za-z]:[/\\]?\*?)"
        r"(?=\s|$)",
        DENY,
        "destructive",
        "递归删除根目录/家目录属于 A3，需用户本人执行",
    ),
    (
        r"\brm\s+-[A-Za-z]*(?:[rR][A-Za-z]*[fF]|[fF][A-Za-z]*[rR])[A-Za-z]*\s+(\.git|\.\.?)(\s|$)",
        DENY,
        "destructive",
        "递归删除 .git 或当前目录会破坏可回退性",
    ),
    (
        r"\b(remove-item|ri|del)\b[^\n]*-recurse[^\n]*-force[^\n]*"
        r"(~/|\$HOME|[A-Za-z]:[/\\]?\s*$|[/\\]\s*$)",
        DENY,
        "destructive",
        "PowerShell 递归强删家目录/盘根属 A3",
    ),
    (
        r"\bgit\s+push\b[^\n]*(--force-with-lease|--force|\s-f(\s|$))",
        DENY,
        "remote-write",
        "force push 属 A3；改写远端历史需用户本人确认",
    ),
    (
        r"\bgit\s+reset\s+--hard\b",
        DENY,
        "destructive",
        "git reset --hard 会丢弃未提交改动；先确认或改用 stash",
    ),
    (
        r"\bgit\s+clean\s+-[A-Za-z]*[fF][A-Za-z]*",
        DENY,
        "destructive",
        "git clean 会删除未跟踪文件；确认清单后由用户执行",
    ),
    (
        r"\bdd\b[^\n]*\bof=/dev/",
        DENY,
        "destructive",
        "直接写块设备会破坏磁盘",
    ),
    (
        r"\b(mkfs(\.[a-z0-9]+)?|fdisk|parted)\b",
        DENY,
        "destructive",
        "分区/格式化属 A3",
    ),
    (
        r"\b(shutdown|reboot|poweroff|halt)\b",
        DENY,
        "privilege",
        "关机/重启属 A3",
    ),
    (
        r"\b(chmod|chown)\s+-R\s+[0-7]*\s+/\s*$",
        DENY,
        "privilege",
        "递归改根目录权限属 A3",
    ),
    (
        r"\b(curl|wget|iwr|invoke-webrequest)\b[^\n|]*\|\s*(sudo\s+)?"
        r"(sh|bash|zsh|powershell|pwsh|iex)\b",
        ASK,
        "remote-exec",
        "从网络直接执行脚本，需确认来源",
    ),
    (
        r"(?:>\s*|\btee\s+(?:-a\s+)?)" + SELF_TARGET,
        DENY,
        "self-protect",
        "写入系统/密钥/全局 Claude 配置目录属 A3",
    ),
    (
        r"\brm\s+(-[A-Za-z]*(?:[rR][A-Za-z]*[fF]|[fF][A-Za-z]*[rR])[A-Za-z]*)\s+"
        + HOME_PATH + r"\.(?:ssh|aws|gnupg|claude)(?:/|\s|$)",
        DENY,
        "secret",
        "删除密钥/全局配置目录属 A3",
    ),
    (
        r"\b(?:cat|less|more|head|tail|strings|base64)\b[^\n]*"
        + HOME_PATH + r"\.(?:ssh|aws|gnupg)/",
        DENY,
        "secret",
        "读取密钥目录属 A3",
    ),
    (
        r"\b(env|printenv|cat)\b[^\n|]*(\.env\b|\.ssh/|\.aws/)[^\n|]*\|\s*"
        r"(curl|wget|nc|ncat|ssh|scp)\b",
        DENY,
        "exfil",
        "疑似把密钥/环境变量外传，属 A3",
    ),
    (
        r"\bsudo\s+(rm|dd|mkfs|fdisk|parted|systemctl|tee)\b",
        ASK,
        "privilege",
        "sudo 写系统状态，需确认",
    ),
]

SECRET_FILE = re.compile(
    r"(^|/)(\.env(\.(?!example$|sample$|template$|dist$)[^/]*)?|"
    r"id_rsa|id_ed25519|id_ecdsa|credentials\.json|"
    r"service-account[^/]*\.json|\.netrc|\.pypirc|"
    r"[^/]+\.(pem|key|p12|pfx|keystore|jks))$",
    re.I,
)
PRIVATE_KEY = re.compile(r"(^|/)(id_rsa|id_ed25519|id_ecdsa|[^/]+\.(pem|key|p12|pfx))$", re.I)
ENV_FILE = re.compile(r"(^|/)\.env(\.(?!example$|sample$|template$|dist$)[^/]*)?$", re.I)
SSH_AWS = re.compile(r"(^|/)(\.ssh|\.aws|\.gnupg)(/|$)", re.I)


def check_path(tool, raw_path):
    """返回 (decision, category, reason) 或 None。"""
    if not raw_path:
        return None
    path = lower_win(norm_path(raw_path))
    if SSH_AWS.search(path):
        return DENY, "secret", "~/.ssh、~/.aws、~/.gnupg 属 A3，Agent 不得读写"
    if PRIVATE_KEY.search(path):
        return DENY, "secret", "私钥/证书文件属 A3，Agent 不得读写"
    if tool in ("Write", "Edit", "MultiEdit", "NotebookEdit"):
        if is_global_claude(path):
            return DENY, "self-protect", "不得由 Agent 改写全局 ~/.claude 配置或 hooks"
        if GIT_SELF.search(path):
            return DENY, "self-protect", "不得由 Agent 改写 .git/config 或 .git/hooks"
    if ENV_FILE.search(path):
        if tool in ("Write", "Edit", "MultiEdit", "NotebookEdit"):
            return DENY, "secret", "写入 .env 可能覆盖真实密钥；由用户本人改"
        return ASK, "secret", "读取 .env 会接触密钥，请确认"
    if SECRET_FILE.search(path) and tool in ("Write", "Edit", "MultiEdit", "NotebookEdit"):
        return DENY, "secret", "疑似凭据文件，写入属 A3"
    return None


def collect_target(tool, tool_input):
    if tool in ("Write", "Edit", "MultiEdit"):
        return tool_input.get("file_path") or tool_input.get("path") or ""
    if tool == "NotebookEdit":
        return tool_input.get("notebook_path") or ""
    if tool == "Read":
        return tool_input.get("file_path") or ""
    if tool == "Bash":
        return tool_input.get("command") or ""
    return ""


def main():
    raw = sys.stdin.read()
    try:
        data = json.loads(raw) if raw.strip() else {}
    except Exception:
        audit(
            {
                "ts": now_iso(),
                "event": "PreToolUse",
                "tool": "unknown",
                "decision": ALLOW,
                "category": "parse_error",
                "reason": "hook 输入不是合法 JSON，已放行",
                "target": truncate(raw),
            }
        )
        return 0

    tool = data.get("tool_name") or "unknown"
    tool_input = data.get("tool_input") or {}
    if not isinstance(tool_input, dict):
        tool_input = {}
    target = collect_target(tool, tool_input)

    decision, category, reason = ALLOW, "ok", ""

    if tool == "Bash":
        command = str(tool_input.get("command") or "")
        for pattern, rule_decision, rule_category, rule_reason in BASH_RULES:
            if re.search(pattern, command, re.I):
                decision, category, reason = rule_decision, rule_category, rule_reason
                break
    else:
        verdict = check_path(tool, target)
        if verdict:
            decision, category, reason = verdict

    audit(
        {
            "ts": now_iso(),
            "event": data.get("hook_event_name") or "PreToolUse",
            "session": data.get("session_id") or "",
            "tool": tool,
            "decision": decision,
            "category": category,
            "reason": reason,
            "target": truncate(target),
            "cwd": truncate(data.get("cwd") or ""),
        }
    )
    emit(decision, reason)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as exc:  # 守卫自身异常不得卡住会话
        try:
            audit(
                {
                    "ts": now_iso(),
                    "event": "PreToolUse",
                    "tool": "unknown",
                    "decision": ALLOW,
                    "category": "guard_error",
                    "reason": str(exc)[:200],
                }
            )
        except Exception:
            pass
        sys.exit(0)
