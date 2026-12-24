# 清理技能（收尾：分支与临时文件）

> **硬规则（2026-12-24 固化）**：清理不是「用户提醒才做」，而是每个任务的固定门禁。
> - **任务开始**：记录分支/worktree/`D:\Temp` 临时目录基线（写进开发文档或任务材料）。
> - **commit/push 前**：必须执行本技能并运行 `$LOSSKILL_HOME/scripts/post-task-check.sh <文档根目录> --project-root <项目根> --gate g3 --repo <仓库> --branch <分支> --temp <本任务临时目录>`；退出码非 0 不得提交/推送/宣布完成。
> - **push/tag/CI 后**：回填 commit/tag/流水线号到索引文档；清理失败/被 hook 拦下的旧远端分支，不得留到下一次。
> - **Review/G4**：必须核对清理结果；缺失列为 P1 阻断，不得给「通过/有条件通过」。
> - **报告**：Dev/Review/Meta 报告与收尾回复都必须带「清理结果」小节（已删/已归档/保留证据/待用户确认）。

目标：任务收尾、迁移/重放完成、tag 落定或每次提交/推送前，清理**自己产生**的历史遗留分支与临时文件，保留可复用资产，避免仓库和磁盘越积越乱。

## 1. 触发与边界

**触发（满足任一即必须执行，不需要用户提醒）**：

- **每次 commit / push / 打 tag 之前**（硬门禁，`post-task-check.sh` 校验）；
- tag/CI 落定或分支已合入后；
- 任务完成、准备交付或切换下一单；
- 用户说「清理/打扫分支」「删掉旧分支」「清理临时文件/脚本」「收尾」。

**不做 / 必须停手问用户**：

- 不是自己创建的分支（他人分支、共享集成分支、受保护分支 `main`/`release/*`/`rc` 等）——**一律不删、不改**；
- 含未推送/未合入独有提交的分支——先确认该提交是否已被新 tip/tag 覆盖，无法确认就保留并报告；
- 删除/移动已有 tag、force push、删远端仓库——属 A3，只有用户明确同意才做；
- 临时目录之外的文件、凭据文件、源码、测试、车型参数、文档根目录内容——不当作临时文件清理；
- 无法确定归属或用途的文件/分支——先列出清单问用户，不凭猜测删除。

## 2. 清理历史遗留分支

### 2.1 先盘点（只读）

在每个相关仓库执行：

```bash
git status -sb
git worktree list
git branch -vv
git for-each-ref --sort=-committerdate \
  --format='%(committerdate:iso8601) %(refname:short) %(objectname:short) %(upstream:short) %(subject)' \
  refs/heads refs/remotes/origin
git ls-remote --heads origin
```

必要时比对：

```bash
git branch --merged <目标分支>        # 已合入本地目标
git log --oneline <目标分支>..<分支>  # 分支上是否还有独有提交
git branch -a --contains <commit>     # 哪些分支/tag 指向同一提交
```

### 2.2 分类与判定

| 类别 | 例子 | 处理 |
|---|---|---|
| 可直接列为候选 | 同一功能的备份分支（`backup/*`、`*_bak`）、临时探针/worktree 分支（`tmp/*`、`graft/*`、`wt/*`）、同一需求的旧 feature 分支 | 确认新 tip 已推送、tag/最终分支已落定、CI 有结果（或用户明确放弃）后删除 |
| 需确认后删 | 自己创建但不确定是否还有用的分支、远端自己创建的分支 | 先列 `分支 → commit → 最后提交时间 → 与目标 branch/tag 关系` 给用户确认 |
| 保留 | 当前分支、目标集成分支、正在评审/评审未结束分支、他人分支、主分支、`main`/`release/*`/`rc` | 保留，不删不改 |
| 不属于分支 | tag、GitLab pipeline 记录、归档目录 | 不按分支清理；tag 按 tag 规则另行处理 |

**删前四查**（缺一项不得删）：

1. **归属**：确认是本人/本任务创建（分支名、提交作者、创建记录或项目上下文；不确定就问）；
2. **落地**：最终提交/新分支已 push，或 tag 已打并指向正确 commit，CI 已成功；
3. **无独有内容**：`git log <目标分支>..<待删分支>` 为空，或其中的提交已经 rebase/cherry-pick/压缩进新提交（可用 `git cherry` / `git range-diff` / patch-id 核对）；
4. **未占用**：不是当前 checkout 分支，没有关联未合流 worktree，工作区无未提交改动。

### 2.3 执行删除

本地（已在用户确认后）：

```bash
git branch -d <branch>     # 优先；仅已合并分支可删
git branch -D <branch>     # 确认独有提交已被新 tip 取代时使用
```

远程（只删自己创建且已确认的分支，禁止 force push）：

```bash
git push origin --delete <branch>
```

