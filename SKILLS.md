# SKILLS.md — Skill 索引

> 给 AI 的读取说明：先读本文件。按「触发信号」找到对应 Skill，再只加载该 Skill 的 `SKILL.md`；任务跨域时最多再加载 1 个。没有命中任何一行时，不要硬套，直接说明超出本库范围。

本仓库当前收录的技能包：`sandra-sales` 系列（8 个）、`game-design` 系列（8 个）、`dsh-cockpit`、`ai-comment-protection`、`huashu-nuwa`、`dev-workflow`、`rust-atomics-and-locks`、`leverage-protocol`。新增 Skill 先在「十、待归类」登记，再按需移入对应小节。

---

## 一、sandra-sales 系列（《桑德拉销售原则》蒸馏）

适用场景：B2B 大额、关系型销售的机会判断、会谈设计、异议处理、谈钱、签约与复盘。
不适用：书摘/读后感/扮演作者、通用营销与投放、法定招标的逐条应答与合规审查、定价策略与折扣授权。

### 1. 独立能力 Skill（可直接单点触发）

| Skill | 何时用（触发信号） | 产出 | 不用于 | 路径 |
|---|---|---|---|---|
| [`sandra-sales-qualify`](skills/sandra-sales-qualify/SKILL.md) | 纠结某个机会要不要继续跟；客户一直「感兴趣」却不推进；想判断是否该放弃某个客户/项目；怀疑在陪标、套信息、当备胎；不确定见没见到真正决策者 | 痛 / 预算 / 决策三柱状态 + 「继续 / 调整 / 结案」结论 | 已进入法定招标流程的项目；「怎么问出痛」（用 pain-diagnosis） | `skills/sandra-sales-qualify/` |
| [`sandra-sales-pain-diagnosis`](skills/sandra-sales-pain-diagnosis/SKILL.md) | 客户说「先看看」「有兴趣但不推进」；方案发出去没回音；要准备诊断式提问；分不清「需求」和「痛」 | 痛的表现 / 原因 / 影响 + 客户是否亲口承认 | 已给定招标规格的技术应答；谈价格（用 money-talk） | `skills/sandra-sales-pain-diagnosis/` |
| [`sandra-sales-upfront-contract`](skills/sandra-sales-upfront-contract/SKILL.md) | 要见重要客户、要设计会谈议程；客户总临时改议程/改参会人；谈完没有结论 | 五要素（目的/时间/客户议题/我方议题/期待结果）+ 犯规约定 | 法定招标流程内的会议；纯售后回访 | `skills/sandra-sales-upfront-contract/` |
| [`sandra-sales-objections`](skills/sandra-sales-objections/SKILL.md) | 客户提价格、交期、功能、案例等具体异议；问题「话里有话」；怀疑在套信息；要提前处理产品短板 | 自造 / 真实 / 烟幕三类分诊 + 拆引信清单 + 应答动作 | 客户一直不表态（用路由包的 considered-no）；法定招标答疑 | `skills/sandra-sales-objections/` |
| [`sandra-sales-money-talk`](skills/sandra-sales-money-talk/SKILL.md) | 要报价；客户说太贵 / 预算不足；销售自己「一谈钱就心虚」 | 谈预算的时机 + 差距出现时的三句话 + 不自我证明规则 | 定价策略与折扣授权；判断价格异议是否为烟幕（用 objections） | `skills/sandra-sales-money-talk/` |
| [`sandra-sales-review`](skills/sandra-sales-review/SKILL.md) | 要复盘这次拜访；团队复盘会流于形式；想知道某次会谈为什么没推进 | 整体 / 模块 / 情景再现 / 底层四层结论 + 最多 3 条下阶段动作 | 尚未发生的拜访规划（用 upfront-contract）；机会去留（用 qualify） | `skills/sandra-sales-review/` |
| [`sandra-sales-demand-gen`](skills/sandra-sales-demand-gen/SKILL.md) | 线索不够、怎么开发客户；年度目标怎么拆到每周；客户分级、转介绍机制、创收时间审计 | ICP + 分级规则 + 转介绍源 + 创收时间占比 + 行为量日历（标注转化率是实测还是假设） | 存量客户经营（用路由包的 account-growth）；单笔机会判断 | `skills/sandra-sales-demand-gen/` |

