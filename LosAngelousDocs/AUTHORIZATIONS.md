# 授权台账 — LosandZaiye

> 协议见 `dev-workflow` 的 `references/06-authorization.md`。
> 用户在 G1 批准一次「范围信封」；**A1w**（改代码/文档/大脑，不 commit）由信封授权、记 WORKLOG；**A1c**（当前分支 commit，单分支默认 `main`）由 Review 在 G3 后记账；A2 由 Steward 记账；A3 只由用户确认。
> 本文件 append-only，只记 A1c/A2/A3；不要删除或改写旧条目。

## 当前策略

```yaml
policy: CR-001
granted_by: user
granted_at: 2026-11-29
expires: 2026-12-13（或 CR-001 结束时，以先到为准）
branch: main               # 单分支开发默认 main；不建长期 feature 分支
allowed_paths:
  - project.godot
  - export_presets.cfg
  - .gitignore
  - scenes/
  - scripts/
  - resources/
  - tests/
  - assets/
  - build/                 # 导出产物，不入库
  - LosAngelousDocs/       # 文档与报告（DOCS_CONTRACT 登记范围内）
  - D:/PROJECT/LosSKILL/scripts/            # 用户 2026-11-29 授权：skill 默认记录根改造
  - D:/PROJECT/LosSKILL/templates/project/  # 同上
  - D:/PROJECT/LosSKILL/skills/dev-workflow/ # 同上
allowed_commands:
  - "\"D:/SOFT/Godot/Godot_v4.7.2-stable_win64_console.exe\" --headless --path . --quit"
  - "\"D:/SOFT/Godot/Godot_v4.7.2-stable_win64_console.exe\" --headless --path . --script tests/run_tests.gd"
  - "\"D:/SOFT/Godot/Godot_v4.7.2-stable_win64_console.exe\" --headless --export-debug \"Android\" build/android/game.apk"
  - "git status / diff / log / show（只读）"
  - "ls / find / grep / sed -n / wc（只读检查）"
  - "D:/PROJECT/LosSKILL/scripts/check-docs.sh LosAngelousDocs"
max_commits: 12
max_parallel: 3
delegate_a2_to_review: false
forbidden:
  - deploy/
  - .env
  - "任何密钥、keystore、账号密码"
  - "修改 D:/PROJECT/LosSKILL 中未列入 allowed_paths 的路径"
  - "删除用户数据或未授权路径"
escalate_when:
  - 新增依赖 / 插件 / 网络库
  - 修改鉴权 / 权限
  - 已冻结后再改动数据模型或存档格式
  - 执行 push / 发布 / Android 正式签名
  - 改动 Android SDK、keystore、平台账号
```

## 策略变更记录

| 时间 | 变更 | 批准人 |
|---|---|---|
| 2026-11-29 | 允许修改 LosSKILL 的 dev-workflow 脚本/模板/文档，把默认记录根改为文档根；04-tasks 模板增加任务总览表 | user |

## 授权记录

<!-- auth:rows -->

## AUTH-20261129-010

- 时间：2026-11-29 20:26:46 +0800
- CR/T：CR-001 / T-022/T-024
- 动作：commit（main，仅 T-022/T-024 交付物）
- 级别：A1c
- 策略条款：06-authorization §1.1 A1c（Review 在 G3 后批准，单分支 main）
- 证据：本报告 G3 有条件通过；冒烟 EXIT=0；全量 12 文件/1822 断言/0 失败/EXIT=0；四场景无头 EXIT=0；独立探针 33 检查/0 失败/EXIT=0；check-docs g3 0 ERROR
- 批准：review-agent
- 范围：scripts/ui/safe_area.gd、scripts/editor/input_router.gd、scripts/editor/canvas.gd、scripts/levels/level_play.gd、scripts/levels/level_runner.gd、scripts/autoload/app_state.gd、scripts/persistence/progress.gd、scripts/ui/level_catalog.gd、scripts/ui/level_select.gd；scenes/ui/main_menu.tscn、level_select.tscn、settings.tscn、scenes/levels/level_play.tscn；resources/levels/01_wire..05_xor.json、06_half_adder.json；tests/cases/touch_input_test.gd、levels_test.gd、ui_flow_test.gd；04-tasks.md、CHANGELOG.md、reports/dev-2026-11-29-T-022.md、reports/dev-2026-11-29-T-024.md、reports/review-2026-11-29-T-022-T-024.md、reports/review-index.md、WORKLOG.md、AUTHORIZATIONS.md；不含 01-requirements.md、03-design.md、AGENTS.md、CLAUDE.md、assets/ 删除、.vscode/
- 有效期：随 CR 结束
- 撤销：否
- 幂等键：CR-001:T-022/T-024:commit:A1c