- 远端删除前先 `git ls-remote --heads origin` 确认目标分支存在且不是 `main`/`release/*`/`rc`/他人的共享分支；
- 不使用 `git push --force` / `--force-with-lease` 改写历史；若 hook 拦截，说明原因并交用户本人确认；
- **force push 被拦的处理（硬规则）**：不得把“远端分支仍是旧提交”的状态留到下一次；当场向用户给出精确命令，或经用户确认后删除旧远端分支（`git push origin --delete <branch>`）再重新推送新提交；并在报告/文档记录最终引用；
- **清理后复查**：本地只保留当前交付分支 + `main`/`master`/`develop`/受保护分支；自己创建的旧分支/临时分支不得残留；远端同样逐项核对并列出保留清单；
- 清理 `worktree`：`$LOSSKILL_HOME/scripts/worktree.sh list --project-root <项目根>`，已合流的用 `worktree.sh cleanup --project-root <项目根> [--dry-run]` 或 `worktree.sh remove <T>`；删除 worktree 后再删对应 `wt/*` 分支；
- 多仓库各自盘点（如 `flash-agv`、`flash-agv-parameters`、`iobox`），不要把 A 仓库的分支操作套到 B 仓库；
- 删除后复查 `git branch -a`、`git ls-remote --heads origin`、`git status -sb`。

## 3. 清理一次工作产生的临时文件和脚本

### 3.1 范围

- 默认临时目录：`D:\Temp`（WSL `/mnt/d/Temp`）；先列出本任务相关文件/目录，按时间、名称、内容归属确认；
- 也检查仓库内/文档根目录是否误放了临时产物（未跟踪的 `.patch`、日志、CSV、导出 JSON、临时脚本等）；已在 git 跟踪的源码/测试/配置**不算**临时文件；
- 不清理：`docs/` 与 `materials/` 的正式文档/材料、`.git`、凭据文件、用户个人文件、未明确归属的目录、系统/工具目录。

### 3.2 分类

| 类别 | 例子 | 处理 |
|---|---|---|
| 一次性产物 → 删除 | 编译/构建目录、下载的 deb/包、解包目录、临时镜像（如 `/tmp/jzlocal` 类临时目录）、日志/CSV/bag 抽取、测试临时输出、一次性探针/转换脚本、失败实验的临时分支/文件 | 删除；路径精确列出，禁止宽泛通配符/误删上级目录 |
| 通用可复用脚本 → 保留并归档 | 通用检查/解析/构建/测试脚本、可复用的自动化工具（如 `verify_*`、`*_selftest`、转换器、测试客户端） | 移入项目对应正式目录（如仓库 `scripts/`/`tools/`、`docs/scripts/`、`docs/dev-tool/scripts/` 等，按项目约定），补一行用途/用法说明（现有 README/脚本头注释），登记到 `WORKLOG`/报告；确认入库方式（提交或本地登记）后删除 `D:\Temp` 副本 |
| 有证据价值 → 留档 | 任务自己的测试日志/结果摘要、CI 证据、报告引用的原始数据摘要、录屏/视频/截图、留痕卡 | 保留在 `docs/reports/`、`achievements/<任务>/media/` 或任务指定归档位置；大文件/原始数据可只保留路径说明，不重复入库；**`achievements/` 档案与媒体证据不得当作临时文件删除** |
| 不确定 → 列出问用户 | 不认识的脚本/数据、可能被他人引用、需要跨任务复用的文件 | 暂不删，列路径+大小+用途猜测+建议动作，等用户确认 |

### 3.3 执行注意

- 删除前先 `ls -la` / 列清单，确认目标不是符号链接指向外部重要目录；
- 单次只删明确路径；不用 `rm -rf *`、不用相对路径猜测；
- 保留的通用脚本不要与新工具重复造轮子；先 `rg` 项目已有脚本/README；归档后清理临时副本，避免两份漂移；
- 清理后检查：`git status` 干净/只剩预期改动；`D:\Temp` 中本任务文件已清除或已列明保留原因；报告/文档引用的路径仍有效；`check-docs` / `validate.sh` 无新增错误；
- 操作记入当次 `WORKLOG`/收尾报告：已删分支（本地/远程+commit）、保留分支、已删临时路径、归档脚本新路径与用途、待用户确认项。

## 4. 输出格式（收尾必须返回）

```markdown
## 清理结果（<日期>）

### 分支
- 已删本地：`<branch>`（旧 tip `<sha>`，已被 `<tag/main>` 覆盖）
- 已删远程：`origin/<branch>`（确认：本人创建 / 已合入或已 tag）
- 保留：`<branch>`（原因）
- 未确认/待用户决定：`<branch>`（原因）

### 临时文件 / 脚本
- 已删：`<绝对路径>`（内容/大小；确认非共享）
- 已归档：`D:/Temp/<x>` → `<项目仓库>/scripts/<x>`（用途/用法）
- 保留证据：`<路径>`（归属/原因）
- 未确认：`<路径>`（原因）

### 复查
- 各仓库 `git status -sb` / 远端分支列表
- `worktree.sh list`（如适用）
- `check-docs` / `validate.sh` 结果（如适用）
```

## 5. 授权与记录

- 本地删除自己创建的分支/临时文件属常规收尾，按用户确认执行；
- 删除远端分支属 A2，只在用户明确确认且只删自己创建的分支时执行，记 `AUTHORIZATIONS`/`WORKLOG`；
- tag 移动/删除、force push、删除他人分支/仓库：A3，停止并交用户本人；
- 所有清理动作保留可追溯信息（旧 tip sha、目标分支/tag、删除时间、执行范围），不要静默删除。
