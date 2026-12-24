# CLAUDE.md

@AGENTS.md

## Claude Code 专属

- 项目文档根目录：{{DOC_ROOT}}
- 文档树契约：`{{DOC_ROOT}}/DOCS_CONTRACT.md`（未登记路径禁止创建）
- 项目大脑：`{{DOC_ROOT}}/PROJECT_BRAIN.md`（开工第 0 步先读）
- 授权台账：`{{DOC_ROOT}}/AUTHORIZATIONS.md`（A1w 记 WORKLOG、A1c/A2 记台账，A3 问用户）
- 工作日志：`{{DOC_ROOT}}/WORKLOG.md`（交付后追加 `LOG-*`）
- 记录根：文档根（默认）
- 决策：`{{DOC_ROOT}}/05-decisions.md` 顶部「决策总览」表 + 下方 D-xxx 详情。
- 游戏设计：涉及玩法/关卡/数值/体验时，先加载 `game-design` 路由 Skill。
- 批次内自检：并行任务逐个返回时 g2 可短暂为红；每个任务返回后立即同步总览；派发下一批前 g2 必须 0 ERROR。
- G3 评审期间冻结被评审文件：Doc/Dev 不并发修改；设计/文档改动等评审结束或单独提交。
- 提交前同步：每次 commit 前更新任务总览/STATUS/相关文档，并由独立 Dev Agent 增量生成项目类数据流图（如 Archify architecture）；该 Agent 只写文档 assets、不改主线代码；过期图示删除。
- 项目 L2：`{{L2_PATH}}`
- 单分支开发：直接在 `main` 提交，不新建 feature 分支。
- 未经用户确认，不执行迁移、部署、清库等不可逆命令。
