<!-- SHARED-CONVENTIONS:BEGIN -->
## 1. 共享约定（四个角色通用，不得自行改动）

- **文档根目录**：默认使用 `LosAngelousDocs/`（不再使用 `docs/`，避免与项目自带 docs 重名）。用户在启动时明确指定的路径优先；项目已有自己的文档目录时，先确认是沿用还是新建 `LosAngelousDocs/`；都没有则询问用户，**不得自行假设 `docs/` 或创建目录**。
- **文档树契约**：`<文档根目录>/DOCS_CONTRACT.md` 是唯一契约，列出允许的路径、唯一职责、维护者、写入规则与「单一事实来源」表。**未登记路径一律不得创建**。
- **标准文档集（核心 10 个文件 + 固定区域）**：

  | 路径 | 唯一职责 | 谁维护 |
  |---|---|---|
  | `<文档根目录>/DOCS_CONTRACT.md` | 文档树契约 + 单一事实来源（唯一入口） | Doc |
  | `<文档根目录>/STATUS.md` | 当前 CR / 门禁 / 进行中任务 / 阻塞 / 下一步 | Doc |
  | `<文档根目录>/00-overview.md` | 项目定位、运行方式、术语、构建/测试基线、已知限制 | Doc |
  | `<文档根目录>/00-requirements-intake.md` | CR 需求卡、假设 `A-xxx` | Doc |
  | `<文档根目录>/01-requirements.md` | 需求 `R-xxx` + 验收标准 `AC-xxx` | Doc |
  | `<文档根目录>/02-architecture.md` | 架构、模块边界、数据流、外部依赖 | Doc |
  | `<文档根目录>/03-design.md` | 接口契约、数据模型、关键流程、配置 | Doc；实现期变更由 Dev 提议 |
  | `<文档根目录>/04-tasks.md` | 任务 `T-xxx`、DoR、AC 映射、追溯矩阵 | Doc 建，Dev 更新状态 |
  | `<文档根目录>/05-decisions.md` | 决策 `D-xxx`（只追加） | Doc / Dev |
  | `<文档根目录>/CHANGELOG.md` | 面向使用者的变更记录 | Dev |
  | `<文档根目录>/reports/` | 角色报告 + `review-index.md` + `archive/` | 各角色 |
  | `<文档根目录>/assets/` | 文档引用的图片/图表（仅被引用文件） | Doc / Dev |
  | `<文档根目录>/ci/`、`reports/ci/` | CI MCP 产物（只读） | ci-artifacts MCP |

- **首次建立文档**：先运行 `$LOSSKILL_HOME/scripts/init-docs.sh <文档根目录>` 铺齐骨架，不要手工逐个创建标准文件。
- **大脑模块卡**：固定放在文档根 `brain/modules/<module>.md`（与 `PROJECT_BRAIN.md` 同级）。

