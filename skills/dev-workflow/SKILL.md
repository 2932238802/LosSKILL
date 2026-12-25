---
name: dev-workflow
description: |
  四角色开发工作流：G0 需求受理 → G1 需求/AC/任务确认 → G2 开发 → G3 评审 → G4 总审。主会话担任 Doc Agent/协调者，只写文档与状态、不写业务代码；开发、评审、总审分别交给独立 Dev / Review / Meta Agent（优先用子代理，避免占用主会话上下文）。用户说“按开发工作流来”“走流程开发”“用四个 Agent”“先出需求卡再开发”，或想并行派任务、压缩门禁往返、让 Agent 跑得更快时使用；任务收尾需要清理自己创建的历史遗留分支与临时文件/脚本、或沉淀工作留痕/成果档案（转正、晋升、述职素材）时也可使用；接手新任务需要收齐材料、做需求描述与缺口检查、补充不完整提示词时也可使用。不用于纯问答、一次性脚本、没有文档根目录的临时改动。
---

# 四角色开发工作流

主会话担任 **Doc Agent 与协调者**。开发、评审、总审必须交给独立角色；主会话不写业务代码、不做评审、不做最终验收。

本 skill 自带四份完整角色提示词：

| 文件 | 角色 | 使用时机 |
| --- | --- | --- |
| `references/01-doc-agent.md` | Doc Agent | 需求受理、写 R/AC/T、文档审计 |
| `references/02-dev-agent.md` | Dev Agent | G1 确认后实现任务、处理评审返工 |
| `references/03-review-agent.md` | Review Agent | G2 自检完成后独立评审（G3） |
| `references/04-meta-review-agent.md` | Meta Review Agent | G3 通过后全链路总审 + UAT（G4）；兼 Steward 模式维护大脑 |
| `references/05-context-protocol.md` | 上下文协议 | 所有角色开工第 0 步；大脑 / 增量 / 阅读预算 / 会话复用 |
| `references/06-authorization.md` | 授权协议 | 范围信封 / A1w / A1c / A2 / A3 / 台账 / G3 接受 |
| `references/07-speed.md` | 提速协议 | 并行派发 / 门禁合流 / 预热 / 模型分层 / 状态脚本 |
| `references/08-cleanup.md` | 清理技能 | 提交/推送前必做：清理自己创建的历史分支（本地/远程）与临时文件/脚本，保留可复用脚本与证据媒体并留档 |
| `references/09-requirement-brief.md` | 需求描述技能 | 接手新任务：建任务资料目录、资料完备度检查、有约束补充不完整提示词；通过后才交 Doc 生成开发文档 |
| `references/10-work-record.md` | 工作留痕技能 | 每个完成的任务：建/更新 `achievements/` 留痕卡与总索引，保存材料、产出、证据、视频/截图与晋升 STAR 要点 |

`references/00-workflow-readme.md` 是四个角色的总说明与使用建议。

如果当前环境支持自定义子代理（如 Claude Code 的 `~/.claude/agents/`），把四份角色文件分别注册为 `doc-agent` / `dev-agent` / `review-agent` / `meta-review-agent`，由主会话调度；否则把对应文件全文发给一个全新会话，作为该角色的系统提示词。

## 0. 共享大脑（先读这个）

文档根应有一个 `PROJECT_BRAIN.md`（存量项目在项目根也可），保存架构地图、模块边界、不变量、契约、验证命令、热点、测试地图、决策索引与最近变更。

- 所有角色**开工第 0 步读它**，再读任务相关文档与改动面代码，不通读全仓库。
- 每份报告必须有「上下文增量」；Steward 在 G2.5 合并回大脑。
- 新项目用 `$LOSSKILL_HOME/scripts/bootstrap-project.sh` 生成；协议细节见 `references/05-context-protocol.md`。
- `LOSSKILL_HOME` 指向 LosSKILL 仓库根目录，记录在 `PROJECT_BRAIN.md` 第 1 节（bootstrap 会自动写入）。所有脚本命令统一写成 `$LOSSKILL_HOME/scripts/...`；`LOSSKILL_HOME` 缺失时先问用户，**不得假设当前项目下有 `scripts/`**。