### 2. 路由入口与参考包

| Skill | 作用 | 何时用 | 路径 |
|---|---|---|---|
| [`sandra-sales`](skills/sandra-sales/SKILL.md) | 13 张能力卡的路由表 + 全书概览 + 术语表 + 决策速查；覆盖下面 6 张**没有独立 Skill** 的能力卡 | 「桑德拉这套方法怎么用」；命中下表中的主题；需要原文引文与背景 | `skills/sandra-sales/` |

路由包内附带的参考文件（按需加载，不必全读）：

| 文件 | 内容 |
|---|---|
| `references/overview.md` | 全书七层骨架、关键判断规则、成书边界与内部张力 |
| `references/cheatsheet.md` | 决策规则速查（不需要原文依据时） |
| `references/glossary.md` | 术语表 |
| `references/capability-index.md` | 完整意图与关键词索引（路由表未覆盖时先查这里） |
| `references/capabilities/*.md` | 13 张能力卡原文与背景（见下） |

### 3. 13 张能力卡对照

| # | 能力卡 | 主题 | 独立 Skill？ |
|---|---|---|---|
| 1 | `sandra-sales-qualify.md` | 机会甄别与去留 | ✅ `sandra-sales-qualify` |
| 2 | `sandra-sales-pain-diagnosis.md` | 痛诊断 | ✅ `sandra-sales-pain-diagnosis` |
| 3 | `sandra-sales-upfront-contract.md` | 事先约定 | ✅ `sandra-sales-upfront-contract` |
| 4 | `sandra-sales-objections.md` | 反对意见分诊 | ✅ `sandra-sales-objections` |
| 5 | `sandra-sales-money-talk.md` | 谈钱 / 预算 | ✅ `sandra-sales-money-talk` |
| 6 | `sandra-sales-review.md` | 拜访复盘 | ✅ `sandra-sales-review` |
| 7 | `sandra-sales-demand-gen.md` | 客户开发 | ✅ `sandra-sales-demand-gen` |
| 8 | `free-work-gate.md` | 免费工作闸门（免费方案/测试/拆项报价） | ❌ 走路由包 |
| 9 | `considered-no.md` | 含糊即拒绝（「再考虑考虑」「有消息联系你」） | ❌ 走路由包 |
| 10 | `low-threat-dialogue.md` | 低威胁对话（示弱、装傻、第三方故事、柔和挑破） | ❌ 走路由包 |
| 11 | `timing-fit.md` | 时机匹配（方案做多深、月底要不要催单） | ❌ 走路由包 |
| 12 | `pre-sign-reversal.md` | 反悔测试（签约前防反悔、合同发出没动静） | ❌ 走路由包 |
| 13 | `account-growth.md` | 客户经营（复购下滑、份额被蚕食、关系好却压价） | ❌ 走路由包 |

> 第 1–7 张的独立 Skill 是从能力卡「晋级」出来的完整版；路由包里的同名卡保留原文引文与行号，用于溯源。两者同时安装时，**优先用独立 Skill**，路由包只作背景补充。

## 二、game-design 系列（《游戏设计艺术（第2版）》蒸馏）

适用场景：游戏与互动体验设计——体验目标、结构与主题、机制与平衡、原型与迭代、方案评审、叙事与角色、试玩测试，以及动机、界面、团队、商业、社群、伦理六类支撑问题。
不适用：非游戏产品设计、纯引擎/编程实现、买量与 ASO 等增长执行、法律与合同意见。

### 1. 独立能力 Skill（可直接单点触发）

