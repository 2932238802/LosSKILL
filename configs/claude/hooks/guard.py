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
import shlex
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
    # 先处理 Authorization: [Bearer] <token>：否则通用 key=value 规则只吃掉 Bearer 一词
    s = re.sub(
        r"(?i)(authorization\s*[:=]\s*)(?:bearer\s+)?[A-Za-z0-9._\-]+", r"\1***", s
    )
    s = re.sub(r"(?i)(bearer\s+)[A-Za-z0-9._\-]+", r"\1***", s)
    s = re.sub(
        r"(?i)((?:api[_-]?key|access[_-]?key|secret|token|password|passwd|authorization)"
        r"\s*[=:]\s*)([^\s'\";]+)",
        r"\1***",
        s,
    )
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


# ---- 命令规则：整串扫描只用于不会误伤普通词的规则 ----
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
]

# ---- 按命令段解析：只把「段首程序」当命令，避免命中提交信息/echo 里的词 ----
SHUTDOWN_PROGS = {"shutdown", "reboot", "poweroff", "halt"}
DISK_PROGS = {"fdisk", "parted"}
SHELL_KEYWORDS = {
    "if", "then", "else", "elif", "while", "until", "do", "done", "fi",
    "for", "case", "esac", "select", "function", "{", "}", "(", ")", "!",
}
WRAPPERS = {"sudo", "doas", "command", "exec", "nohup", "env", "xargs", "time"}
DANGEROUS_TARGET = re.compile(
    r"""^(?:
        /\*? | ~/? | \$HOME/? |
        /home/? | /Users/? |
        /home/[^/\s]+/? | /Users/[^/\s]+/? |
        /[A-Za-z]/Users/[^/\s]+/? |
        [A-Za-z]:[\\/]?\*? |
        \.git/? | \. | \./
    )$""",
    re.X | re.I,
)
HOME_SENSITIVE = re.compile(r"(^|/)\.(ssh|aws|gnupg|claude)(/|$)", re.I)


def tokenize(segment):
    try:
        return shlex.split(segment, posix=True)
    except ValueError:
        return segment.split()


def split_segments(command):
    return [
        p.strip()
        for p in re.split(r"(?:&&|\|\||[;|\n(){}`]|\$\()", command)
        if p.strip()
    ]


def iter_segments(command, depth=0):
    """展开命令段与 `bash -c "..."` 的内层命令（最多两层）。"""
    for seg in split_segments(command):
        yield seg
        if depth >= 2:
            continue
        tokens = tokenize(seg)
        for i, tok in enumerate(tokens):
            if tok not in ("bash", "sh", "zsh", "powershell", "pwsh", "cmd"):
                continue
            for j in range(i + 1, min(i + 3, len(tokens))):
                if tokens[j] == "-c" and j + 1 < len(tokens):
                    yield from iter_segments(tokens[j + 1], depth + 1)
                    break


def program_index(tokens):
    """跳过 shell 关键字、前置环境变量与 sudo/xargs 等包装器。"""
    i = 0
    while i < len(tokens):
        tok = tokens[i]
        if re.match(r"^[A-Za-z_][A-Za-z0-9_]*=", tok):
            i += 1
            continue
        if tok in SHELL_KEYWORDS:
            i += 1
            continue
        if tok in WRAPPERS:
            i += 1
            while i < len(tokens) and tokens[i].startswith("-"):
                if tokens[i] in ("-u", "-g", "-p", "-C", "-h", "-r", "-t", "-U",
                                 "-n", "-I", "-L", "-P", "-s") and i + 1 < len(tokens):
                    i += 2
                else:
                    i += 1
            continue
        break
    return i


def program_name(tokens, index):
    if index >= len(tokens):
        return ""
    name = os.path.basename(tokens[index]).lower()
    return name[:-4] if name.endswith(".exe") else name


def flags_of(args):
    flags, targets, end = [], [], False
    for arg in args:
        if not end and arg == "--":
            end = True
            continue
        if not end and arg.startswith("-") and arg != "-":
            flags.append(arg)
            continue
        targets.append(arg)
    return flags, targets


def has_short(flags, ch):
    return any(not f.startswith("--") and ch in f[1:] for f in flags)


def has_recursive(flags):
    return "--recursive" in flags or has_short(flags, "r") or has_short(flags, "R")


def has_force(flags):
    return "--force" in flags or has_short(flags, "f")


def target_dangerous(target):
    return bool(
        DANGEROUS_TARGET.match(target)
        or HOME_SENSITIVE.search(target)
        or PRIVATE_KEY.search(target)
    )


def check_destructive(command):
    """按段首程序解析 rm/git clean/关机/磁盘/权限；返回 (decision, category, reason) 或 None。"""
    found_ask = None
    for seg in iter_segments(command):
        tokens = tokenize(seg)
        i = program_index(tokens)
        prog = program_name(tokens, i)
        if not prog:
            continue
        args = tokens[i + 1:]

        if prog in SHUTDOWN_PROGS:
            return DENY, "privilege", "关机/重启属 A3"
        if prog.startswith("mkfs") or prog in DISK_PROGS:
            return DENY, "destructive", "分区/格式化属 A3"
        if prog == "dd" and any(a.startswith("of=/dev/") for a in args):
            return DENY, "destructive", "直接写块设备会破坏磁盘"
        if prog == "rm":
            flags, targets = flags_of(args)
            if has_recursive(flags) and has_force(flags) and any(target_dangerous(t) for t in targets):
                return DENY, "destructive", "递归强删根目录/家目录/密钥目录属 A3"
        if prog == "git" and args[:1] == ["clean"]:
            flags, _ = flags_of(args[1:])
            if has_force(flags):
                return DENY, "destructive", "git clean -f 会删除未跟踪文件；确认清单后由用户执行"
        if prog in ("chmod", "chown"):
            flags, targets = flags_of(args)
            if has_recursive(flags) and any(t in ("/", "/*") for t in targets):
                return DENY, "privilege", "递归改根目录权限属 A3"
        if prog in ("remove-item", "ri", "del"):
            flags, targets = flags_of(args)
            low = [f.lower() for f in flags]
            if "-recurse" in low and "-force" in low and any(target_dangerous(t) for t in targets):
                return DENY, "destructive", "PowerShell 递归强删家目录/盘根属 A3"
        if prog in ("systemctl", "tee") and "sudo" in tokens[:i]:
            found_ask = (ASK, "privilege", "sudo 写系统状态，需确认")
    return found_ask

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
    if SECRET_FILE.search(path):
        if tool in ("Write", "Edit", "MultiEdit", "NotebookEdit"):
            return DENY, "secret", "疑似凭据文件，写入属 A3"
        return DENY, "secret", "读取凭据文件属 A3"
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
        # 段首解析的结论优先于整串的 ask；deny 覆盖 allow/ask
        verdict = check_destructive(command)
        if verdict and (verdict[0] == DENY or decision == ALLOW):
            decision, category, reason = verdict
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
