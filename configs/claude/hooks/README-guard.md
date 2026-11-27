# PreToolUse 守卫与审计（guard）

## 结论先说

- `guard.sh` 是 Claude Code `PreToolUse` 钩子入口，`guard.py` 是规则实现；命中高危命令/敏感文件时返回 `deny` 或 `ask`，其余放行。
- 每次进入 `guard.py` 的调用（Bash / Write / Edit / MultiEdit / 敏感 Read）写一行 JSONL 审计，默认 `~/.claude/audit/losskill-guard.jsonl`。普通 Read 走快速放行，不启动 Python、不记审计。
- 它是**宿主权限之上的第二道拦截**，不是沙箱；不替代 `AUTHORIZATIONS.md`、A3 人工确认或 harness 自己的权限模型。

## 部署

```bash
./scripts/install-claude-config.sh --dry-run   # 预览
./scripts/install-claude-config.sh             # 部署到 ~/.claude
```

重启 Claude Code 后生效。依赖 Python 3：优先 `py -3`（Windows Launcher），其次 `python3`。两者都不可用时守卫降级放行并写一条 `guard-unavailable` 审计；此时只剩宿主权限。

## 规则

### 命令（Bash）

| 类别 | 命中示例 | 决定 |
|---|---|---|
| destructive | `rm -rf /`、`rm -r -f /`、`rm --recursive --force /`、`rm -rf ~`、`rm -rf $HOME`、`rm -rf C:/`、`rm -rf .`、`rm -rf .git` | deny |
| destructive | `git reset --hard`、`git clean -fdx`、`git clean -d -f`、`git clean --force -d` | deny |
| destructive | `dd ... of=/dev/...`、`mkfs`、`fdisk`、`parted` | deny |
| remote-write | `git push --force` / `--force-with-lease` / `-f` | deny |
| privilege | 段首命令为 `shutdown` / `reboot` / `poweroff` / `halt`；`chmod -R ... /` | deny |
| self-protect | 重定向/tee 写 `/etc/`、`~/.ssh/`、`~/.aws/`、`~/.claude/settings*.json`、`~/.claude/hooks/` | deny |
| secret | `rm -rf ~/.ssh`、`rm -rf ~/.aws`、`cat ~/.ssh/id_rsa` | deny |
| exfil | `cat .env \| curl ...`、`env \| nc ...` | deny |
| remote-exec | `curl ... \| sh`、`wget ... \| bash` | ask |
| privilege | `sudo systemctl ...`、`sudo tee ...` | ask |

放行：项目内清理（`rm -rf node_modules`、`rm -rf /tmp/build`、`rm -rf ./dist`）、普通 `git push`、普通 `rm -f`；提交信息或 `echo` 里出现 `reboot`、`mkfs` 等词不会被当成命令。`rm` 与 `git clean` 按参数逐个解析，拆开的 `-r -f` 与长选项同样拦截；`bash -c "..."` 会展开内层命令（最多两层）。

### 文件（Write / Edit / MultiEdit / Read / NotebookEdit）

| 路径 | 写 | 读 |
|---|---|---|
| `~/.ssh/**`、`~/.aws/**`、`~/.gnupg/**` | deny | deny |
| `id_rsa`、`id_ed25519`、`*.pem`、`*.key`、`*.p12`、`*.pfx` | deny | deny |
| `.env`、`.env.local` 等（`.env.example/sample/template/dist` 除外） | deny | ask |
| `credentials.json`、`service-account*.json`、`.netrc`、`.pypirc` | deny | deny |
| `.git/config`、`.git/hooks/**`、全局 `~/.claude/settings*.json`、`~/.claude/hooks/**` | deny | 放行 |

写凭据文件一律拒绝；读 `.env` 交给用户确认，避免子代理绕过权限静默读取。项目级 `.claude/settings*.json` 不在拦截范围（只保护全局 `~/.claude`），否则 `update-config` 之类的正常改配置会被误伤。

## 审计

一行一个 JSON 对象，追加写，权限 `0600`，超过 5 MB 轮转成 `.jsonl.1`：

```json
{"ts":"2026-11-27T08:07:30Z","event":"PreToolUse","session":"...","tool":"Bash","decision":"deny","category":"destructive","reason":"...","target":"rm -rf /","cwd":"/d/PROJECT/x"}
```

- `target` 截断 500 字符；`API_KEY=...`、`token: ...`、`Bearer ...` 会被替换为 `***`。
- `category`：`ok` / `destructive` / `remote-write` / `remote-exec` / `privilege` / `self-protect` / `secret` / `exfil` / `parse_error` / `guard_error` / `guard-unavailable`。
- 环境变量 `LOSSKILL_AUDIT_LOG` 可改路径（测试与多项目隔离用）。
- 审计不是授权台账：A1c/A2/A3 仍记 `AUTHORIZATIONS.md`，WORKLOG 仍记门禁活动。
- 性能：普通 Read 在 `guard.sh` 内直接放行；其余调用每次约 100–200 ms（Windows 上 bash + Python 启动成本）。

## 测试

```bash
LOSSKILL_AUDIT_LOG=/tmp/guard.jsonl \
  printf '%s' '{"tool_name":"Bash","tool_input":{"command":"rm -rf /"}}' \
  | bash configs/claude/hooks/guard.sh
# 期望输出 permissionDecision: deny
```

完整回归在 `./scripts/selftest.sh` 的 48 号用例；没有可用 Python 时该组 SKIP。

## 已知边界

- 不做语义分析：`bash -c "r''m -rf /"` 这类混淆可能绕过；守卫只提高成本，不保证拦截。
- `rm` / `git clean` / 关机 / 磁盘 / 权限规则按「段首程序」解析；重定向、外传、force push 仍整串扫描，引号内文本偶尔会误伤。
- 普通 Read 的快速放行大小写不敏感；路径含 `.env`、`.ssh`、`credentials` 等特征才进入 Python 守卫。
- 不限制 MCP 工具的参数（只审计 tool 名）；MCP 侧的危险动作仍靠目标服务自身权限。
- `ask` 在无交互的子代理里可能表现为阻塞或自动拒绝，这是宿主行为，不是守卫逻辑。
- 改了规则先跑 `py -3 -m py_compile configs/claude/hooks/guard.py` 与 `./scripts/selftest.sh`，再 `install-claude-config.sh --dry-run` 部署。