| Skill | 何时用（触发信号） | 产出 | 不用于 | 路径 |
|---|---|---|---|---|
| [`game-design-experience`](skills/game-design-experience/SKILL.md) | 说不清玩家该获得什么感受；玩家说「不好玩」但说不出哪不好；节奏平、前 10 分钟留不住人；想诊断早退 | 一句话体验陈述 + 场景约束 + 特征—表达表 + 兴趣曲线 | 具体数值平衡（用 mechanics）；方案全量评审（用 review）；执行试玩（用 playtest） | `skills/game-design-experience/` |
| [`game-design-tetrad`](skills/game-design-tetrad/SKILL.md) | 拆竞品结构；美术/玩法/技术各做各的；一个功能单看很酷但不知该不该加；主题不统一 | 四元素拆解 + 耦合检查 + 一句话主题 + 取舍清单 | 体验目标与节奏（用 experience）；数值平衡（用 mechanics）；叙事结构（用 narrative） | `skills/game-design-tetrad/` |
| [`game-design-prototype`](skills/game-design-prototype/SKILL.md) | 有想法但不知先做哪块；创意不够；预算或时间砍半要重排；迭代多版仍不收敛 | 问题陈述 + 风险表 + 原型计划 + 每轮判定标准 | 判断方案是否优秀（用 review）；执行试玩（用 playtest）；规则数值（用 mechanics） | `skills/game-design-prototype/` |
| [`game-design-review`](skills/game-design-review/SKILL.md) | 方案能不能立项；老板问砍不砍；修改后要不要重审；需要一份结构化评审清单 | 八项状态表 + 冲突项 + 结论 + 修改清单 | 生成创意（用 prototype）；只调数值（用 mechanics）；执行试玩（用 playtest） | `skills/game-design-review/` |
| [`game-design-mechanics`](skills/game-design-mechanics/SKILL.md) | 玩家总用同一招；选择没意义；奖励通胀；概率、经济、难度要调 | 七项机制地图 + 期望值核算 + 十二类平衡审计 + 调参顺序 | 体验目标（用 experience）；开发排期（用 prototype）；找玩家测试（用 playtest） | `skills/game-design-mechanics/` |
| [`game-design-narrative`](skills/game-design-narrative/SKILL.md) | 剧情和玩法打架；角色只会站桩发任务；玩家不按路线走又不想用空气墙；世界观与分支 | 结构选择表 + 角色功能/关系图 + 间接控制方案 | 对白文笔；整体节奏（用 experience）；规则数值（用 mechanics） | `skills/game-design-narrative/` |
| [`game-design-playtest`](skills/game-design-playtest/SKILL.md) | 验证新手能否学会；问卷全高分但留存低；准备焦点小组；要分析玩家反馈 | 五问测试计划 + 观察表 + 问卷/访谈提纲 + 结论 | 修 Bug（QA）；方案全量评审（用 review）；调数值（用 mechanics） | `skills/game-design-playtest/` |

### 2. 路由入口与参考包

| Skill | 作用 | 何时用 | 路径 |
|---|---|---|---|
| [`game-design`](skills/game-design/SKILL.md) | 13 张能力卡的路由表 + 全书概览 + 术语表 + 决策速查；覆盖下面 6 张**没有独立 Skill** 的能力卡 | 提到书名；问题跨体验/动机/界面/社群/商业/伦理多个域；需要原文引文与背景 | `skills/game-design/` |

路由包内附带的参考文件（按需加载，不必全读）：

| 文件 | 内容 |
|---|---|
| `references/overview.md` | 全书九部分骨架、关键命题、2015 年成书边界 |
| `references/cheatsheet.md` | 13 条决策规则速查（不需要原文依据时） |
| `references/glossary.md` | 术语表与透镜编号说明（OCR 缺失处已标注） |
| `references/capability-index.md` | 完整意图与关键词索引（路由表未覆盖时先查这里） |
| `references/capabilities/*.md` | 13 张能力卡原文与背景（见下） |

### 3. 13 张能力卡对照

| # | 能力卡 | 主题 | 独立 Skill？ |
|---|---|---|---|
| 1 | `game-design-experience.md` | 体验目标、场景与兴趣曲线 | ✅ `game-design-experience` |
| 2 | `game-design-tetrad.md` | 四元素与统一主题 | ✅ `game-design-tetrad` |
| 3 | `game-design-prototype.md` | 创意、原型与迭代 | ✅ `game-design-prototype` |
| 4 | `game-design-review.md` | 八项测试评审 | ✅ `game-design-review` |
| 5 | `game-design-mechanics.md` | 机制设计与平衡 | ✅ `game-design-mechanics` |
| 6 | `game-design-narrative.md` | 故事、世界与角色 | ✅ `game-design-narrative` |
| 7 | `game-design-playtest.md` | 试玩测试设计与执行 | ✅ `game-design-playtest` |
| 8 | `game-design-player.md` | 玩家动机与心流诊断 | ❌ 走路由包 |
| 9 | `game-design-interface.md` | 游戏界面与反馈设计 | ❌ 走路由包 |
| 10 | `game-design-team.md` | 团队协作与设计文档 | ❌ 走路由包 |
| 11 | `game-design-business.md` | 商业模式与推销 | ❌ 走路由包 |
| 12 | `game-design-community.md` | 多人游戏与社群设计 | ❌ 走路由包 |
| 13 | `game-design-ethics.md` | 设计伦理与责任评估 | ❌ 走路由包 |