## 0.6 授权（委托信封）

用户只在 G1 批准一次「范围信封」（允许路径、命令、提交上限、到期、禁止项），写进 `<记录根>/AUTHORIZATIONS.md`（默认文档根；存量项目可用项目根）。日常动作按级别执行并记账：

| 级别 | 例子 | 批准人 | 记账 |
|---|---|---|---|
| A0 | 读代码、跑测试、lint、build | Agent 自主 | WORKLOG（可选） |
| **A1w 写入** | 改代码、测试、文档、大脑增量（不 commit） | 用户（G1 信封预授权） | WORKLOG |
| **A1c 提交** | 当前分支 commit（单分支开发默认 `main`） | **Review**（G3 通过后） | AUTHORIZATIONS |
| A2 | push、PR、合并 main、依赖、构建/CI 配置 | Steward/Meta（信封可委托 Review 批低风险） | AUTHORIZATIONS |
| A3 | 生产部署、删库、force push、密钥/权限 | 用户本人，永不委托 | AUTHORIZATIONS |

- **A1w 不需要 Review 补批**：它由 G1 信封授权，Review 只在 G3 检查越界。**A1c 才是 Review 批准的**。
- **G2.5 / G3.5 属 A1w**：Steward 写大脑/文档增量，各留一行 WORKLOG，不需要 Review 批。
- Review **不能**批准自己的 G3 结论；G3 接受由 Steward 或用户记 WORKLOG，不占 AUTH。
- 越出信封一律停下问用户；过期/超提交上限自动失效。
- Agent 不能替代 Claude Code 的权限弹窗；宿主权限仍由 harness 控制。
- 细节见 `references/06-authorization.md`。

## 0.7 工作日志

每个角色交付报告后，填好报告头部的 `report-meta`，运行 `$LOSSKILL_HOME/scripts/finish-report.sh --report <报告> --project-root <项目根>`：它写 `WORKLOG.md`，A1c/A2 时同时写 `AUTHORIZATIONS.md`，并回填 `LOG-ID`。A1w、G2.5、G3.5、G3 接受只记 WORKLOG。Steward 在 G4 审计两本账。

记录根默认文档根（`bootstrap-project.sh` 与 `templates/project/` 都按此生成）；存量项目若把 `WORKLOG.md` / `AUTHORIZATIONS.md` 放在项目根，也可接受，只要在 `STATUS.md` 写 `记录根：项目根（legacy）`。它是跨角色、跨 CR 的历史索引，不是 STATUS 或大脑的替代品。细节见 `references/05-context-protocol.md` 与 `references/06-authorization.md`。

## 0.8 文档树契约（G1 的硬前提）

`<文档根目录>/DOCS_CONTRACT.md` 是文档根目录的**唯一契约**：列出允许的文件/目录、唯一职责、维护者、写入规则，以及「单一事实来源」表。未登记的路径一律视为流程违规。

- **首次建立文档**：`$LOSSKILL_HOME/scripts/init-docs.sh <文档根目录>`，一次性铺齐 `DOCS_CONTRACT.md`、`STATUS.md`、`00`–`05`、`CHANGELOG.md`、`reports/review-index.md`、`reports/archive/`、`assets/`。
- **开工第 0 步**：读 `PROJECT_BRAIN.md` 后读 `DOCS_CONTRACT.md`，再读任务文档。
- **不得新建未登记的文件/目录**。确需新增时，由 Doc 说明用途、与现有路径的重叠、维护者，经用户批准后更新契约，再创建。
- **报告命名固定**：`reports/<角色>-<YYYY-MM-DD>-<范围>.md`；只允许 `archive/`、`ci/` 两个子目录。
- **CI 区域只读**：`ci/` 与 `reports/ci/` 由 ci-artifacts MCP 写入，Agent 只读。
- **G1 出口三件套**（缺一不得派发 Dev）：
  1. 用户明确确认 CR/R/AC/T；
  2. `$LOSSKILL_HOME/scripts/check-docs.sh <文档根目录> --gate g1` 退出码 0（0 ERROR）；
  3. `STATUS.md` 写 `G1 已确认：是`。

