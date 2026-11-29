# 工作日志 — LosandZaiye

> 每个 Agent 完成一次工作后追加一行；只追加，不删改，最新在最上面。
> 详细证据在报告里；本文件只做跨角色、跨 CR 的索引。
> 维护：各角色写自己的行；Steward 在 G4 审计完整性。

| ID | 时间 | 角色 | 门禁 | CR / T | 做了什么 | 报告 | Commit | AUTH | 状态 |
|---|---|---|---|---|---|---|---|---|---|
<!-- worklog:rows -->
| LOG-20261129-143127 | 2026-11-29 14:31:27 +0800 | steward | G3 | CR-001 / T-002/T-014/T-015 | 接受 G3 有条件通过；P2-3 转 T-016；A1c 由 Review 批准 | [review-2026-11-29-T-002-T-014-T-015.md](LosAngelousDocs/reports/review-2026-11-29-T-002-T-014-T-015.md) | - | AUTH-20261129-002 | 接受 |
| LOG-20261129-142937 | 2026-11-29 14:29:37 +0800 | review | G3 | CR-001 / T-002/T-014/T-015 | PG-1 三项任务范围内满足；无 P0/P1，余 3 项 P2（2 处设计契约措辞/签名偏差、1 处 Wire 内部引用封装旁路）与 3 项 P3；冒烟与 198 断言全绿、T-015 变异可复现，建议批准 A1c | [review-2026-11-29-T-002-T-014-T-015.md](LosAngelousDocs/reports/review-2026-11-29-T-002-T-014-T-015.md) | 工作区未提交 | AUTH-20261129-002 | 有条件通过 |
| LOG-20261129-142317 | 2026-11-29 14:23:17 +0800 | dev | G2 | CR-001 / T-014 | 建立明亮黑白灰像素视觉基线（调色板常量、theme.tres、主场景浅底黑框、渲染与主题自动断言） | [dev-2026-11-29-T-014.md](LosAngelousDocs/reports/dev-2026-11-29-T-014.md) | 工作区未提交 | - | 完成 |
| LOG-20261129-142306 | 2026-11-29 14:23:06 +0800 | dev | G2 | CR-001 / T-002 | 实现六类元件注册表、端口/导线数据结构与 CircuitGraph 校验/序列化 | [dev-2026-11-29-T-002.md](LosAngelousDocs/reports/dev-2026-11-29-T-002.md) | 工作区未提交 | - | 完成 |
| LOG-20261129-142227 | 2026-11-29 14:22:27 +0800 | dev | G2 | CR-001 / T-015 | 补强测试运行器汇总层回归防护 | [dev-2026-11-29-T-015.md](LosAngelousDocs/reports/dev-2026-11-29-T-015.md) | 工作区未提交 | - | 完成 |
| LOG-20261129-141633 | 2026-11-29 14:16:33 +0800 | steward | G3 | CR-001 / T-001/T-012 | 接受 G3 有条件通过（P2 转 T-015）；A1c 由 Review 批准 | [review-2026-11-29-T-012-rework1.md](LosAngelousDocs/reports/review-2026-11-29-T-012-rework1.md) | - | AUTH-20261129-001 | 接受 |
| LOG-20261129-141538 | 2026-11-29 14:15:38 +0800 | review | G3 | CR-001 / T-012 | 首轮 P1 假绿已修复（零断言/未 done()/断言失败均判失败、退出码 1，正式套件 EXIT=0），仅余 1 项非阻塞自检覆盖缺口与 3 项 P3，建议批准 A1c | [review-2026-11-29-T-012-rework1.md](LosAngelousDocs/reports/review-2026-11-29-T-012-rework1.md) | 工作区未提交 | AUTH-20261129-001 | 有条件通过 |
| LOG-20261129-140801 | 2026-11-29 14:08:01 +0800 | dev | G2 | CR-001 / T-012 | 修复测试运行器假绿：零断言/未调用 done() 一律判失败，失败路径退出码 1，补运行器自检与 *_test.gd 命名发现 | [dev-2026-11-29-T-012-rework1.md](LosAngelousDocs/reports/dev-2026-11-29-T-012-rework1.md) | 工作区未提交 | - | 完成 |
| LOG-20261129-135858 | 2026-11-29 13:58:58 +0800 | review | G3 | CR-001 / T-001/T-012 | T-001 配置侧与工程启动通过，但 T-012 测试运行器把运行期错误/内置断言中断且零断言的用例判为 PASS 并退出 0（P1 假绿），需返工 | [review-2026-11-29-T-001-T-012.md](LosAngelousDocs/reports/review-2026-11-29-T-001-T-012.md) | 工作区未提交 | - | 不通过 |
| LOG-20261129-132034 | 2026-11-29 13:20:34 +0800 | dev | G2 | CR-001 / T-001/T-012 | 建立 Godot 4.7.2 工程骨架与 Android debug 导出预设，并落地无第三方依赖的 headless 测试基线 | [dev-2026-11-29-T-001-T-012.md](LosAngelousDocs/reports/dev-2026-11-29-T-001-T-012.md) | 工作区未提交 | - | 完成 |

## 使用规则

- 优先用 `finish-report.sh`：填好报告头部 `report-meta` 后运行，自动追加并回填 `LOG-ID`。
- 手工补录时才直接用脚本：
  ```bash
  /d/PROJECT/LosSKILL/scripts/worklog.sh --file WORKLOG.md \
    --role dev --gate G2 --cr CR-004 --task T-012 \
    --action "实现登录限流与 3 个回归测试" \
    --report LosAngelousDocs/reports/dev-2026-11-20-T-012.md \
    --commit a1b2c3d --auth AUTH-20261120-001 --status 完成
  ```
- `ID` 由脚本生成（`LOG-YYYYMMDD-HHMMSS`），不要手写。
- 一条记录对应一次可复述的工作，不写“已完成本次开发”。
- **必须留行的门禁**：A1w 每个任务（`G2`）、`G2.5`、`G3.5`（或 STATUS 写豁免）、G3 接受（`role=steward|user`，`status=接受`）。A1c/A2/A3 另写 `AUTHORIZATIONS.md`，在 `AUTH` 列引用。
- 报告链接写相对路径；commit 写短 hash；没有授权动作时 AUTH 写 `-`。
- 更正时不要改旧行：追加一条“更正”，在 `做了什么` 里引用原 `LOG-ID`。