> 第 1–7 张的独立 Skill 是从能力卡「晋级」出来的完整版；路由包里的同名卡保留原文引文与页码，用于溯源。两者同时安装时，**优先用独立 Skill**，路由包只作背景补充。
> 本系列基于 638 页扫描件 OCR 蒸馏，透镜框内问题大多未被识别；书中案例与经验值不等于实证结论，引用时保留「书中案例」限定。

---

## 三、dsh-cockpit（个人工作流）

适用场景：把开发活交给 Claude Code 执行、看它的执行流与授权请求、维护「任务池 → 确认 → 拆分 → 推送在线文档」的流水线。
不适用：纯写作/查资料/单文件小改（自己做更快）；WorkBuddy 客户端操作教学。

| Skill | 何时用（触发信号） | 产出 | 不用于 | 路径 |
|---|---|---|---|---|
| [`dsh-cockpit`](skills/dsh-cockpit/SKILL.md) | 「把这件事交给 Claude Code」「它为什么卡住了」「要我批什么」「把这任务拆一下」「推到任务表里去」「今天花了多少」 | 四件套派单 + 带回执证据的验收记录（含花费）；任务池条目的拆分与推送 | 纯写作、查资料、单文件小改；WorkBuddy 产品操作教学 | `skills/dsh-cockpit/` |

参考文件（按需加载，一次一份）：

| 文件 | 内容 |
|---|---|
| `references/local-paths.md` | 本机脚本、仪表盘、目录约定、成本实测；要跑命令前读它 |

---
## 四、AI 规则：注释保护（自动保护手动添加的 LOS: 注释）

适用场景：当 AI 处理代码、配置文件或文本时，识别并保护以 `LOS:` 开头的手动注释（你的自定义注释格式）。
不适用：纯非文本内容；与代码/注释无关的任务。

| Skill | 何时用（触发信号） | 产出 | 不用于 | 路径 |
|---|---|---|---|---|
| [`ai-comment-protection`](skills/ai-comment-protection/SKILL.md) | AI 需要修改包含注释的文件；用户要求「不能改我的注释」；修改代码前需要扫描所有注释 | 确认所有 `LOS:` 注释原封不动保留；修改代码时必须保留原有 `LOS:` 注释；必须在回复中记录修改过程中保留的注释内容 | 纯代码逻辑修改（无注释）；纯写作任务 | `skills/ai-comment-protection/` |

---
## 五、huashu-nuwa（女娲造人：人物思维蒸馏）

适用场景：把某个人的思维方式做成可调用的 Skill——先调研他的原话与决策，再提炼心智模型与招式，最后产出独立的 `<人名>-perspective` Skill。
不适用：直接「扮演某名人」聊天；写人物传记 / 书摘 / 读后感；不做调研的一次性文案。

| Skill | 何时用（触发信号） | 产出 | 不用于 | 路径 |
|---|---|---|---|---|
| [`huashu-nuwa`](skills/huashu-nuwa/SKILL.md) | 「造 skill」「蒸馏 XX」「女娲」「做个 XX 视角」「更新 XX 的 skill」；模糊需求「我想要个思维顾问」「怎么提升决策质量」 | 六路调研笔记（著作 / 对话 / 表达特征 / 外部评价 / 决策 / 时间线）→ 框架提炼 → 可运行的 `<人名>-perspective` Skill + 质检 | 扮演名人闲聊；书摘与读后感；不调研直接编人物设定 | `skills/huashu-nuwa/` |

包内结构（按需加载，不必全读）：

