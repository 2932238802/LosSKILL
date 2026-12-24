# Vesta 项目适配

- 最后验证：2026-11-26（`npm run verify` EXIT=0）
- 栈：Node 24 + Express + SQLite（npm workspaces: server/web/shared）+ Vue 3 + Vite
- 入口：`server/src/index.ts`；本地 `npm run dev`（后端 8788 / Vite 5173）
- 文档根目录：`/d/PROJECT/Vesta/LosAngelousDocs`（工作流）；产品口径：`/d/PROJECT/Vesta/docs`
- 项目大脑：`/d/PROJECT/Vesta/PROJECT_BRAIN.md`

## 验证命令

| 改动 | 命令 | 最后验证 |
|---|---|---|
| 默认 / 交付前 | `npm run verify` | 2026-11-26（EXIT=0） |
| 后端 | `npm run typecheck` | 2026-11-26 |
| 前端 | `npm run typecheck && npm run build` | 2026-11-26 |
| 部署脚本 | `bash -n update.sh` + `npm run verify` | 2026-11-26 |
| 页面走查 | `npm run dev` + playwright MCP `http://127.0.0.1:5173` | 每次前端交付 |

> 规则：超过 90 天未复验的命令标"可能过期"；命令改名/删除时必须同步本文件。

## 项目专属信号

| 用户会说 | 实际涉及 |
|---|---|
| 问卷 / 报告 / 评分 / 跳题 | `shared/src/question.ts`、`shared/src/doc.ts`、`web/src/views/Quiz.vue`、`docs/reference/规划自测问卷-设计文档.md` |
| 咨询树 / 写咨询稿 / 金句 / 故事 / 提问 / 大学常识 | `server/src/routes/consult/*`、`web/src/views/admin/*`、`docs/reference/consult-system.md` |
| 分数线 / 抓取 / 院校线 | `server/src/score-lines/*`、`scripts/scoreline-data.ts`、`docs/reference/README.md` 分数线节 |
| 改部署 / update.sh / CI | `.github/workflows/build.yml`、`update.sh`、`docs/reference/07-部署与运维.md` |
| 版本号 / 发版 | 根 `package.json` + `docs/reference/README.md` + `docs/reference/development-history.md` 三处同步 |

## 雷区

- `zxg/` 下 126 份真实咨询稿被 Git 跟踪（6.7 MB），涉及隐私；不得新增提交，处理方式需仓库所有者决定。
- `consult_tree` / `consult_runs` / 用户导入的咨询树不可重置或清空；导入前必须预览 + 备份。
- AI 报告失败不得用模板兜底伪装成功；不得把内部 key / 分数口径暴露给学生。
- 文件 >600 行先拆、>800 行禁止加功能；基线只能下调。
- 本地 AI 网关没有 `deepseek-chat`，用 `deepseek-v4-flash`；不要打印或提交 `.env` / key。
- `update.sh` 回滚只能在可 push 的仓库 `git revert` 后执行；服务器本地 `git reset --hard` 会被 L1 覆盖。
- 工作流文档（`LosAngelousDocs/`）与产品口径（`docs/`）双轨，需求收尾两边都要回填。

## 不要做

- 未经用户确认执行迁移、部署、清库、重启生产服务。
- 把密钥、内网地址、生产数据写进文档或提交。
- 在未跑验证命令的情况下声称"没问题"。