## 1. 开工

1. 确认 **文档根目录**。默认 `LosAngelousDocs/`；不得使用 `docs/`（易与项目自带 docs 重名）。项目已有自己的文档目录时，先确认沿用还是新建 `LosAngelousDocs/`；新建时运行 `$LOSSKILL_HOME/scripts/init-docs.sh <文档根目录>`。
2. 收集 **项目现状** 与 **本次需求**；缺什么问什么，不猜。
3. 新需求 / 变更先做 **G0**：产出 `CR-xxx` 需求卡（问题、价值、成功指标、NFR、选项与代价），由用户选择做 / 拆小 / spike / 缓 / 不做。
4. G0 通过后写 R/AC/T、影响分析与追溯矩阵，发 **G1 摘要**，等用户明确确认。

## 2. 门禁与交接

```
G0 需求受理（Doc + 用户）
 → G1 需求/AC/任务确认（Doc + Steward 影响预判）
 → G2 开发完成（Dev Agent）
 → G2.5 上下文增量合并（Steward，轻量）
 → G3 评审通过（Review Agent）
 → G3.5 跨模块检查（Steward，可选）
 → G4 总审通过（Steward/Meta + 用户，风险触发）
```

- **G1 未确认，不得启动 Dev**。
- **G1 出口硬检查**：用户确认 + `check-docs --gate g1` 0 ERROR + `STATUS.md` 的 `G1 已确认：是`，三者缺一不得派发。
- **G2/G3/G4 同样是机器检查**：`$LOSSKILL_HOME/scripts/check-docs.sh <文档根目录> --gate g2|g3|g4`，角色交付前必须 0 ERROR（g2 验 dev 报告与 AC 映射；g3 验 review 报告、结论与 review-index；g4 验 meta 报告或「G4 豁免」）。
- **G2 未完成，不得启动 Review**；G2.5 只合并增量，不替代评审。
- **G3 未通过，不得启动 Meta**。
- 跳门必须由用户明确授权，并写进 `STATUS.md` 与报告。
- 角色独立性：Review 不采信 Dev 报告作证据；Meta 不采信 Review 结论作证据。

### 2.1 提交与推送（固定时序）

**谁在什么时候提交只有这一条链，其他写法一律视为流程违规：**

1. **Dev 不 commit**：G2 交付工作区改动 + 变更清单 + 报告（commit 列写「工作区未提交」）；写入本身是 **A1w**，由 G1 信封授权并记 WORKLOG。
2. **Review 审工作区**：用 `git diff` 评审；G3 结论给出后，**仅在通过 / 有条件通过时**批准 **A1c**（commit 授权）并写 `AUTH-*`。A1w 不需要 Review 补批。
3. **主会话执行 commit**：核对 A1c 条目、与用户确认提交信息后，由主会话执行 `git add` / `git commit`；主会话不改业务代码。并行组在各自 worktree 内提交，再 `git -C <主工作区> cherry-pick` 回主分支，一个 T 一个 commit；合流后 `worktree.sh remove <T>`。提交后用 `finish-report.sh --backfill --auth <AUTH-ID> --commit <hash>` 回填台账，并把 hash 写进报告、`STATUS.md` 与版本表。
4. **G3 接受**：由 Steward 或用户记 WORKLOG（`gate=G3`，`status=接受`），不是 AUTH 条目。
5. **push 属 A2**：由 Steward 批准并记账；用户明确要求才推送，默认 `origin/main`。

- **例外（用户明确要求 Dev 自行提交）**：Dev 可在 G2 提交，但 A1c 必须由 Steward 记账（Review 此时尚未评审，不得自证）；G3 的评审对象即该 commit。
- **一个需求一个 commit**：不同 CR 的代码、文档、报告不混在同一个提交里；跨 CR 的同一文件用 hunk 级暂存。
- **新任务开工前先检查工作区**：`git status` 有未提交改动时，先结束上一个需求的提交，再开始新需求；不得把上一个需求的改动带进新任务。
- **提交信息与用户交互式确认**：先给出一条建议信息（`[feat]` / `[fix]` / `[docs]` + 一句话），请用户补充或修改，确认后再执行 `git commit`。
- **G4 复验基线**：以提交后的 HEAD 为准；若提交发生在总审期间，在报告中说明。
- 未经用户确认的提交信息或推送目标，不得自行决定。