| 文件 | 内容 |
|---|---|
| `SKILL.md` | 主流程：两种入口、调研六件套、增量判据、质检标准 |
| `references/extraction-framework.md` | 提炼框架（心智模型 / 招式 / 启发式 / 声音 / 边界） |
| `references/skill-template.md` | 生成物模板 |
| `scripts/` | 字幕下载、字幕转写、调研合并、质量检查脚本 |
| `examples/` | 乔布斯、马斯克、芒格、费曼、Naval、塔勒布、Trump、Paul Graham、Ilya、张一鸣、张雪峰、孙宇晨等成品示例 |

> 上游仓库：<https://github.com/alchaincyf/nuwa-skill>（MIT，作者花叔）。为控制仓库体积，同步时剔除了宣传图/视频（`promo/`、根目录大图、`assets/hero.gif`），不影响 Skill 运行。

---
## 六、dev-workflow（四角色开发工作流）

| Skill | 何时用（触发信号） | 产出 | 不用于 | 路径 |
| --- | --- | --- | --- | --- |
| [`dev-workflow`](skills/dev-workflow/SKILL.md) | 「按开发工作流来」「走流程开发」「用四个 Agent」「先出需求卡再开发」；需求进入实现前需要 G0/G1 确认；需要把开发、评审、总审分开；想并行派任务、压缩门禁往返；收尾清理自己创建的历史分支/临时文件；接手新任务收资料/完善需求描述 | `CR-xxx` 需求卡、R/AC/T、G0-G4 门禁、上下文/授权/提速协议、`workflow-status.sh`、可直接复制的交接 Prompt | 纯问答、一次性脚本、没有文档根目录的临时改动 | `skills/dev-workflow/` |

自带 `references/` 下的角色提示词与跨角色协议：

| 文件 | 角色 |
| --- | --- |
| `references/01-doc-agent.md` | Doc Agent：需求受理、R/AC/T、文档审计 |
| `references/02-dev-agent.md` | Dev Agent：按文档实现、跑验证、G2 报告 |
| `references/03-review-agent.md` | Review Agent：独立评审、影响面回归、G3 结论 |
| `references/04-meta-review-agent.md` | Meta Review Agent：五层总审 + UAT、G4 结论；兼 Steward 维护大脑 |
| `references/05-context-protocol.md` | 上下文协议：大脑、增量、阅读预算、会话复用 |
| `references/06-authorization.md` | 授权协议：范围信封、A1w/A1c/A2/A3、台账、G3 接受 |
| `references/07-speed.md` | 提速协议：并行派发、门禁合流、预热、模型分层、状态脚本 |
| `references/08-cleanup.md` | 清理技能：收尾清理历史遗留分支（本地/远程仅自己创建）与临时文件/脚本，保留通用脚本并留档 |
| `references/09-requirement-brief.md` | 需求描述技能：接手新任务，建立资料目录、资料完备度检查、基于材料有约束地补充用户提示词，通过后才交 Doc 生成开发文档 |

工作日志：角色填好报告头部 `report-meta` 后运行 `scripts/finish-report.sh --report <报告> --project-root <项目根>`，自动追加项目根 `WORKLOG.md` 与（A1c/A2 时）`AUTHORIZATIONS.md`；A1w、G2.5、G3.5、G3 接受只记 WORKLOG。模板见 `templates/project/WORKLOG.md`。

状态诊断：`./scripts/workflow-status.sh <文档根目录> --project-root <项目根> [--check]` 打印当前门禁、下一步与必跑检查。

推荐安装方式：把四份角色文件分别注册为 AI 工具的自定义子代理（如 `~/.claude/agents/dev-agent.md`），主会话只担任 Doc/协调者；不支持子代理的环境，就把对应文件全文发给一个全新会话。

---

## 七、rust-atomics-and-locks（《Rust Atomics and Locks》蒸馏）

适用场景：Rust 线程 + 共享内存并发——原子操作与内存序选型、并发/unsafe 代码审查、安全并发 API 设计、Arc/Weak 与阻塞锁实现、伪共享与跨架构可移植性。
不适用：async/await 与异步运行时、分布式/跨进程一致性、其他语言、完整无锁数据结构与 RCU 生产实现。

