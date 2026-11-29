# Review 评审记忆

> 维护者：Review Agent ｜ 只追加，不写长篇。
> 用途：按模块记录历史缺陷类型与高发位置，决定下次先看哪里；不作为结论证据。

| 模块 | 历史缺陷类型 | 高发位置 | 建议检查 |
|---|---|---|---|
| 测试基线（`tests/`） | 假绿：用例在断言前运行期错误/内置 assert 中断时被判 PASS、退出码 0；返工后判定函数已修，但自检只覆盖 `RunnerJudge`，未覆盖运行器「结构失败→退出码」汇总层（删掉汇总两行可复发假绿且自检全绿） | `tests/run_tests.gd:83-84`、`tests/cases/runner_self_test.gd:13-46` | 新增/重构运行器后：①跑「零断言/断言前崩溃」探针；②做「删除结构失败计数」变异，确认套件仍能 EXIT=1；③注意 `done()` 后崩溃仍会被判 PASS |
| 工程根配置（`project.godot`/`export_presets.cfg`/`.gitignore`） | 配置值正确但语义未核（枚举值含义）；手写导出预设未经验证；视觉方向与 D-009 不一致（T-014 已修复） | `project.godot:21-35`、`export_presets.cfg` | 用 `ProjectSettings.get_property_list()` 的 hint_string 复核枚举语义；导出预设待 T-011 用编辑器保存一次；视觉基线已由 T-014 落地，保留横屏枚举语义提示 |
| Core 模型（`scripts/core/`） | 契约签名与设计不符（`disconnect_ports`）；导入多入线措辞与实现不符（拒绝 vs 保留第一条）；`get_wire/get_wires` 返回内部可变引用可绕过校验 | `circuit_graph.gd:199-240`、`03-design.md:80,92` | T-005/T-009 接入前：按实现校准 §2.3.7 签名与 §2.2 导入语义；`get_wire/get_wires` 返回副本或明确只读契约；继续校验空 id/版本边界/非法字符全字符集 |
| Core 模型（只读访问，T-016 后） | 副本方案已落地并被测试覆盖；`_wires` 直接访问仍可绕过（GDScript 无强制私有，属约定） | `circuit_graph.gd:233-247`、`wire.gd:30-31`、`03-design.md:94` | 后续新增查询 API 同样返回副本；文档需明示「直接访问下划线字段属违约」；不依赖对象同一性 |
| Persistence / Services（`scripts/persistence/`、`scripts/services/`） | base64url 补位判断反导致合法作品码按长度概率失败（P1，测试单样本假绿）；自动 save_id 未回写文档 id；非 Object 入参触发脚本错误而非失败信封；03-design §4.3 签名/键名漂移。**2026-11-29 返工 1 已修复并复审**：40/40 多长度 round-trip、id 回写稳定、非 Object 返回失败信封、§4.3 与实现对齐；遗留：写入失败时 doc.id 已提前回写（P3） | `codec.gd:107-127`、`save_manager.gd:31-67`、`local_share_service.gd:17-26` | 作品码用例覆盖 payload 长度 mod 4 = 0/2/3；用多种 JSON 长度做 round-trip；公开 API 对任意 Variant 返回 `{ok,error}` 不抛错；逐项对照设计与实现的参数/字段；改动 id/持久化副作用时检查「失败路径是否已写入内存状态」 |
| Editor 视觉/元件栏（`component_view.gd`、`palette.gd`） | 端口派生与 `_draw()` 真实执行已验证；palette 同时提供「按下即信号」与引擎 `_get_drag_data` 两条拖拽入口 | `palette.gd:69-110`、`component_view.gd:164-181` | T-005 接入时只消费一条拖拽路径；新增视觉常量优先复用 `PixelStyle` 并补自动断言 |