## AUTH-20261129-009

- 时间：2026-11-29 20:03:50 +0800
- CR/T：CR-001 / T-025
- 动作：commit
- 级别：A1c
- 策略条款：06-authorization §1.1 A1c（Review 在 G3 后批准，单分支 main）
- 证据：D:/PROJECT/LosandZaiye/LosAngelousDocs/reports/review-2026-11-29-T-025-rework1.md
- 批准：review-agent
- 范围：scripts/core/wire.gd、scripts/core/circuit_graph.gd、scripts/editor/canvas.gd、scripts/editor/wire_view.gd、tests/cases/canvas_test.gd、tests/cases/core_model_test.gd；LosAngelousDocs/04-tasks.md（T-025 卡片/总览行、AC-002-8/11/12 行）、CHANGELOG.md（T-025 条）；reports/dev-2026-11-29-T-025.md、reports/dev-2026-11-29-T-025-rework1.md、reports/review-2026-11-29-T-025.md、reports/review-2026-11-29-T-025-rework1.md、reports/review-index.md；记录同步 00-overview.md、PROJECT_BRAIN.md、STATUS.md、WORKLOG.md、AUTHORIZATIONS.md；不含 01-requirements.md、03-design.md、05-decisions.md、.tmp_archify.md、.vscode/
- 有效期：随 CR 结束
- 撤销：否
- 幂等键：CR-001:T-025:commit:A1c
- Commit：b98ab35


## AUTH-20261129-008

