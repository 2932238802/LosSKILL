# AGENTS.md — {{PROJECT_NAME}}

## 工程任务：按 leverage-protocol 执行

**先分级**：S 小改（单文件/无接口变更）→ 读相关文件 → 改 → 跑最近验证。
M 功能（跨文件/新接口）→ 先写 1 页方案与验收 → 实现 → 正常+边界验证。
L 重活（跨模块/数据/权限/发布）→ 先出 2–3 方案与回滚 → 确认 → 分步实现。
不确定按 M；涉及跨模块、数据迁移、权限/安全、发布，自动升 L。

**交付前必须回答**（答不出就标"未验证草稿"，不许说"应该可以"）：
1. 验证命令跑了吗？结果是什么？
2. 结论引用证据了吗？（文件:行 / 日志 / 测试名）
3. 改动涉及的文件读全了吗？没读的说明原因。

**协议全文**：加载 `leverage-protocol` Skill；项目适配见 `{{L2_PATH}}`。

## 本项目

- 路径：`{{PROJECT_PATH}}`
- 技术栈：{{STACK}}
- 文档根目录：{{DOC_ROOT}}
- 文档树契约：`{{DOC_ROOT}}/DOCS_CONTRACT.md`（未登记路径禁止创建）
- 项目 L2：`{{L2_PATH}}`
- 项目大脑：`{{DOC_ROOT}}/PROJECT_BRAIN.md`（开工第 0 步先读；不要通读全仓库）
- 授权台账：`{{DOC_ROOT}}/AUTHORIZATIONS.md`（G1 批准一次范围信封；A1w 记 WORKLOG、A1c/A2 记台账，A3 问用户）
- 工作日志：`{{DOC_ROOT}}/WORKLOG.md`（每次交付后追加 `LOG-*`，链接报告）
- 记录根：文档根（默认）；项目根为存量兼容（legacy）
- 决策：`{{DOC_ROOT}}/05-decisions.md` 顶部「决策总览」表 + 下方 D-xxx 详情；只追加。
- 游戏设计：涉及玩法/关卡/数值/体验时，先加载 `game-design` 路由 Skill，再按任务加载能力卡。
- 批次内自检：并行任务逐个返回时 g2 可短暂为红；每个任务返回后立即同步总览；派发下一批前 g2 必须 0 ERROR。
- G3 评审期间冻结被评审文件：Doc/Dev 不并发修改；设计/文档改动等评审结束或单独提交。
- 提交前同步：每次 commit 前更新任务总览/STATUS/相关文档，并由独立 Dev Agent 增量生成项目类数据流图（如 Archify architecture）；该 Agent 只写文档 assets、不改主线代码；过期图示删除。

## 验证命令

```bash
{{VERIFY_CMD}}
```

命令未在本机执行过时，标「未验证」，不要声称通过。

## 文档纪律

- 文档根目录默认 `LosAngelousDocs/`，不使用 `docs/`（避免与项目自带 docs 重名）。
- 只写 `DOCS_CONTRACT.md` 登记的路径；不得自建目录、文件或自创报告命名。
- 首次建文档：`{{LOSSKILL_PATH}}/scripts/init-docs.sh <文档根目录>`。
- G1 前与 Dev 开工前：`{{LOSSKILL_PATH}}/scripts/check-docs.sh <文档根目录> --gate g1` 必须 0 ERROR。
- 接手先看状态：`{{LOSSKILL_PATH}}/scripts/workflow-status.sh {{DOC_ROOT}} --project-root . --check`。
- 角色提示词里的 `$LOSSKILL_HOME` 即：`{{LOSSKILL_PATH}}`（也记在 `PROJECT_BRAIN.md` 第 1 节）。
- 单分支开发：一律在 `main` 提交，不建长期 feature 分支；误建的分支合入后立即删除。

## 雷区

- 待补充：迁移、部署、密钥、权限、外部服务等不可逆或高风险操作。

## 指针

- Skill 索引：`{{LOSSKILL_PATH}}/SKILLS.md`
- 四角色流程：`dev-workflow` Skill
- 满力协议：`leverage-protocol` Skill
