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
  - "修改 D:/PROJECT/LosSKILL 仓库"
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
| | | |

## 授权记录

<!-- auth:rows -->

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

<!-- 每次 A1c/A2 追加一条，格式见协议第 4 节；优先用 finish-report.sh 自动写入 -->
<!-- A1w 不写这里，记 WORKLOG；G3 接受也记 WORKLOG -->