| Skill | 何时用（触发信号） | 产出 | 不用于 | 路径 |
| --- | --- | --- | --- | --- |
| [`rust-atomics-and-locks`](skills/rust-atomics-and-locks/SKILL.md) | 「选哪个 Ordering」「Relaxed 够不够」「帮我 review 并发/unsafe 代码」「实现 Arc/Mutex/一次性通道」「伪共享/为什么多线程更慢」「x86 正常 M1 挂」 | 路由到 9 张能力卡：内存序选型、并发安全审查、安全 API 设计、自旋锁、Arc/Weak、阻塞锁、一次性通道、性能与可移植性、OS 原语选型 | 纯名词解释（直接答）；async/分布式；C++ 等其他语言；普通算法题 | `skills/rust-atomics-and-locks/` |

能力卡位于 `references/capabilities/`；`references/cheatsheet.md` 提供一页速查，`references/glossary.md` 为全书术语表。

---

## 八、leverage-protocol（满力协议：让每个项目默认拉满）

适用场景：任何非平凡工程任务的执行纪律——任务分级、交付前三问、主动调用已有能力、跨项目适配与漏用复盘。
不适用：纯知识问答、安装新技能、或替代具体领域 Skill（领域能力由被匹配的 Skill 执行）。

| Skill | 何时用（触发信号） | 产出 | 不用于 | 路径 |
| --- | --- | --- | --- | --- |
| [`leverage-protocol`](skills/leverage-protocol/SKILL.md) | 「认真做」「别偷工减料」「按满力协议」「把任务做完整」；开始 S/M/L 任务；交付前自检；接入新项目；复盘"本该用却没用的能力" | 三条硬门（读/证据/验证）+ S/M/L 分级 + 触发器表 + 能力地图 + token 纪律 + 项目适配（Theseus 已有 L2） | 纯问答；安装/修改 Skill；具体领域实现（交给对应 Skill） | `skills/leverage-protocol/` |

三层结构：

| 层 | 位置 | 作用 |
| --- | --- | --- |
| L0 常驻 | 项目 `AGENTS.md` 顶部 12 行 | 每次会话自动注入：分级、三问、指针 |
| L1 协议 | `skills/leverage-protocol/` | 硬门、触发器、能力地图、预算、项目适配、复盘 |
| L2 项目 | `references/projects/<项目>.md` | 真实验证命令、雷区、项目专属信号（`theseus.md` 已建） |

内置能力索引脚本（只用标准库）：

```bash
python3 scripts/capability_index.py plan "任务原文"
python3 scripts/capability_index.py query "该用哪个 skill"
python3 scripts/capability_index.py audit
python3 scripts/capability_index.py brief --cwd .
```

---

## 九、组合用法（常见的跨 Skill 链路）

| 场景 | 加载顺序 |
|---|---|
| 新机会第一次接触后判断去留 | `pain-diagnosis` → `qualify` |
| 重要客户拜访前 | `upfront-contract` →（按需）`pain-diagnosis` |
| 客户说贵 | `objections`（先判断是不是烟幕）→ `money-talk` |
| 谈完客户不给下一步 | `considered-no`（路由包）→ `qualify` |
| 方案发出去没回音 | `pain-diagnosis` → `timing-fit`（路由包）→ `qualify` |
| 口头同意但不签 | `pre-sign-reversal`（路由包）→ `money-talk` |
| 拜访后团队复盘 | `review` →（按需）`upfront-contract` |
| 季度初定目标与行为量 | `demand-gen` →（存量部分）`account-growth`（路由包） |
| 想让某个人的思维方式给自己当顾问 | `huashu-nuwa` → 生成的 `<人名>-perspective` |

**game-design 系列**

| 场景 | 加载顺序 |
|---|---|
| 新想法从 0 到可玩 | `game-design-prototype` → `game-design-tetrad`（结构）→ `game-design-experience`（目标） |
| 玩家说不好玩但说不清 | `game-design-experience` → `game-design-mechanics`（若涉及数值）→ `game-design-playtest`（验证） |
| 方案要立项或砍留 | `game-design-review` →（缺试玩证据）`game-design-playtest` |
| 剧情和玩法打架 | `game-design-narrative` → `game-design-experience`（整体节奏） |
| 上线后流失 | `game-design`（路由到动机/界面/社群）→ `game-design-playtest` |

---

## 十、待归类（新增 Skill 先登记在这里）