### 2.1.1 提交/推送前硬门禁：文档同步 + 收尾清理（2026-12-24 固化）

**执行顺序与后果（每一条都是硬规则，不靠用户提醒）：**

1. **收到角色返回当轮立即同步文档**（不得留到下一轮）：`04-tasks.md`、`STATUS.md`、`WORKLOG.md`、对应报告链接；Dev/Review/Meta 报告必须已回填真实命令与结果。
2. **commit/push/tag 前必须运行**：
   ```bash
   bash "$LOSSKILL_HOME/scripts/post-task-check.sh" <文档根目录> \
     --project-root <项目根> --gate g3 \
     --repo <仓库>[=<期望分支>] [--repo ...] \
     --temp <本任务临时目录> [--forbid-remote <旧远端分支>]
   ```
   退出码非 0（有 ERROR）**不得 commit / push / 打 tag / 向用户宣布完成**；`--require-clean` 可用于提交后复核。脚本检查：必需文档存在、当前任务文档无「工作树未提交/待提交/待打 tag/处理中」残留、`check-docs --gate`、当前分支与期望一致、本地无多余任务分支、临时路径已清理、禁止的旧远端分支不存在。
3. **同步内容清单**（每次 commit/push/tag 后当轮回填）：   - `STATUS.md`（任务状态、门禁结论、commit/tag/流水线号、分支清理结果）
   - `04-tasks.md`（任务行、报告链接、状态）
   - `WORKLOG.md`（Dev/Review/提交/推送/CI 行）
   - `00-requirements-intake.md`（CR 状态）
   - `CHANGELOG.md`（用户可见变化）
   - `05-decisions.md`（新增决策 `D-xxx`）
   - `PROJECT_BRAIN.md`（不变量/最近变更/ABI/分支/环境）
   - 当日 `archive/<YYYYMMDD>/README.md`（开发文档索引状态）
   - `achievements/<任务>/README.md`（工作留痕卡）与 `achievements/README.md`（总索引）
   - 报告里的 commit 字段（`finish-report.sh --backfill` 或报告章节）
4. **分支/临时文件清理硬门禁**（按 `references/08-cleanup.md`）：
   - 任务开始时记录分支/worktree/`D:\Temp` 基线；
   - 提交/推送前清理自己创建的旧分支（备份/临时/同功能旧分支，本地+远程）、临时 worktree、任务临时目录；**本地只保留当前交付分支 + `main`/`master`/`develop`/受保护分支；远端保留每个已交付/待评审分支（已推送、跑过 CI 的交付分支不得删）**，他人分支不删不改；
   - force push 被 hook 拦下不得把旧远端分支留到下次：当场给用户精确命令，或经用户确认后删旧远端分支再推新提交；
   - 每份 Dev/Review/Meta 报告必须含「清理结果」小节；
   - 旧 tag 删除/移动属 A3，由用户决定。
5. **工作留痕硬门禁**（按 `references/10-work-record.md`）：
   - 每个完成任务都必须新建/更新 `achievements/<任务>/README.md` 留痕卡与 `achievements/README.md` 总索引，保存材料、产出、证据、视频/截图（`media/`）与晋升 STAR 要点；
   - `post-task-check.sh` 须带 `--achievement <卡片>` 并通过；缺少留痕卡/无媒体说明不得宣布最终完成；
   - 清理时不得删除 `achievements/` 与媒体证据；未知信息标 `[待本人补充]`，不编造、不冒领团队贡献。
6. **Review/G4 阻断**：文档未同步、旧分支/临时文件未清理、工作留痕卡缺失、`post-task-check.sh` 未通过，列为阻断项（P1 或项目约定），不得给「通过」或「有条件通过」。

