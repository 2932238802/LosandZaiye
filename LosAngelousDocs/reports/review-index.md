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
| Core 求值（`circuit_evaluator.gd`，T-003） | 真值表/悬空/断线/环/脏标记均真测；本次未发现 P1。高风险在接入契约：`evaluate_dirty` 不自动感知图变更，调用方漏 `mark_dirty` 会读旧值（探针复现）；收敛环不误标已验 | `circuit_evaluator.gd:59-118`、`249-254`；`evaluator_test.gd` | T-019 接入时逐条验收：开关/连线/删线后必须 `mark_dirty`；收敛环非振荡；SCC 下游顺序；补 400 导线性能用例 |
| Editor 画布/连线（`canvas.gd`、`wire_view.gd`、`undo_stack.gd`，T-005） | AC-002-1「不重叠」未实现（同格可叠元件）；编辑器页面未组装（Palette+Canvas 无场景引用）；`CANVAS_PADDING` 死常量、平移可把内容移出视口；桥间距 ≥32px 未实现。20 步撤销/点击命中/真实 drop 经探针通过 | `canvas.gd:30,203-219,438-451,616-636,839-847`、`wire_view.gd:111-157` | 下次先看放置占用检测、页面挂载、平移钳制数学；补画布级 20 步/点击/同格用例；文档同步 03 §2.3/§2.4 |
| UI 外壳/路由（`scripts/ui/`、`app_state.gd`，T-010） | AC-006-2 进入关卡端到端缺失（`level_play.tscn` 不存在）；Android 返回键/`set_quit_on_go_back(false)` 未测试；音量每次滑块 tick 同步写盘；`LevelCatalog` 与关卡资源双份元数据；Router 注释引用不存在的 D-014 内容 | `router.gd:16-22,91-96`、`level_select.gd:51-58`、`settings.gd:22-31`、`level_catalog.gd:8-9` | 接入玩法页时先建 `scenes/levels/level_play.tscn` 并挂画布/元件栏；补 Router 入树测试与 0/5、5/5 边界；音量保存改 `drag_ended`/防抖 |
| 文档一致性（需求/任务/设计/大脑） | 工作区给 01 追加 AC-002-9/10 但未升版/无变更历史/无 Doc 日志；04 头部与 AC-001-1 行过期；T-003 卡片引用不存在的 `logic_gate.gd`；大脑 §1/§5/§7 未同步；`assets/mockups/*` 非本批改动混在工作区 | `01-requirements.md:40-45`、`04-tasks.md:3,71,329`、`PROJECT_BRAIN.md:11,65,81-90`、`router.gd:16` | G2.5 前 Doc 补 R-002 变更历史与 G1 状态；Steward 同步大脑；提交前排除 mockups；新增 AC 必须与 01/04 矩阵同批更新 |