`./scripts/new-skill.sh` 会自动在这里追加一行；确认内容后把该行移到对应小节。

| Skill | 何时用（触发信号） | 产出 | 不用于 | 路径 |
|---|---|---|---|---|
<!-- new-skill-rows -->
| [`resume-craft`](skills/resume-craft/SKILL.md) | 「改简历」「帮我改简历」「简历润色」「美化简历」「压到一页」「按这个 JD / 模板改」；含代别人改简历 | 可投递 PDF + 可编辑源文件 + 改动说明 + 待补事实清单，版式过 `check_layout.py`（不达标条=0、每页纵向填充≥95%） | 写求职信 / 面试模拟 / 职业规划 / 薪资谈判；写项目 README 或技术文档 | `skills/resume-craft/` |
| [`project-distill`](skills/project-distill/SKILL.md) | 用户说要学习/参考另一个项目的结构设计，或要求把某项目蒸馏成开发参考索引 | 结构地图 + 设计模式卡 + 任务索引（带 路径:行号 证据） | 抄代码/生成实现、替代官方文档、无授权私有仓库分析 | `skills/project-distill/` |

---

## 十一、索引维护规则

- 新增 Skill：优先跑 `./scripts/new-skill.sh <name> --desc "……"`；它会建目录、补边界并在「十、待归类」登记
- 触发信号要写**客户/用户的原话**，不要写抽象名词（「含糊即拒绝」不如「客户反复说再考虑考虑」好命中）
- 「不用于」列必须写，否则 AI 会在相邻场景误触发
- 一个 Skill 只解决一类任务；跨域时在「二」里写组合链路，不要合并 Skill
- 收录的第三方 Skill 在 description 里补的「不用于」边界属于本仓库本地改动；重新从上游导入时需保留或补回，否则触发边界会退化

---
## 十一、本地个人 Skill（2026-11-23 归档）

| Skill | 用途 | 路径 |
|---|---|---|
| [`red-tie-xhs`](skills/red-tie-xhs/SKILL.md) | 小红书知识图文生成（选题纠偏 + 卡片 + 标题/正文/标签） | `skills/red-tie-xhs/` |
| [`cangjie-skill`](skills/cangjie-skill/SKILL.md) | 拆书 / 长视频 / 播客 / 课程蒸馏成可执行 skill | `skills/cangjie-skill/` |
| [`frontend-design`](skills/frontend-design/SKILL.md) | 前端视觉设计与审美方向 | `skills/frontend-design/` |
| [`humanizer-zh-academic`](skills/humanizer-zh-academic/SKILL.md) | 中文学术写作去 AIGC 痕迹 | `skills/humanizer-zh-academic/` |
| [`prose-micro`](skills/prose-micro/SKILL.md) | 中文散文 / 随笔（小切口、平铺叙事） | `skills/prose-micro/` |
| [`shuting-perspective`](skills/shuting-perspective/SKILL.md) | 舒婷视角：亲密关系与对等模型 | `skills/shuting-perspective/` |
| [`space-xhs-account-audit`](skills/space-xhs-account-audit/SKILL.md) | 小红书账号诊断与竞品对标 | `skills/space-xhs-account-audit/` |
| [`space-xhs-buddy`](skills/space-xhs-buddy/SKILL.md) | 小红书创作总控台 | `skills/space-xhs-buddy/` |
| [`space-xhs-hotspot`](skills/space-xhs-hotspot/SKILL.md) | 小红书热点与选题 | `skills/space-xhs-hotspot/` |
| [`space-xhs-note-analytics`](skills/space-xhs-note-analytics/SKILL.md) | 小红书笔记数据复盘 | `skills/space-xhs-note-analytics/` |
| [`space-xhs-positioning`](skills/space-xhs-positioning/SKILL.md) | 小红书起号定位 | `skills/space-xhs-positioning/` |
| [`space-xhs-title`](skills/space-xhs-title/SKILL.md) | 小红书标题生成与评分 | `skills/space-xhs-title/` |
| [`space-xhs-writer`](skills/space-xhs-writer/SKILL.md) | 小红书正文撰写 | `skills/space-xhs-writer/` |
| [`webapp-testing`](skills/webapp-testing/SKILL.md) | 本地 Web 应用测试（Playwright） | `skills/webapp-testing/` |