### 2.2 G4 触发规则（按复杂度，避免过度总审）

G4 是成本最高的门禁，按改动风险选择，不默认全量启动：

- **必须启动 G4**：涉及数据模型 / 迁移 / 种子、接口或鉴权 / 权限、新增依赖或构建配置、跨模块或多页面、不可逆操作或发布风险高；或 G3 结论为“有条件通过”、存在 P2。
- **可跳过 G4（需用户同意）**：纯文案 / 样式 / 导航位置 / 文档 / 版本号；不改数据、接口、鉴权；代码改动 ≤ 3 个文件；G3 通过且无 P0/P1。
- **跳过时**：在 `STATUS.md` 记“G4 豁免（用户授权 + 适用规则）”，保留 G3 报告与提交；版本表、归档状态与发布说明仍要回填。
- **拿不准**：默认启动 G4，或先问用户；不得以“节省 token”为由跳过高风险改动。

### 2.3 返工轮次上限

同一 CR 在同一门禁的返工**最多 2 轮**；第 3 轮必须停下，由用户在以下选项中决定：

- 继续（写明为什么前两轮没收敛、本轮改法有何不同）；
- 回到 G1 重定范围或 AC；
- 拆成更小的 CR；
- 暂停或放弃。

补充规则：

- Review「不通过」只把 P0/P1 列为阻断项；P2/P3 不阻断，可给「有条件通过」并转后续任务。
- 每轮返工把上一轮的 finding 编号原样带回，不重写证据链。
- 超过 2 轮仍不收敛，通常是需求/AC 问题，不是 Dev 手速问题：优先回 Doc，而不是继续加压 Dev。

### 2.4 S 快车道（与 AGENTS.md 的 S 小改对齐）

**适用条件（全部满足）**：单文件或 ≤ 3 个文件；不改接口 / 数据模型 / 鉴权 / 依赖 / 构建配置；不新增文档路径；风险低。

**先用脚本判定**：`$LOSSKILL_HOME/scripts/route-change.sh --project-root <项目根>` 输出 S 才走本通道；输出 M/L 或拿不准时按完整流程，不得自行放宽。

**流程**：

```
G0 一行记录（问题 + 范围）→ G1-lite（1 个 CR / R / AC / T，用户确认）
→ Dev 实现并自证（A1w 记 WORKLOG）→ Review 快评（跑构建与相关测试 + 看 diff + 判 AC）
→ Review 记 A1c → 主会话 commit → 用户验收
```

- **保留**：编号、AC、证据格式、`check-docs --gate g1`、A1w/A1c 记账、主会话 commit、G3 接受（可简化为用户验收）。
- **跳过**：G0 的选项讨论（拆小/spike 等）、G2.5、G3.5、G4、Review 的 15 维全量清单。
- **Review 快评**：只跑构建 + 相关测试 + 看 diff + 逐条判 AC；结论仍用「通过 / 有条件通过 / 不通过」。
- **升级触发**：一旦碰到接口、数据、鉴权、依赖、多模块或新增路径，立即停止 S 通道，转完整流程并说明原因。
- **记录**：`STATUS.md` 写 `通道：S`，报告与 WORKLOG 标注「S 通道」。

## 3. 派发开发 / 评审 / 总审

每个执行角色使用独立上下文，简报必须自包含：

```
【项目路径】<绝对路径>
【LOSSKILL_HOME】<LosSKILL 仓库根目录绝对路径；脚本统一用 $LOSSKILL_HOME/scripts/...>
【文档根目录】<绝对路径>
【项目大脑】<PROJECT_BRAIN.md 路径；没有写"缺失">
【本次任务】T-xxx / CR-xxx / R-xxx（版本）
【上一轮反馈】无 / 评审报告路径 + 返工项编号
【授权】用户已确认 G1（或 G2/G3），可直接开工
【文档就绪】check-docs --gate g1 的退出码 + 关键输出（Doc 贴；Dev 必须自己复跑）
【验证环境】<启动命令、端口、临时数据目录、浏览器路径等>
【阅读预算】S ≤ 5 / M ≤ 15 / L 分阶段（超出需说明）
【并行组】PG-x（哪些 T 一起派；文件不相交；单独报告）/ 单任务
【工作区】<worktree 绝对路径 / 主工作区（未隔离）>
【模型】实现=主模型 / 评审=强模型 / 记账=快模型
【报告】<落盘路径>
【上下文包】context-pack.sh <文档根目录> --task T-xxx（可选，有界切片）
```