- 时间：2026-11-29 19:13:45 +0800
- CR/T：CR-001 / T-019
- 动作：批准 T-019 单分支批次 commit（代码+测试+T-019 文档；排除 T-025/并发产物）
- 级别：A1c
- 策略条款：06-authorization §1.1 A1c（Review 在 G3 后批准，单分支 main）
- 证据：D:/PROJECT/LosandZaiye/LosAngelousDocs/reports/review-2026-11-29-T-019.md
- 批准：review-agent
- 范围：scripts/editor/canvas.gd、scripts/editor/wire_view.gd、tests/cases/canvas_test.gd；LosAngelousDocs/04-tasks.md（仅 T-019 状态/完成证据/AC-001-*、AC-002-10、AC-007-2 行）、05-decisions.md（仅 D-017）、CHANGELOG.md（T-019 条）、00-overview.md、PROJECT_BRAIN.md、STATUS.md、WORKLOG.md、reports/dev-2026-11-29-T-019.md、reports/review-2026-11-29-T-019.md、reports/review-index.md；不含 01-requirements.md、03-design.md（T-025/并发）、05-decisions.md 的 D-018 hunk、04-tasks.md 的 T-025 hunk、assets/mockups/*、.playwright-mcp/*
- 有效期：随 CR 结束
- 撤销：否
- 幂等键：CR-001:T-019:commit:A1c
- Commit：82062ed


## AUTH-20261129-007

- 时间：2026-11-29 18:22:06 +0800
- CR/T：CR-001 / T-008/T-020/T-021
- 动作：批准 PG-5a 单分支批次 commit（T-008/T-020/T-021 代码+测试+关卡+文档；排除并发 game-design 改动）
- 级别：A1c
- 策略条款：06-authorization §1.1 A1c（Review 在 G3 后批准，单分支 main）
- 证据：D:/PROJECT/LosandZaiye/LosAngelousDocs/reports/review-2026-11-29-T-008-T-020-T-021.md
- 批准：review-agent
- 范围：resources/levels/01_wire.json~05_xor.json；scripts/core/circuit_graph.gd；scripts/editor/canvas.gd、component_view.gd、editor.gd；scenes/editor/editor.tscn；tests/cases/canvas_test.gd、component_view_test.gd、levels_test.gd；LosAngelousDocs/04-tasks.md（仅 T-008/T-020/T-021 hunk）、CHANGELOG.md、STATUS.md、00-overview.md、PROJECT_BRAIN.md、WORKLOG.md、reports/dev-2026-11-29-T-008.md、dev-2026-11-29-T-020.md、dev-2026-11-29-T-021.md、reports/review-2026-11-29-T-008-T-020-T-021.md、reports/review-index.md；不含 AGENTS.md、CLAUDE.md、03-design.md、05-decisions.md（D-016/game-design）及 04-tasks.md 的 T-024 hunk
- 有效期：随 CR 结束
- 撤销：否
- 幂等键：CR-001:T-008/T-020/T-021:commit:A1c
- Commit：b4137d3


## AUTH-20261129-006

- 时间：2026-11-29 18:00:07 +0800
- CR/T：CR-001 / T-006/T-007/T-011
- 动作：commit
- 级别：A1c
- 策略条款：CR-001 / 06-authorization §1.1 A1c（Review 在 G3 后批准，单分支 main）
- 证据：D:/PROJECT/LosandZaiye/LosAngelousDocs/reports/review-2026-11-29-T-006-T-007-T-011.md
- 批准：review-agent
- 范围：scripts/editor/input_router.gd、scripts/editor/canvas.gd、scripts/ui/safe_area.gd、scripts/autoload/app_state.gd、scripts/levels/level_def.gd、level_runner.gd、truth_table_checker.gd、level_play.gd、scenes/levels/level_play.tscn、tests/cases/touch_input_test.gd、levels_test.gd、tests/fixtures/levels/wire_level.json、and_level.json、export_presets.cfg、LosAngelousDocs/04-tasks.md、CHANGELOG.md、STATUS.md、PROJECT_BRAIN.md、00-overview.md、WORKLOG.md、reports/dev-2026-11-29-T-006.md、dev-2026-11-29-T-007.md、dev-2026-11-29-T-011.md、reports/review-2026-11-29-T-006-T-007-T-011.md、reports/review-index.md；不含 assets/mockups/*、*.uid、*.import、build/*
- 有效期：随 CR 结束
- 撤销：否
- 幂等键：CR-001:T-006/T-007/T-011:commit:A1c
- Commit：f89ecd6


## AUTH-20261129-005

- 时间：2026-11-29 15:55:24 +0800
- CR/T：CR-001 / T-003/T-005/T-010
- 动作：commit
- 级别：A1c
- 策略条款：CR-001 / 06-authorization §1.1 A1c（Review 在 G3 后批准，单分支 main）
- 证据：D:/PROJECT/LosandZaiye/LosAngelousDocs/reports/review-2026-11-29-T-003-T-005-T-010.md
- 批准：review-agent
- 范围：scripts/core/circuit_evaluator.gd、scripts/core/circuit_graph.gd、scripts/editor/canvas.gd、wire_view.gd、selection.gd、undo_stack.gd、scripts/ui/main_menu.gd、level_select.gd、settings.gd、router.gd、level_catalog.gd、scripts/autoload/app_state.gd、scenes/editor/canvas.tscn、scenes/ui/main_menu.tscn、level_select.tscn、settings.tscn、project.godot、tests/cases/evaluator_test.gd、canvas_test.gd、ui_flow_test.gd、core_model_test.gd、LosAngelousDocs/01-requirements.md、03-design.md、04-tasks.md、CHANGELOG.md、STATUS.md、WORKLOG.md、AUTHORIZATIONS.md、reports/dev-2026-11-29-T-003.md、dev-2026-11-29-T-005.md、dev-2026-11-29-T-010.md、reports/review-2026-11-29-T-003-T-005-T-010.md、reports/review-index.md；不含 assets/mockups/*
- 有效期：随 CR 结束
- 撤销：否
- 幂等键：CR-001:T-003-T-005-T-010:commit:A1c
- Commit：f11093c


## AUTH-20261129-004

- 时间：2026-11-29 15:16:15 +0800
- CR/T：CR-001 / T-009
- 动作：批准单分支批次 commit（T-004/T-009/T-016 代码 + 文档；工作区当前未提交）
- 级别：A1c
- 策略条款：06-authorization §1.1 A1c（Review 在 G3 后批准）
- 证据：D:/PROJECT/LosandZaiye/LosAngelousDocs/reports/review-2026-11-29-T-009-rework1.md
- 批准：review-agent
- 范围：scripts/persistence/codec.gd、save_manager.gd、progress.gd；scripts/services/share_service.gd、local_share_service.gd；scripts/core/circuit_graph.gd、wire.gd；scripts/editor/component_view.gd、palette.gd；scenes/editor/component_view.tscn、palette.tscn；tests/cases/persistence_test.gd、core_model_test.gd、component_view_test.gd；LosAngelousDocs/03-design.md、04-tasks.md、05-decisions.md、CHANGELOG.md、reports/dev-*.md、reports/review-*.md
- 有效期：随 CR 结束
- 撤销：否
- 幂等键：CR-001:T-004-T-009-T-016:commit:A1c
- Commit：4b854ed


## AUTH-20261129-002

- 时间：2026-11-29 14:29:37 +0800
- CR/T：CR-001 / T-002/T-014/T-015
- 动作：commit
- 级别：A1c
- 策略条款：CR-001
- 证据：D:/PROJECT/LosandZaiye/LosAngelousDocs/reports/review-2026-11-29-T-002-T-014-T-015.md
- 批准：review-agent
- 范围：PG-1 工作区：scripts/core/（5 新文件）、scripts/ui/pixel_style.gd、scripts/ui/main.gd、resources/theme/theme.tres、scenes/main.tscn、project.godot、tests/run_summary.gd、tests/run_tests.gd、tests/cases/{core_model_test.gd,runner_aggregation_test.gd,theme_test.gd}、tests/fixtures/runner_pipeline_cases/、LosAngelousDocs/{02-architecture.md,03-design.md,04-tasks.md,05-decisions.md,CHANGELOG.md,reports/}、WORKLOG.md、STATUS.md、AUTHORIZATIONS.md
- 有效期：随 CR 结束
- 撤销：否
- 幂等键：CR-001:T-002-T-014-T-015:commit:A1c
- Commit：4a96c35


## AUTH-20261129-001

- 时间：2026-11-29 14:15:38 +0800
- CR/T：CR-001 / T-012
- 动作：commit
- 级别：A1c
- 策略条款：CR-001
- 证据：D:/PROJECT/LosandZaiye/LosAngelousDocs/reports/review-2026-11-29-T-012-rework1.md
- 批准：review-agent
- 范围：tests/（8 文件）、LosAngelousDocs/04-tasks.md、LosAngelousDocs/CHANGELOG.md、LosAngelousDocs/reports/、WORKLOG.md；仓库首个 commit 需含首轮已审的 T-001 工程与文档文件；assets/mockups/* 待用户确认
- 有效期：随 CR 结束
- 撤销：否
- 幂等键：CR-001:T-012:commit-rework1:A1c
- Commit：096eb34

## AUTH-20261129-003

- 时间：2026-11-29
- CR/T：CR-001 / T-017
- 动作：修改 LosSKILL 的 bootstrap/templates/check-docs/finish-report/workflow-status/worklog/init-docs/selftest 与 dev-workflow 文档，把默认记录根改为文档根；04-tasks 模板增加任务总览表
- 级别：A2（用户明确授权的跨仓库配置变更）
- 策略条款：CR-001（扩展）
- 证据：用户 2026-11-29「我确认 是改 skill 本身的默认行为」；selftest 51/51；临时项目 bootstrap 验证 check-docs 0 ERROR / 0 WARN
- 批准：user
- 范围：D:/PROJECT/LosSKILL/scripts/{bootstrap-project,check-docs,finish-report,workflow-status,worklog,init-docs,selftest}.sh、templates/project/**、skills/dev-workflow/**
- 有效期：本次变更
- 撤销：否
- 幂等键：CR-001:T-017:skill-record-root:A2

<!-- 每次 A1c/A2 追加一条，格式见协议第 4 节；优先用 finish-report.sh 自动写入 -->
<!-- A1w 不写这里，记 WORKLOG；G3 接受也记 WORKLOG -->

## AUTH-20261130-011

- 时间：2026-11-30 11:06:57 +0800
- CR/T：CR-001 / PG-5b、T-027、T-028、T-029、T-030、T-031
- 动作：commit（main，提交全部已 G3 通过的交付物；不含 `.vscode/`）
- 级别：A1c
- 策略条款：06-authorization §1.1 A1c（Review 在 G3 后批准，单分支 main）
- 证据：G3 报告 `review-2026-11-29-T-022-T-024.md`、`review-2026-11-29-T-027.md`、`review-2026-11-30-T-028.md`、`review-2026-11-30-T-029.md`、`review-2026-11-30-T-030.md`、`review-2026-11-30-T-031.md`；全量 12 文件 / 2139 断言 / 0 失败 / EXIT=0；冒烟 EXIT=0；check-docs g3 0 ERROR
- 批准：review-agent（各 G3）；用户 2026-11-30 确认「提交已验收批次」
- 范围：`scripts/`、`scenes/`、`resources/`、`tests/` 中上述任务交付物；`LosAngelousDocs/` 下需求/设计/决策/任务/状态/日志/报告/assets；`AGENTS.md`、`CLAUDE.md`；不含 `.vscode/`
- 有效期：随 CR-001 结束
- 撤销：否
- 幂等键：CR-001:batch-20261130:commit:A1c

## AUTH-20261130-012

- 时间：2026-11-30 18:00:00 +0800
- CR/T：CR-001 / T-037、T-044、README
- 动作：commit/push（main）
- 级别：A1c
- 策略条款：06-authorization §1.1 A1c（Review 在 G3 后批准）
- 证据：`review-2026-11-30-T-037.md`（通过）、`review-2026-11-30-T-044.md`（通过）；全量 2749 断言/0 失败；冒烟 EXIT=0；check-docs g3 0 ERROR
- 批准：review-agent；用户 2026-11-30 确认提交并 push
- 范围：T-037 全屏布局、T-044 删除目标图标行、README、相关文档/截图；不含 `.vscode/`
- 有效期：随 CR-001 结束
- 撤销：否
- 幂等键：CR-001:T-037/T-044:commit:A1c

## AUTH-20261130-013

- 时间：2026-11-30 20:20:00 +0800
- CR/T：CR-001 / T-047
- 动作：commit/push（main）
- 级别：A1c
- 策略依据：06-authorization §1.1 A1c（Review 在 G3 后批准）
- 证据：`review-2026-11-30-T-047.md` G3 通过；全量 2990 断言/0 失败；冒烟 EXIT=0；check-docs g3 0 ERROR；真机 APK 四张 UAT
- 批准：review-agent；用户 2026-11-30 授权「可以提交了」
- 范围：T-047 代码/场景/测试/UAT/报告及提交前文档同步；不含 `.vscode/`
- 有效期：随 CR-001 结束
- 幂等键：CR-001:T-047:commit:A1c
