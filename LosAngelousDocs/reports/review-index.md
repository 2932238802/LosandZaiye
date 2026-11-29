# Review 评审记忆

> 维护者：Review Agent ｜ 只追加，不写长篇。
> 用途：按模块记录历史缺陷类型与高发位置，决定下次先看哪里；不作为结论证据。

| 模块 | 历史缺陷类型 | 高发位置 | 建议检查 |
|---|---|---|---|
| 测试基线（`tests/`） | 假绿：用例在断言前运行期错误/内置 assert 中断时被判 PASS、退出码 0；返工后判定函数已修，但自检只覆盖 `RunnerJudge`，未覆盖运行器「结构失败→退出码」汇总层（删掉汇总两行可复发假绿且自检全绿） | `tests/run_tests.gd:83-84`、`tests/cases/runner_self_test.gd:13-46` | 新增/重构运行器后：①跑「零断言/断言前崩溃」探针；②做「删除结构失败计数」变异，确认套件仍能 EXIT=1；③注意 `done()` 后崩溃仍会被判 PASS |
| 工程根配置（`project.godot`/`export_presets.cfg`/`.gitignore`） | 配置值正确但语义未核（枚举值含义）；手写导出预设未经验证；视觉方向与 D-009 不一致 | `project.godot:21-32`、`export_presets.cfg`、`scenes/main.tscn:21` | 用 `ProjectSettings.get_property_list()` 的 hint_string 复核枚举语义；导出预设待 T-011 用编辑器保存一次；视觉统一在 T-014 |