**优先用脚本生成简报**（省去手工拼接字段；缺项写「待确认」，不编造）：

```bash
$LOSSKILL_HOME/scripts/dispatch.sh <文档根目录> --role dev --task T-xxx --check
$LOSSKILL_HOME/scripts/dispatch.sh <文档根目录> --role review --task T-xxx
$LOSSKILL_HOME/scripts/dispatch.sh <文档根目录> --role dev --task T-xxx --preheat   # G1 前 A0 调研
```

**报告骨架用脚本生成**：`$LOSSKILL_HOME/scripts/new-report.sh <文档根目录> --role dev --task T-xxx`（S 通道加 `--light`）。脚本拒绝覆盖已有报告。

**并行写必须隔离工作区**：同一并行组的每个 T 先用 `$LOSSKILL_HOME/scripts/worktree.sh create T-xxx --project-root <项目根>` 建独立 worktree，把路径填进简报【工作区】；没有 worktree 的写代理降级为串行。合流方式见 `references/07-speed.md` §2.2。

一次派发一个**阶段**；同一阶段内可以把并行组一次派给多个子代理（见 `references/07-speed.md`）。等该组返回并核对报告后，再做合流检查，然后进入下一阶段。返工时把报告路径与编号原样传回，不要重写证据链。同一 CR 内 Dev/Steward 复用同一会话；Review 跨 CR 新建会话。

## 4. 主会话（Doc）只做这些

- 维护文档：需求卡、R/AC/T、设计、影响分析、追溯矩阵、决策、STATUS；维护 `04-tasks.md` 的任务总览表与「当前进行中」标记。
- 每次角色返回后，先同步 `04-tasks.md` 任务总览表与「当前进行中」，再更新 STATUS/派发下一任务；`check-docs` 会校验总览与任务卡一致，未通过不得派发。
- 批次内 g2 可短暂为红；派发下一批前必须 0 ERROR。G3 评审期间冻结被评审文件。
- 提交前同步：更新任务总览/STATUS/相关文档；类数据流图由独立 Dev Agent 增量生成（只写文档 assets，不改主线代码）；过期图示删除。
- 提交前硬门禁（2026-12-24）：运行 `post-task-check.sh`（§2.1.1）并确认文档同步、过期状态字样、分支/临时清理全部通过；commit/push/tag 后当轮回填哈希/流水线号。
- 维护 `DOCS_CONTRACT.md` 的路径登记：新增路径必须先说明用途、重叠与维护者，获用户批准后再创建。
- G1 前运行 `$LOSSKILL_HOME/scripts/check-docs.sh <文档根目录> --gate g1`，把退出码与关键行写进 G1 摘要；非 0 不得派发。
- G3 通过且 Review 已记 A1c 后，按 §2.1 执行本次 commit；提交信息先经用户确认。主会话只做提交，不改业务代码；提交/推送/打 tag 前后按 §2.1.1 的硬门禁执行，并当轮回填 commit/tag/流水线号到全部索引文档。
- 每次接手先跑 `$LOSSKILL_HOME/scripts/workflow-status.sh <文档根目录> --project-root <项目根>`，按输出的门禁与下一步行动，不凭记忆推断阶段。
- 每次派发/收到角色报告后，当轮先同步索引文档再进入下一动作；不得等用户提醒才补 STATUS/04-tasks/CHANGELOG/05-decisions/00-intake/PROJECT_BRAIN/archive README。
- 主会话必须在 commit/push/tag 前运行 `post-task-check.sh`（§2.1.1）；失败项先修复再提交，不得带病推送。
- 派单前用 `dispatch.sh` 生成简报；改动分级用 `route-change.sh`；报告骨架用 `new-report.sh`。三者只读状态或只新建报告，不替代门禁与用户确认。
- 核对执行角色的报告是否包含：变更清单、逐条 AC 证据、命令输出、回归、发布/回滚、偏差、交接块。
- 更新 `STATUS.md` 的当前 CR、门禁、通道/并行组、任务状态、阻塞、下一步、报告链接、记录根、G3 接受。
- 如实转达结论；不替执行角色补充未验证的结论。
- `LosAngelous:` / `LOS:` 用户注释原样保留。

