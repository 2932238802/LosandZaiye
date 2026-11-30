# CLAUDE.md

@AGENTS.md

## Claude Code 专属

- 项目文档根目录：/d/PROJECT/LosandZaiye/LosAngelousDocs
- 文档树契约：`/d/PROJECT/LosandZaiye/LosAngelousDocs/DOCS_CONTRACT.md`（未登记路径禁止创建）
- 项目大脑：`LosAngelousDocs/PROJECT_BRAIN.md`（开工第 0 步先读）
- 授权台账：`LosAngelousDocs/AUTHORIZATIONS.md`（A1w 记 WORKLOG、A1c/A2 记台账，A3 问用户）
- 工作日志：`LosAngelousDocs/WORKLOG.md`（交付后追加 `LOG-*`）
- 记录根：文档根（`LosAngelousDocs/`）
- 决策：`LosAngelousDocs/05-decisions.md` 顶部「决策总览」表 + 下方 D-xxx 详情。
- 项目 L2：`/d/PROJECT/LosSKILL/skills/leverage-protocol/references/projects/losandzaiye.md`
- 单分支开发：直接在 `main` 提交，不新建 feature 分支。
- 交接自检：每次角色返回后先同步 `04-tasks.md` 任务总览表与「当前进行中」；`check-docs` 会校验，未通过不得派发下一任务。
- 批次内自检：并行任务逐个返回时 g2 可短暂为红；每个任务返回后立即同步该行；派发下一批前 g2 必须 0 ERROR。
- G3 评审期间冻结工作区：Doc/Dev 不得并发修改被评审文件；设计/文档改动等评审结束或单独提交。
- 玩法/关卡/数值/体验设计：先加载 `game-design` 路由 Skill，再按任务加载对应能力卡。
- 提交前同步：每次 commit 前更新任务总览/STATUS/相关文档，并由独立 Dev Agent 增量生成 GDScript 类数据流图；该 Agent 只写文档 assets，不改主线代码；过期图示删除。
- 提交前必须单独询问用户：列出待提交文件/任务、提交信息与测试结果，得到用户明确「没问题」后才 commit/push；Review 通过不等于授权提交。
- 代码风格：GDScript 注释统一用 `#`/`##`，禁止装饰分隔横幅；公共常量、错误信息与 UI 文案集中到 `scripts/common/`，业务文件不散落重复字符串。
- 未经用户确认，不执行迁移、部署、清库等不可逆命令。