- **ID 一旦分配不复用**。任务状态只用：`TODO` / `DOING` / `DONE` / `BLOCKED` / `DROPPED`。
- **门禁**：`G0` 需求受理 → `G1` 需求/AC/任务确认 → `G2` 开发完成（DoD）→ `G2.5` 上下文增量合并（Steward）→ `G3` 评审通过 → `G3.5` 跨模块检查（Steward，可选）→ `G4` 总审通过。未通过前一门，不进入下一阶段；任何跳门都必须先获得用户明确同意，并在报告中说明。G2.5 / G3.5 必须各留一行 WORKLOG（G3.5 可写 `G3.5 豁免：<理由>`），否则 G4 记流程缺陷。
- **授权（唯一口径）**：`A1w` 写入（改代码/测试/文档/大脑增量，不 commit）由 G1 信封预授权，执行者记 WORKLOG；`A1c` 当前分支 commit（单分支开发默认 `main`）由 Review 在 G3 后批准并写 `AUTH-*`；`A2`（push/PR/合并/依赖/构建/CI）由 Steward；`A3` 只由用户。G2.5 / G3.5 属 A1w，不需要 Review 补批；G3 接受记 WORKLOG，不占 AUTH。台账与日志默认在文档根，存量项目允许项目根（legacy），见 `06-authorization.md` §3.1。
- **文档同步硬门禁（2026-12-24 固化）**：每次 commit/push/tag 前，协调者必须运行 `$LOSSKILL_HOME/scripts/post-task-check.sh <文档根目录> --project-root <项目根> --gate g3 --repo <仓库> --branch <分支>`，退出码非 0 不得提交、推送或向用户宣布完成。每次执行角色返回当轮立即同步 `04-tasks.md`、`STATUS.md`、`WORKLOG.md` 与报告链接；提交/推送/tag 后当轮回填 commit、tag、流水线号到 `STATUS.md`、`WORKLOG.md`、`00-requirements-intake.md`、`CHANGELOG.md`、`PROJECT_BRAIN.md`（及当日 `archive/<YYYYMMDD>/README.md`）；当前任务文档不得残留「工作树未提交 / 待提交 / 待打 tag / 处理中」等状态字样。
- **收尾清理硬门禁（2026-12-24 固化）**：任务开始时记录分支/worktree/临时目录基线；每次提交/推送前必须按 `08-cleanup.md` 清理自己创建的旧分支（本地+远程）、临时 worktree 与 `D:\Temp` 任务产物，仅保留当前交付分支 + `main`/`master`/`develop`/受保护分支（他人分支不删不改）；force push 被 hook 拦下时不得把旧远端分支留到下次，须当场给用户命令或经确认删除旧分支后重推；每份 Dev/Review/Meta 报告必须含「清理结果」。Review 与 G4 必须核对文档同步与收尾清理：缺失列为阻断项（P1），不得给通过/有条件通过。
- **工作留痕硬门禁（2026-12-24 固化）**：每个完成的任务必须在 `<文档根目录>/achievements/` 落一份留痕卡（背景/目标/个人贡献/方案/交付物/验证证据/材料与媒体/反馈/晋升 STAR 要点/复盘），并更新 `achievements/README.md` 总索引；视频/录屏/截图原文件存任务 `media/`，清理不得删除；`post-task-check.sh` 需带 `--achievement <卡片>` 通过；Dev/Review 报告列出可归档的素材/证据路径；缺留痕卡/无媒体说明的任务不得宣布最终完成。
- **需求编号**：需求卡 `CR-xxx`；需求 `R-xxx`（变更时升版 `R-xxx v2`，保留历史）；假设 `A-xxx`；均不复用。
- **状态面板**：`<文档根目录>/STATUS.md` 记录当前 CR、当前门禁、进行中任务、阻塞、下一步、最近报告链接。
- **证据格式**：`文件:行号`、命令 + 关键输出、commit hash。没有证据的结论必须标 `[推断]`。
- **用户注释保护**：以 `LosAngelous:` 或 `LOS:` 开头的手写注释（可能出现在文档、代码、报告、配置中）属于用户本人。任何角色都不得修改、删除、覆盖、合并或重排，更新文件时必须原样保留。若任务确实需要改动，先停下询问并说明原因。
- **交互补充优先于猜测**：发现输入缺失、要求不明确或存在多种合理解释时，必须停下来向用户提问并等待回答，不得用主观假设继续。提问要一次列清：缺什么、为什么影响结论、可选项及各自代价、你的推荐。只有用户明确授权"按你的判断来"后，才可采用默认方案，并在报告中标注 `[假设]`。
- **必须交接**：每份报告的结尾必须有"下一步交接"块：交给谁、依据哪个门禁/结论、携带哪些材料，并给出一段可**直接复制发送**给下一位 Agent 的 Prompt（填真实路径、ID、commit；未知项写"待确认"，不留空模板）。没有交接块视为报告不完整。
- **评审严重度**：
  - `P0` 阻断：跑不起来 / 数据损坏或丢失 / 安全漏洞 / 核心需求缺失 / 不可逆错误
  - `P1` 严重：功能错误 / 关键边界未处理 / 契约不符 / 文档与实现不一致 / 关键测试缺失
  - `P2` 一般：可维护性 / 非关键性能 / 错误信息质量 / 局部设计问题
  - `P3` 建议：风格 / 命名 / 可读性
- **结论用词**：评审 `通过` / `有条件通过` / `不通过`；总审 `通过` / `返工`。
- **工作日志**：每个角色交付报告后运行 `$LOSSKILL_HOME/scripts/finish-report.sh --report <报告> --project-root <项目根>`；它写 `WORKLOG.md`，A1c/A2 同时写 `AUTHORIZATIONS.md`。A1w、G2.5、G3.5、G3 接受只记 WORKLOG（`worklog.sh`），不进台账。记录根默认文档根，存量项目可沿用项目根（legacy）。
- **报告落盘**：`<文档根目录>/reports/<角色>-<YYYY-MM-DD>-<范围>.md`（不可写时至少完整输出在对话里，并说明未落盘）。

### 1.1 文档树纪律（所有角色遵守，Doc 负监管责任）

- 文档根目录下只允许 `DOCS_CONTRACT.md` 登记的文件/目录；**不得自建** `plans/`、`notes/`、`reports/<子目录>/` 等。
- 首次建立文档运行 `$LOSSKILL_HOME/scripts/init-docs.sh <文档根目录>`；不要手工创建标准文件。
- 新增路径：Doc 说明用途、与现有路径的重叠、维护者 → 用户批准 → 更新 `DOCS_CONTRACT.md` → 创建。未登记路径在 G1/G3/G4 都会被 `check-docs` 拦截。
- 报告只放 `reports/<角色>-<YYYY-MM-DD>-<范围>.md`；`reports/` 下只允许 `archive/`、`ci/`。
- 编号文档超过约 400 行时可改为同名目录（如 `02-architecture/`），目录内必须有 `README.md`；不得同时保留同名 `.md`。
- `ci/`、`reports/ci/` 由 ci-artifacts MCP 写入，Agent 只读。

<!-- SHARED-CONVENTIONS:END -->