## 5. 主会话禁止

- ❌ 写业务代码、改测试、改配置（交给 Dev）。
- ❌ 做代码评审或给实现打分（交给 Review）。
- ❌ 宣称评审/总审通过（交给 Review / Meta）。
- ❌ 用自己的实现替代子代理，或让子代理“按报告随便修”。
- ❌ 在 G1 未确认时把任务交给 Dev。
- ❌ 在 `check-docs --gate g1` 非 0 或 `STATUS.md` 未写 `G1 已确认：是` 时派发 Dev。
- ❌ 允许任何 Agent 在文档根目录下新建未登记的文件/目录，或自创报告命名。
- ❌ 修改需求/AC 来迁就实现。

## 6. 报告与交接

每份报告（包括主会话的交付报告）结尾必须有：

- 交给谁、依据哪个门禁/结论、携带哪些材料；
- 一段可直接复制发送给下一位 Agent 的 Prompt（真实路径、ID、版本；未知项写“待确认”）；
- 「上下文增量」：触及模块、不变量/契约变化、测试变化、大脑需要更新的节、发现的过期信息。
- 「工作日志」：`LOG-ID`（已用 `$LOSSKILL_HOME/scripts/finish-report.sh` 追加；A1c/A2 的 AUTH 条目同一脚本写入；A1w/G2.5/G3.5/G3 接受只记 WORKLOG）。

报告落盘：`<文档根目录>/reports/<角色>-<YYYY-MM-DD>-<范围>.md`。

## 7. 上下文控制

完整协议见 `references/05-context-protocol.md`，要点：

- **四层记忆**：L1 工作记忆（会话）→ L2 情节记忆（报告/WORKLOG/CR 文档）→ L3 语义记忆（大脑/契约/架构）→ L4 程序记忆（Skill/脚本）；只向上晋升，不向下复制。
- 开工第 0 步读 `PROJECT_BRAIN.md`，只读任务相关模块卡；代码只读改动面 + 调用方 + 测试。
- 需要一份有界切片时跑 `$LOSSKILL_HOME/scripts/context-pack.sh <文档根目录> --task T-xxx`：取大脑前 N 行 + 报告结论/上下文增量 + WORKLOG 最近 5 条 + 信封；超预算只警告。
- 遵守阅读预算（S ≤ 5、M ≤ 15、L 分阶段），超出需在报告中说明。
- 每份报告带「上下文增量」；Steward 在 G2.5 合并回大脑。
- 同一 CR 内 Dev/Steward 复用会话；Review 跨 CR 新建，返工可复用。
- 执行角色只返回摘要与报告路径；大段细节落盘，不塞回主会话。
- 主会话只保留：当前门禁、任务状态、阻塞、下一步、报告路径。
- 不承诺 Prompt Caching：本工作流不配置 `cache_control`，缓存由宿主/网关决定。
- 授权按 `references/06-authorization.md`：A1w 在信封内自动执行并记 WORKLOG；A1c 由 Review；A2 由 Steward；A3 回用户。

## 8. 提速模式

完整协议见 `references/07-speed.md`，主会话记住四条就够：

