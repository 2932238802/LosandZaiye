# AGENTS.md — LosandZaiye

## 工程任务：按 leverage-protocol 执行

**先分级**：S 小改（单文件/无接口变更）→ 读相关文件 → 改 → 跑最近验证。
M 功能（跨文件/新接口）→ 先写 1 页方案与验收 → 实现 → 正常+边界验证。
L 重活（跨模块/数据/权限/发布）→ 先出 2–3 方案与回滚 → 确认 → 分步实现。
不确定按 M；涉及跨模块、数据迁移、权限/安全、发布，自动升 L。

**交付前必须回答**（答不出就标"未验证草稿"，不许说"应该可以"）：
1. 验证命令跑了吗？结果是什么？
2. 结论引用证据了吗？（文件:行 / 日志 / 测试名）
3. 改动涉及的文件读全了吗？没读的说明原因。

**协议全文**：加载 `leverage-protocol` Skill；项目适配见 `/d/PROJECT/LosSKILL/skills/leverage-protocol/references/projects/losandzaiye.md`。

## 本项目

- 路径：`/d/PROJECT/LosandZaiye`
- 技术栈：Godot 4.7.2 + GDScript（2D，PC/Android）
- 文档根目录：/d/PROJECT/LosandZaiye/LosAngelousDocs
- 文档树契约：`/d/PROJECT/LosandZaiye/LosAngelousDocs/DOCS_CONTRACT.md`（未登记路径禁止创建）
- 项目 L2：`/d/PROJECT/LosSKILL/skills/leverage-protocol/references/projects/losandzaiye.md`
- 项目大脑：`LosAngelousDocs/PROJECT_BRAIN.md`（开工第 0 步先读；不要通读全仓库）
- 授权台账：`LosAngelousDocs/AUTHORIZATIONS.md`（G1 批准一次范围信封；A1w 记 WORKLOG、A1c/A2 记台账，A3 问用户）
- 工作日志：`LosAngelousDocs/WORKLOG.md`（每次交付后追加 `LOG-*`，链接报告）
- 记录根：文档根（`LosAngelousDocs/`）
- 决策：`LosAngelousDocs/05-decisions.md` 顶部「决策总览」表 + 下方 D-xxx 详情；Doc 维护，只追加。

## 验证命令

```bash
"D:/SOFT/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --quit
```

命令未在本机执行过时，标「未验证」，不要声称通过。

## 文档纪律

- 文档根目录默认 `LosAngelousDocs/`，不使用 `docs/`（避免与项目自带 docs 重名）。
- 只写 `DOCS_CONTRACT.md` 登记的路径；不得自建目录、文件或自创报告命名。
- 首次建文档：`/d/PROJECT/LosSKILL/scripts/init-docs.sh <文档根目录>`。
- G1 前与 Dev 开工前：`/d/PROJECT/LosSKILL/scripts/check-docs.sh <文档根目录> --gate g1` 必须 0 ERROR。
- 接手先看状态：`/d/PROJECT/LosSKILL/scripts/workflow-status.sh /d/PROJECT/LosandZaiye/LosAngelousDocs --project-root . --check`。
- 角色提示词里的 `$LOSSKILL_HOME` 即：`/d/PROJECT/LosSKILL`（也记在 `PROJECT_BRAIN.md` 第 1 节）。
- 单分支开发：一律在 `main` 提交，不建长期 feature 分支；误建的分支合入后立即删除。
- 交接自检：每次角色返回后先同步 `04-tasks.md` 任务总览表与「当前进行中」；`check-docs` 会校验，未通过不得派发下一任务。
- 批次内自检：并行任务逐个返回时 `--gate g2` 可因 Doc 尚未同步而短暂为红；Doc 必须在每个任务返回后立即同步该行；**派发下一批前 g2 必须 0 ERROR**。
- G3 评审期间冻结工作区：Review 只看评审基线；Doc/Dev 不得并发修改被评审文件；设计/文档改动等评审结束或单独提交，并在报告注明。
- 玩法/关卡/数值/体验设计：先加载 `game-design` 路由 Skill，再按任务加载对应能力卡；体验目标不清晰不堆功能。
- 提交前同步：每次 commit 前更新任务总览/STATUS/相关文档，并由**独立 Dev Agent** 增量生成 GDScript 类数据流图（Archify architecture，candidate 与 HTML 一致）；该 Agent 只读代码、只写 `LosAngelousDocs/assets/`，不改主线代码；过期图示删除，只保留最新。
- 提交前必须单独询问用户：列出待提交文件/任务、提交信息与测试结果，得到用户明确「没问题」后才 commit/push；Review 通过不等于授权提交。
- 代码风格：GDScript 注释统一用 `#`/`##`，禁止 `# ----------`/`# ====` 装饰分隔横幅；公共常量、错误信息与 UI 文案集中到 `scripts/common/`（视觉常量继续用 `PixelStyle`），业务文件不散落重复字符串。新增代码遵守，旧文件在拆分时顺带清理。

## 雷区

- 待补充：迁移、部署、密钥、权限、外部服务等不可逆或高风险操作。

## 指针

- Skill 索引：`/d/PROJECT/LosSKILL/SKILLS.md`
- 四角色流程：`dev-workflow` Skill
- 满力协议：`leverage-protocol` Skill