1. **能并行的条件是文件不相交 + 无依赖 + 独立 worktree**：同一 CR 内可一次派多个 Dev；默认最多 3 个写代理，每个先用 `worktree.sh create` 隔离；只有 Steward 写大脑。
2. **能合流的门禁要合流**：需求清楚时 G0+G1 一次确认；小 diff 把 G2.5 并入 G3；单模块可豁免 G3.5；纯文案/样式/文档可豁免 G4。合流必须写进 `STATUS.md`。
3. **接手先跑状态脚本**：`workflow-status.sh` 告诉你当前门禁、下一步和必跑检查。
4. **模型分层**：机械/记账用快模型，实现用主模型，评审/总审用强模型；判断类任务不降级。

## 9. 清理技能（收尾，提交前必做）

完整协议见 `references/08-cleanup.md`。**自 2026-12-24 起为硬规则：每次 commit/push/tag 前、tag/CI 落定后必须执行，不需要用户提醒**：

1. **历史遗留分支**：按仓库盘点本地/远程分支与 worktree；只清理自己创建的备份/临时/旧 feature 分支；删前确认新 tip 已推送、tag/CI 已落定、无未合入独有提交；**已推送/跑过 CI 的交付分支远端必须保留**（供评审/MR），不得随任务切换删除；**只删自己创建的分支，他人共享分支不删不改**；远端删除不用 force push；force push 被 hook 拦截时当场给用户命令或经确认删旧分支重推，不得遗留旧远端分支。
2. **临时文件与脚本**：清理项目约定临时目录（如 WSL `/mnt/d/Temp`）等本任务产生的构建目录、下载包、日志/CSV、一次性探针/脚本；**通用可复用脚本保留并归档到项目正式 scripts/tools 目录并补用途说明**；有证据价值的日志按报告/归档保留；不确定的先列清单问用户。
3. **强制校验**：提交/推送前运行 `post-task-check.sh`（`--repo`、`--branch`、`--temp`、`--forbid-remote`），零 ERROR 才可提交/推送；报告必须含「清理结果」。
4. **输出**：返回「已删（本地/远程分支与 commit、临时路径）/ 已归档 / 保留 / 待确认」清单，并复查 `git status`、远端分支和 `check-docs`/`validate.sh`。

## 10. 需求描述技能（接手新任务）

完整协议见 `references/09-requirement-brief.md`。用户提出新任务/不完整提示词时先用它接手，再按 §1 进入 G0：

1. **建资料目录**：在项目文档根的 `materials/<主题>/` 建立任务资料目录（README、材料清单与差距表、需求描述、inputs/、notes/），登记来源与可用性；不写凭据明文。
2. **资料完备度检查**：按问题/目标/范围/材料/基线/约束/待决策项逐项标记；缺资料先一次列全问用户，**未通过不得让 Doc Agent 生成开发文档**。
3. **有约束补充提示词**：只基于用户原话与材料补全，逐项标来源；`[待确认]` 独立列出，不改用户原意、不扩范围、不自行拍板；矛盾项交用户裁决。
4. **移交**：完备度通过且用户确认后，把材料目录、需求描述路径和已确认项交 Doc Agent 进入 G0/G1。

## 11. 工作留痕技能（每个任务必做）

完整协议见 `references/10-work-record.md`。**自 2026-12-24 起为硬规则**：每个完成任务都要沉淀到 `<文档根目录>/achievements/`，用于转正、晋升、述职、绩效与复用。

1. **留痕卡**：`achievements/<YYYYMMDD>-<CR/任务号>-<主题>/README.md`，必含背景与问题、目标与量化结果、我的职责与个人贡献（不冒领）、方案与交付物、验证证据、材料与媒体、用户反馈、晋升 STAR 要点、可复用资产、复盘。
2. **材料与媒体**：输入材料链接到 `materials/`；产出链接到 `deliverables/`、`archive/`、`reports/`、commit/tag/CI；视频/录屏/截图/附件原文件放任务 `media/`、`attachments/`，外部链接记录标题+节点 ID+访问日期。清理时不得删除留痕素材。
3. **总索引**：更新 `achievements/README.md`；未知信息标 `[待本人补充]`，不编造、不写凭据/敏感信息。
4. **门禁**：`post-task-check.sh ... --achievement <卡片>` 通过才可提交/推送；Review/G4 核对留痕完整；报告列出可供留痕的素材与证据路径。
