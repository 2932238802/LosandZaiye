# 04 — 任务与追溯

> 维护者：Doc 建任务；Dev 只更新状态与追溯矩阵 ｜ 状态：G3 已接受（PG-1）/ PG-2 返工中 ｜ 最近更新：2026-11-29
> 任务状态只用：TODO / DOING / DONE / BLOCKED / DROPPED

## 任务总览

> **当前进行中**：T-011（APK 真机验证）
> **下一步**：T-050 → T-049 → T-048 → T-051 → T-052 → T-053 → T-054 → T-055 → T-038
> **阻塞**：无（T-011 环境已打通，真机 UAT 中）
> **当前门禁**：T-044 G3 评审
> **批次提交**：`e662af2`（PG-5b、T-027~T-031）；`d7e0d6c`（T-023/T-026/T-032/T-034/T-035 + APK）；`8f3f3e5`（T-037 全屏工作台）
> 当前门禁、并行组与阻塞以 `STATUS.md` 为准；改任务状态时，本表与下方任务卡必须同步。
> 派单时把对应行改为 `DOING` 并在这里写明负责人；完成后改 `DONE` 并更新备注。
> 备注里的 7 位十六进制是**交付该任务的 git commit 短哈希**（`git show <hash>` 可查看）；未提交任务不写。
> 「报告」列链接到 `reports/` 下的 Dev / Review 报告；多份时列最新主报告，完整证据在报告内。

| ID | 任务 | 状态 | 关联需求 | 规模 | 负责人 | 报告 | 备注（交付 commit / 说明） |
|---|---|---|---|---|---|---|---|
| T-001 | 建立 Godot 工程骨架与导出基线 | DONE | R-005 | M | Dev | [dev](reports/dev-2026-11-29-T-001-T-012.md) | `096eb34` |
| T-002 | 实现电路数据模型与序列化 | DONE | R-001/R-004 | M | Dev | [dev](reports/dev-2026-11-29-T-002.md) | `4a96c35` |
| T-003 | 实现信号求值引擎与环检测 | DONE | R-001 | M | Dev | [dev](reports/dev-2026-11-29-T-003.md) | G3 有条件通过 |
| T-004 | 实现元件栏与元件视觉 | DONE | R-001/R-002 | M | Dev | [dev](reports/dev-2026-11-29-T-004.md) / [review](reports/review-2026-11-29-T-004-T-009-T-016.md) | G3 有条件通过 |
| T-005 | 实现画布与连线交互 | DONE | R-002 | L | Dev | [dev](reports/dev-2026-11-29-T-005.md) | G3 有条件通过；求值接入转 T-019；场景装配转 T-020 |
| T-006 | 实现触屏手势与移动端适配 | DONE | R-002/R-005 | M | Dev | [dev](reports/dev-2026-11-29-T-006.md) | 单指/双指、安全区、切后台；真机待 UAT |
| T-007 | 实现关卡系统与真值表判定 | DONE | R-003 | M | Dev | [dev](reports/dev-2026-11-29-T-007.md) | 关卡加载/判定/解锁/玩法场景 |
| T-008 | 编写 5 个递进教学关内容 | DONE | R-003 | M | Dev | [dev](reports/dev-2026-11-29-T-008.md) | 5 关 JSON + 提示 + 真值表 |
| T-009 | 实现本地存档与作品码 | DONE | R-004 | M | Dev | [dev](reports/dev-2026-11-29-T-009-rework1.md) / [review](reports/review-2026-11-29-T-009-rework1.md) | G3 有条件通过（`AUTH-20261129-004`） |
| T-010 | 实现主菜单、关卡选择与设置 | DONE | R-006 | M | Dev | [dev](reports/dev-2026-11-29-T-010.md) | G3 有条件通过；AC-006-2 待 T-007 |
| T-011 | Android 导出与真机验证 | DOING | R-005 | M | Dev | — | JDK/SDK/模板已装；APK 产出，真机 UAT 进行中 |
| T-012 | 建立 headless 测试基线 | DONE | 全局质量 | S | Dev | [dev](reports/dev-2026-11-29-T-001-T-012.md) / [review](reports/review-2026-11-29-T-012-rework1.md) | `096eb34` |
| T-013 | 发布合规准备清单 | TODO | 发行约束 | S | Doc | — | 软著/版号/TapTap |
| T-014 | 建立明亮黑白灰像素视觉基线 | DONE | R-007 | M | Dev | [dev](reports/dev-2026-11-29-T-014.md) | `4a96c35` |
| T-015 | 补强测试运行器汇总层回归 | DONE | 测试基线 | S | Dev | [dev](reports/dev-2026-11-29-T-015.md) | `4a96c35` |
| T-016 | 电路模型只读访问与防御性拷贝 | DONE | 模型可靠性 | S | Dev | [dev](reports/dev-2026-11-29-T-016.md) | G3 有条件通过 |
| T-017 | 将记录文件迁入文档根 | DONE | 工作流目录 | S | Doc/Steward | — | check-docs 0/0；记录根已切换 |
| T-018 | 存档写入成功后再回写 doc.id | TODO | R-004 | S | Dev | — | 评审 P3-3 |
| T-019 | 画布接入求值器与视图绑定 | DONE | R-001/R-002 | M | Dev | [dev](reports/dev-2026-11-29-T-019.md) | 开关→电平/灯/导线颜色联动 |
| T-020 | 编辑器场景装配与元件不重叠 | DONE | R-002 | M | Dev | [dev](reports/dev-2026-11-29-T-020.md) | 场景装配 + 2×2 占位校验；GUI UAT 待人工 |
| T-021 | 元件视觉统一矩形（Godot） | DONE | R-007 | S | Dev | [dev](reports/dev-2026-11-29-T-021.md) | 六类统一矩形；GUI 观感待 UAT |
| T-022 | 移动端接入与触摸 release 修复 | DONE | R-005/R-002 | M | Dev | [dev](reports/dev-2026-11-29-T-022.md) | SafeArea、自动恢复、触摸清理；真机待 UAT |
| T-023 | 元件栏白名单过滤与可见拒绝提示 | DONE | R-003/R-002 | S | Dev | [dev](reports/dev-2026-11-30-T-023.md) / [review](reports/review-2026-11-30-T-023.md) | G3 有条件通过：L01 空栏提示、L02–L05 仅对应门、2211 断言 |
| T-024 | 教学节奏与自由模式引导 | DONE | R-003/R-006 | M | Dev | [dev](reports/dev-2026-11-29-T-024.md) | 毕业反馈、L06 半加器、沙盒种子 |
| T-025 | 导线双击删除与中点弯折 | DONE | R-002 | M | Dev | [dev](reports/dev-2026-11-29-T-025-rework1.md) / [review](reports/review-2026-11-29-T-025.md) | 返工 1：真实输入用例；手柄/双触已修 |
| T-026 | 求值绑定回归：撤销/整图载入视图刷新 | DONE | R-001 | S | Dev | [dev](reports/dev-2026-11-30-T-026.md) / [review](reports/review-2026-11-30-T-026.md) | G3 通过：视图层回归 81 断言；全量 2292/0 |
| T-027 | 跨桥实机可见性验证与修正 | DONE | R-002 | S | Dev | [dev](reports/dev-2026-11-29-T-027.md) / [review](reports/review-2026-11-29-T-027.md) | G3 通过：12px/16px；AC-002-14 截图验收 |
| T-028 | 导线手柄对齐 draw.io | DONE | R-002 | M | Dev | [dev](reports/dev-2026-11-30-T-028.md) / [review](reports/review-2026-11-30-T-028.md) | G3 通过：三类手柄、像素坐标、折返/穿模修复；2072 断言 |
| T-029 | 关卡页布局收口：元件栏与真值表 | DONE | R-006 | S | Dev | [dev](reports/dev-2026-11-30-T-029.md) / [review](reports/review-2026-11-30-T-029.md) | G3 有条件通过：44px 元件栏、真值表默认隐藏+目标按钮；真机待 T-011 |
| T-030 | 共线线段拖动合并 | DONE | R-002 | M | Dev | [dev](reports/dev-2026-11-30-T-030.md) / [review](reports/review-2026-11-30-T-030.md) | G3 有条件通过：4px 吸附、释放合并、撤销恢复、2139 断言 |
| T-031 | 关卡页去 PPT 化与自动判定 | DONE | R-003 | M | Dev | [dev](reports/dev-2026-11-30-T-031.md) / [review](reports/review-2026-11-30-T-031.md) | G3 通过：图标目标、二级文字、自动判定、2139 断言 |
| T-032 | 测试运行器解析失败假通过 | DONE | 全局质量 | S | Dev | [dev](reports/dev-2026-11-30-T-032.md) / [review](reports/review-2026-11-30-T-032.md) | G3 通过：坏脚本 EXIT=1、旧防线保持、2298 断言；_init 崩溃遗留 P2 |
| T-033 | UI 视觉打磨：极客感（交互式共创） | TODO | R-007 | M | Doc/Dev | — | 待用户交互式定方向；候选：暗底终端/PCB、等宽字体、状态灯、面板描边 |
| T-034 | 无限画布与适应内容控件 | DONE | R-002 | M | Dev | [dev](reports/dev-2026-11-30-T-034.md) / [review](reports/review-2026-11-30-T-034.md) | G3 通过：无限平移、Fit、右键拖拽、触摸 release 修复；2351 断言 |
| T-035 | 元件详情工作台：详情栏/备注/旋转/设置菜单 | DONE | R-002/R-004/R-006 | L | Dev | [dev](reports/dev-2026-11-30-T-035.md) / [review](reports/review-2026-11-30-T-035.md) | G3 通过：详情栏/备注/旋转/齿轮菜单/滚轮隔离；2601 断言 |
| T-036 | PC 构建与 Steam 上架准备 | TODO | R-005/R-008 | M | Dev | — | 暂缓：移动端主线后评估；Windows x64/Steam depot |
| T-037 | 移动端全屏工作台布局 | DONE | R-006 | L | Dev | [dev](reports/dev-2026-11-30-T-037.md) / [review](reports/review-2026-11-30-T-037.md) | G3 通过：全屏画布、48px 图标、右/下锚点、状态图标；2753 断言 |
| T-038 | 长按详情与真值表 | TODO | R-002 | M | Dev | — | AC-002-18/21：长按开详情、真值表内置、组合无表 |
| T-039 | 设计讨论：多选组合与多画布 | TODO | R-009 | M | Doc/Dev | — | 草案 R-009；用户要求之后讨论性能与数据模型 |
| T-042 | 调试构建默认解锁自由创作 | TODO | R-006 | S | Dev | — | AC-006-9：mobile debug 解锁、release 仍锁、--unlock-all |
| T-043 | 大文件拆解重构（设计先行） | TODO | R-010 | L | Dev | — | canvas.gd/level_play.gd/测试拆分；行为与 API 不变 |
| T-044 | 删除关卡目标图形行 | DONE | R-006 | S | Dev | [dev](reports/dev-2026-11-30-T-044.md) / [review](reports/review-2026-11-30-T-044.md) | G3 通过：GoalIcons 移除、Title 可悬停、2749 断言 |
| T-045 | 元件名称与键盘安全编辑 | DONE | R-002/R-004 | M | Dev | [dev](reports/dev-2026-11-30-T-045.md) / [review](reports/review-2026-11-30-T-045.md) | G3 通过：TYPE_n、名称小字、键盘预留、2913 断言；真机键盘待 UAT |
| T-046 | 常量/错误文案集中与注释规范 | TODO | R-010 | M | Dev | — | AC-010-4/5：scripts/common 常量、禁装饰分隔注释 |
| T-047 | 真全屏边距、工具栏外框、按钮放大 | DONE | R-006 | M | Dev | [dev](reports/dev-2026-11-30-T-047.md) / [review](reports/review-2026-11-30-T-047.md) | G3 通过：移动端 fractional、外框覆盖、52px、2990 断言 |
| T-048 | 导线详情与恢复默认折角 | TODO | R-002 | M | Dev | — | 线颜色/粗细/样式/名称、清空 waypoints |
| T-049 | 双击删除确认弹窗 | TODO | R-002 | S | Dev | — | 双击导线/删除先确认 |
| T-050 | 详情栏滚动容器与真机键盘可见 | TODO | R-006 | M | Dev | — | AC-006-12：避开顶栏、独立滚动、键盘不遮挡 |
| T-051 | 网格点颜色可调并默认加深 | TODO | R-007 | S | Dev | — | AC-007-8：设置持久化、默认深色 |
| T-052 | 单指空白拖动平移画布 | TODO | R-002 | S | Dev | — | AC-002-26：空白拖动 pan、轻点取消选择 |
| T-053 | 自由创造去标题与底部提示容器 | TODO | R-006 | S | Dev | — | AC-006-13：隐藏标题、提示容器、自动隐藏 |
| T-054 | 清空/重置按钮移到左上角 | TODO | R-006 | S | Dev | — | AC-006-14：左上角 52px，不占底部 |
| T-055 | 多根导线并行分离 | TODO | R-002 | M | Dev | — | AC-002-27：并行车道 ≥8px、不重叠/不穿体 |
| T-040 | 多选与组合元件（设计后） | TODO | R-009 | L | Dev | — | 待 T-039 设计；单击切换多选、≥1「组合」、命名、无真值表 |
| T-041 | 多画布与跨画布连接（设计后） | TODO | R-009 | L | Dev | — | 待 T-039 设计；画布列表、端口映射、独立画布 |

## 并行组

| 组 | 任务 | 前提 |
|---|---|---|
| PG-0 | T-001、T-012 | 已完成并通过 G3（有条件通过，P2 转 T-015） |
| PG-1 | T-002、T-014、T-015 | T-001/T-012 已提交；文件不相交 |
| PG-2 | T-004、T-009 | T-002、T-014 完成 |
| PG-2b | T-016 | T-002 完成；可与 PG-2 并行（只动 circuit_graph/wire 与模型测试） |
| PG-2c | T-003 | T-016 完成（模型 API 冻结后） |
| PG-3 | T-003、T-005、T-010 | T-002/T-004/T-014 完成 |
| PG-4 | T-006、T-007、T-011 | T-005、T-003、T-010 完成 |
| PG-5 | T-008、T-018、T-019、T-020、T-021、T-022、T-023、T-024、T-025、T-026、T-027、T-028、T-029、T-030、T-031、T-032、T-033、T-034、T-035、T-036、T-037、T-038、T-039、T-040、T-041、T-042 | T-007、T-009、T-005/T-003、T-004、T-006 完成 |

> 默认最多 3 个写代理并行；同一文件不得被两个任务同时修改。

## AC ↔ 验证追溯矩阵

| AC | 验证方式（自动化测试 / 手工步骤） | 对应任务 | 状态 |
|---|---|---|---|
| AC-001-1 | 手工：开关-灯连线切换 | T-003、T-004、T-019 | 求值层自动断言通过（`evaluator_test` 开关-灯/结果信号）；画布端到端：开关切换同一帧更新开关/灯视图与导线高电平（`canvas_test::test_switch_toggle_updates_levels_and_wire_within_frame`）；GUI 观感待 UAT |
| AC-001-2 | 自动化：AND 真值表 | T-003、T-012、T-019 | `evaluator_test` AND 真值表全组合通过；画布 AND 门输出与下游灯视图随输入更新（`canvas_test::test_gate_views_follow_evaluator`） |
| AC-001-3 | 自动化：OR/NOT/XOR 真值表 | T-003、T-012、T-019 | `evaluator_test` OR/NOT/XOR 真值表全组合通过；画布 OR/NOT/XOR 门输出与下游灯视图随输入更新（`canvas_test::test_gate_views_follow_evaluator`） |
| AC-001-4 | 自动化：删线后下游归零 | T-003、T-005、T-019 | `evaluator_test` disconnect/remove_wire 后下游归零通过；画布删线后同一帧下游灯/导线归零、重新连线恢复（`canvas_test::test_delete_wire_zeroes_downstream_views`）；GUI 观感待 UAT |
| AC-001-5 | 自动化/手工：同输入端口重复连接 | T-002、T-005 | 数据层拒绝重复入线（`core_model_test`）；编辑器按 §2.3 第 6 条替换旧线并给出失败原因（`canvas_test` 自动断言），提示文案待 UAT |
| AC-001-6 | 自动化：反馈环 50 轮内终止 | T-003、T-012、T-019 | `evaluator_test` 单 NOT 与 NOT+AND 环有限轮次终止、振荡标记通过；画布反馈环不卡死并给元件标红（`canvas_test::test_feedback_loop_marks_oscillating_without_hanging`） |
| AC-001-7 | 自动化：悬空输入默认低 | T-003、T-012、T-019 | `evaluator_test` 悬空输入默认低通过；画布删除入线后下游灯视图回落低电平（`canvas_test::test_delete_wire_zeroes_downstream_views`） |
| AC-002-1 | 手工：元件栏拖放 | T-004、T-005、T-020 | T-004 拖拽来源自动断言通过；画布引擎 drop 放置 + 32px 吸附实现（`canvas.gd`）；编辑器场景装配并绑定元件栏，拖入 AND 创建完整视图、端口完整、可连线（`canvas_test::test_editor_scene_binds_palette_and_drop_creates_full_component`）；2×2 同格/部分重叠放置与移动被拒绝并给出提示，不同格可放，固定元件预置占位生效（`test_same_cell_placement_rejected_and_different_cell_allowed`、`test_move_into_occupied_cell_rejected`、`test_preset_fixed_components_reserve_cells`）；真实拖放手感与 GUI 观感待 UAT |
| AC-002-2 | 手工：端口连线/空白取消 | T-005 | 连线/替换/反向拒绝自动断言通过（`canvas_test`）；空白取消与拖拽预览待手工 UAT |
| AC-002-3 | 手工：选择与删除 | T-005 | 删线、删元件连带删线自动断言通过（`canvas_test`）；点击选中高亮待 UAT |
| AC-002-4 | 手工：缩放平移边界 | T-005 | 缩放 0.5×–2.0× 钳制与平移钳制实现并自动断言缩放边界；实际平移手感待 UAT |
| AC-002-5 | 自动化：撤销栈 20 步 | T-005 | 自动断言通过（`canvas_test::test_undo_stack_caps_at_20_and_clears_redo`：封顶 20、20 步撤销/重做、新操作清空重做） |
| AC-002-6 | 真机：单指/双指手势 | T-006、T-022 | 自动断言手势分类（单指点击/拖元件/端口拖线、双指画布手势）、双指开始取消单指动作、端口优先与双指取消回位（`touch_input_test`）；T-022 补画布内按下、画布外移出/抬起仍上报 release 且清空触摸索引（`test_touch_release_outside_canvas_clears_pointer_and_commits`），切后台复位输入（`test_app_pause_resets_in_flight_input_and_saves_autosave`）；真机触屏手感待 T-011/UAT |
| AC-002-7 | 手工：缩放后端口热区 | T-005、T-006 | 自动断言 0.5×/2.0× 下屏幕热区均 ≥24px（`test_port_hotzone_scales_with_zoom`、`test_port_hotzone_stays_24px_after_zoom`）；0.5× 下端口可完成连线（`test_canvas_zoom_scaled_port_hotzone_drives_wire`）；真机点击手感待 T-011/UAT |
| AC-002-8 | 手工：两条导线交叉处跨桥、未误连 | T-005、T-025 | 跨桥方向纯函数（水平左右/垂直上下）与交叉插入、拓扑不变自动断言通过（`canvas_test`）；T-025 起手柄按逻辑线段计算，跨桥不增加手柄（`test_handle_count_ignores_cross_bridge_decorations`）；截图观感待 UAT |
| AC-002-9 | 手工：拖入 AND 与预置 AND 外观/端口一致 | T-004、T-005、T-020 | 拖入/预置/重建均走同一 `ComponentRegistry` + `ComponentView.setup`；自动断言拖入 AND 端口完整、64x64（`canvas_test`）；编辑器场景从元件栏拖入 AND 创建完整 `ComponentView` 并可连线（`test_editor_scene_binds_palette_and_drop_creates_full_component`）；屏幕外观一致与真实拖拽观感待 UAT |
| AC-002-10 | 手工/自动化：拖入元件可连线并参与求值，删除连带删线 | T-003、T-005、T-020、T-019 | 自动断言拖入元件完整端口、可连线、经 `CircuitEvaluator` 得真值（`canvas_test::test_dropped_components_full_ports_and_evaluate`）、删元件连带删线；编辑器场景从元件栏拖入开关与门并完成连线（`test_editor_scene_binds_palette_and_drop_creates_full_component`）；画布求值→视图联动：开关/门/灯/导线随求值更新（`test_switch_toggle_updates_levels_and_wire_within_frame`、`test_gate_views_follow_evaluator`）；手工 UAT 待人工 |
| AC-002-11 | 手工：双击导线删除并触发求值刷新 | T-025 | 自动化：鼠标双击导线删除、下游灯同帧回落、撤销/重做恢复（`canvas_test::test_mouse_double_click_wire_deletes_and_undo_restores`）；真实指针 press/release 双触（`apply_pointer_action`）：线段中点删除（`test_touch_double_tap_at_midpoint_deletes_wire`，手柄命中不吞双击）、非中点删除（`test_touch_double_tap_off_midpoint_deletes_wire`）、导线→空白→导线不误删（`test_wire_blank_wire_taps_do_not_delete`）；350ms 阈值（`test_touch_double_tap_wire_respects_interval_threshold`）；删线后求值刷新由 `test_waypoints_keep_color_binding_and_component_follow` 覆盖；真实鼠标/真机双触手感待 UAT |
| AC-002-12 | 手工：单击导线显示中点手柄，拖拽生成正交弯折 | T-025 | 自动化：`waypoints` 模型/存档/作品码 round-trip（`core_model_test::test_wire_waypoints_round_trip_and_validation`、`test_wire_waypoints_codec_round_trip`）；真实指针选中后视图显示每条逻辑线段一个中点手柄、点空白清空（`canvas_test::test_select_wire_via_pointer_shows_handles_and_blank_clears`，断言 `WireView.get_handles()`）；真实指针按下手柄→move→release 插入弯折点并撤销（`test_handle_drag_via_pointer_inserts_waypoint_and_undo`）；直接 API 插入/再拖移动同一弯折点/正交/撤销重做（`test_handle_drag_inserts_and_moves_waypoint_with_undo`）；带跨桥导线手柄数等于逻辑线段数（`test_handle_count_ignores_cross_bridge_decorations`）；弯折点变更不触发全量求值（`test_waypoint_change_does_not_trigger_full_evaluation`）；手柄观感与真机拖拽待 UAT |
| AC-002-13 | 手工：关卡元件栏按 allowed 过滤；禁止元件拖入有可见提示 | T-023 | G3 有条件通过：L01 空栏+「本关只需连线」、L02–L05 仅对应门、隐藏项不可拖、绕过 UI 拒绝并显示原因；`levels_test` 62 断言、`canvas_test` 7 断言；截图 `assets/uat-palette-filter-2026-11-30.png`；真机拖拽待 T-011 |
| AC-002-14 | 手工：实际画布正交交叉的跨桥可见性截图 | T-027 | G3 通过：`test_hop_direction_horizontal_and_vertical`（18）、`test_cross_bridge_inserted_without_topology_change`（10）、`test_cross_bridge_respects_hop_margin_boundary`（9，11/12/13px 边界）、`test_cross_bridge_skipped_for_collinear_overlap`（3）；UAT 截图 `assets/uat-hop-2026-11-29.png`（960×540 真实画布）；真机待 UAT |
| AC-002-15 | 手柄类型/拖动/双击删除的自动化与 GUI 截图 | T-028 | G3 通过：三类手柄/优先级/像素坐标/双击删弯折点/触屏；折返与左→右/右→左/同 x 穿模用例；全量 2072/0；截图 `assets/uat-handles-2026-11-30.png`、`uat-handles-step-2026-11-30.png`；真机触屏待 T-011 |
| AC-002-16 | 自动：共线合并/去冗余/撤销恢复 + GUI 截图 | T-030 | G3 有条件通过：4px 吸附/5px 保留、释放折叠、连续共线、零长重复、默认路由清空、单步撤销、触屏；`canvas_test` 9 用例/49 断言；UAT `assets/uat-merge-2026-11-30.png`；真机触屏待 T-011 |
| AC-002-17 | 自动：无限平移/空白网格/Fit/右键拖拽 + UAT | T-034 | G3 通过：远 pan 不钳制、空白区放置、Fit 按钮/F/Home、右键/中键真实 drag、触摸 release 修复；`canvas_test` 10 用例、`touch_input_test` 14 断言；UAT `assets/uat-infinite-canvas-2026-11-30.png`；真机待 T-011 |
| AC-002-18 | 自动：选中元件显示详情栏、空白隐藏、备注持久化 | T-035 | G3 通过：选中显示/空白/导线/Esc 隐藏；备注存档+作品码 round-trip；`component_inspector_test` 20 用例 213 断言、`core_model_test` 37 断言；截图 `assets/uat-inspector-2026-11-30.png` |
| AC-002-19 | 自动：四向旋转端口/导线/撤销/标签正向 | T-035 | G3 通过：0/90/180/270 端口坐标、导线重路由、命中、标签 rotation=0、撤销/重做/载入；UAT 90° 截图 |
| AC-002-20 | 自动：详情栏滚轮/触摸不穿透、Esc 只关面板 | T-035 | G3 通过：详情栏滚轮 zoom 不变、画布正常；触摸不 pan；菜单触摸屏蔽；Esc 提交备注后只关面板 |
| AC-002-21 | 自动：长按触发/移动取消/真值表内容/只读 | T-038 | 待验证 |
| AC-003-1 | 代码检查 + 新增一关不改核心 | T-007 | 自动化通过（`levels_test::test_level_def_loads_two_levels_from_json`：同一 LevelDef 解析 L01/L02 两份 JSON；`test_level_def_rejects_invalid_data` 覆盖未知元件/端口/表结构拒绝） |
| AC-003-2 | 手工：第 1 关自动判定 | T-008 | 正式 L01（`resources/levels/01_wire.json`，开关 A→灯 Y）结构加载与全组合判定自动化通过（`levels_test::test_real_levels_pass_truth_table_with_correct_circuit`、`test_real_levels_reject_wrong_circuit`）；GUI 真实拖拽与自动判定手感待 UAT 与 T-023 |
| AC-003-3 | 手工：5 关递进与提示 | T-008、T-024 | 5 关数据/递进自动化通过（`levels_test::test_real_teaching_levels_load_and_match_catalog`：L01→L05 顺序、allowed 递进 AND/OR/NOT/XOR、中文标题与提示、目录标题一致；`test_real_levels_pass_truth_table_with_correct_circuit` 逐关全组合通关）；T-024 补充 L01「只要一根线」与 L02–L05「先放门，再接线」提示断言（`test_l01_is_single_wire_and_teaching_hints_put_gate_first`）及 L05 后可选半加器（`test_half_adder_bonus_level_is_optional_and_passes`）；真实玩家按提示手工通关与 60 秒/总时长 UAT 待人工 |
| AC-003-4 | 自动化：真值表全组合 + 错误定位 | T-007、T-012 | 自动化通过（`levels_test::test_truth_table_checker_passes_all_combinations` 遍历 4 组合；`test_truth_table_checker_reports_row_expected_actual` 定位第 4 行、期望 1、实际 0 并含输入组合） |
| AC-003-5 | 手工：重启保留 / 全通解锁 | T-007、T-010 | 持久化与解锁边界自动化通过（`test_runner_completion_persists_and_reset_keeps_record` 重读进度文件；`test_free_play_unlock_boundary` 4/5 锁定、5/5 解锁）；主菜单置灰与真实重启 UAT 待人工 |
| AC-003-6 | 手工：关卡重置 | T-007 | 自动化通过（`test_runner_completion_persists_and_reset_keeps_record`：重置后图归零且进度仍在；`test_level_play_scene_loads_level_and_enforces_rules` 场景重置） |
| AC-003-7 | 自动：默认态只含短标题/目标图标，无说明句与时间限制 | T-031 | G3 通过：L02 探针标题「与门」、6 个目标图标、Hint/短语/真值表/Status 默认隐藏、无倒计时；UAT `assets/uat-level-gamefeel-2026-11-30.png` |
| AC-003-8 | 自动：满足真值表即通关、显示成功反馈，无需检查按钮 | T-031 | G3 通过：接线即通关/写进度/成功计数 1；错误静默；自由模式不触发；重置后可再次反馈；下一关 L02→L03、L05→关卡选择 |
| AC-004-1 | 自动化 + 手工：保存重启读取 | T-009 | 自动化通过（`persistence_test::test_save_load_round_trip`）；重启手工走查待 UAT |
| AC-004-2 | 自动化：作品码 round-trip（多长度） | T-009 | 自动化通过（`test_codec_round_trip` + `test_codec_round_trip_multiple_lengths`：40 例覆盖 payload 长度 mod 4 = 0/2/3，规范化与逐项还原） |
| AC-004-3 | 自动化：损坏码不崩溃 | T-009 | 自动化通过（`test_codec_damaged_rejected`：截断/CRC/篡改/非法格式） |
| AC-004-4 | 自动化：高版本拒绝 | T-002、T-009 | 数据层 + 存档/作品码读取均拒绝（`test_high_schema_version_save_rejected`、`test_codec_high_version_rejected`） |
| AC-004-5 | 代码检查：UI 依赖接口 | T-009 | `ShareService` + `LocalShareService` 就位（`test_local_share_service` 覆盖 publish/fetch/list）；UI 接入待 T-010 |
| AC-004-6 | 自动化：名称长度/非法字符 | T-002、T-009 | 数据层 + 存档/作品码入口拒绝（`test_name_and_author_limits`）；UI 提示待 T-010 |
| AC-004-7 | 自动：元件 note 存档/作品码 round-trip、旧档兼容 | T-035 | G3 通过：默认空/≤40/拒控制字符/旧档兼容；本地存档+作品码 round-trip；35 断言 |
| AC-005-1 | 手工：PC 全流程 | T-001 ~ T-010 | 工程可启动；完整流程待 T-002~T-010 |
| AC-005-2 | 真机：APK 安装完成第 1 关 | T-011 | 阻塞：本机缺 JDK / Android SDK / Godot 导出模板 / debug keystore，导出退出码 1、未产出 APK；T-006 触屏输入层已自动断言就绪（`touch_input_test`），APK 安装与真机完成第 1 关仍待 T-011 |
| AC-005-3 | 真机截图：16:9 / 20:9 | T-006、T-011、T-022 | 自动断言 16:9 全屏、20:9 两侧避让与四角内缩、超大/非法 insets 钳制（`test_safe_area_16_9_and_20_9`、`test_safe_area_rejects_invalid_and_oversized_insets`）；T-022 把 `SafeArea` 挂到主菜单/关卡选择/设置/关卡玩法四个场景，节点级断言 SafeArea 存在且用 `safe_area.gd`、根 Ctrl offset 内缩与 Background 反扩（`test_safe_area_applies_insets_to_scene_root_and_background`、`test_ui_and_play_scenes_mount_safe_area`）；20:9 实机截图待 T-011/UAT |
| AC-005-4 | 手工：飞行模式启动 | T-001、T-011 | 离线基线就位（无网络依赖）；完整验证待 T-011 |
| AC-005-5 | 真机：切后台恢复 | T-006、T-022 | 自动断言 `NOTIFICATION_APPLICATION_PAUSED` 经 SaveManager 存档画布、`restore_autosave()` 恢复元件/导线、进度复用 AppState/Progress 格式（`test_pause_save_and_restore_canvas`、`test_app_state_save_progress_uses_existing_format`）；T-022 玩法场景启动恢复自动存档并用固定 `freeplay` id（`test_free_play_entry_restores_autosave`）、明确「待加载关卡优先于自动存档」（`resolve_start_source` + `test_free_play_start_source_priority`）、切后台先复位未提交拖动/触摸索引再存档；真机切后台/回前台待 T-011/UAT |
| AC-006-1 | 手工：主菜单锁定态 | T-010、T-024 | 启动进入主菜单与自由创造 0/5 关锁定自动断言通过（`ui_flow_test`）；T-024 补充 5 关全通进入自由模式：一次性「装机完成」反馈、毕业标志持久化、种子电路 4 元件/2 线、可选目标与「清空」（`ui_flow_test::test_free_play_graduation_feedback_once_and_seed_circuit`）、未解锁拒绝（`test_free_play_requires_five_levels`）；置灰与提示观感待 UAT |
| AC-006-2 | 手工：关卡选择页 | T-010 | 5 关列表/状态/未解锁置灰自动断言通过（`ui_flow_test`）；进入已解锁关卡待 T-007 的玩法场景与 UAT |
| AC-006-3 | 手工：音量持久化 | T-010 | 音量读写、0~1 截断与重启保留自动断言通过（`ui_flow_test`）；滑块手感待 UAT |
| AC-006-4 | 手工：返回路径/Android 返回键 | T-010、T-011 | 页面路由/返回与主菜单不退出自动断言通过（`ui_flow_test`）；Android 真机返回键待 T-011 |
| AC-006-5 | 手工：版本号显示 | T-010 | 主菜单版本号来自 `application/config/version` 自动断言通过（`ui_flow_test`）；显示位置待 UAT |
| AC-006-6 | 自动：元素矩形不重叠 + 真值表默认隐藏/按钮切换 | T-029 | G3 有条件通过：`levels_test`（默认隐藏/按钮往返/6×44+5×4≤292/矩形不相交）、`ui_flow_test`（自由模式同一规则）、UAT 拼图 `assets/uat-level-layout-2026-11-30.png`；真机字体/安全区待 T-011 |
| AC-006-7 | 自动：右上角设置菜单返回主页/设置/关闭 | T-035 | G3 通过：齿轮/三项/返回主页/设置弹层/关闭/Esc；菜单打开隐藏 Fit、关闭恢复；触屏 ≥44px |
| AC-006-8 | 手工/自动：全屏画布、左方图标、右详情、右上系统按钮、浮层不穿透 | T-037 | G3 通过：960/1200 锚点断言 40、全屏截图、状态图标 43 断言；2753/0 |
| AC-006-9 | 自动/真机：调试构建默认解锁自由创作，正式仍锁 | T-042 | 待验证 |
| AC-006-10 | 自动/截图：默认无目标图形行，帮助/真值表仍可查 | T-044 | G3 通过：GoalIcons/HelpGoalIcons 移除；Title 可悬停 tooltip；帮助 Hint/真值表保留；UAT `assets/uat-no-goal-icons-2026-11-30.png`；2749/0 |
| AC-006-11 | 真机：无额外留白、工具栏外框、按钮 ≥52px | T-047 | G3 通过：真机 2664×1200 无黑边；外框 6/1/提示三态覆盖；工具/系统/菜单/底部 ≥52px；fractional 仅移动端；2990/0 |
| AC-006-12 | 真机：详情栏独立滚动、避开顶栏、键盘不遮挡 | T-050 | 待验证 |
| AC-006-13 | 截图/自动：自由创造无标题、提示容器自动隐藏 | T-053 | 待验证 |
| AC-006-14 | 截图/自动：重置/清空在左上角、底部无该按钮 | T-054 | 待验证 |
| AC-002-22 | 自动/截图：默认 TYPE_n、上方小字、名称持久化 | T-045 | G3 通过：O(1) 序号、label 保留、重启/作品码 round-trip、真实改名截图；9 用例/+138 断言；溢出边界已修 |
| AC-002-23 | 真机/自动：键盘打开时名称/备注输入不被遮挡 | T-045 | 机制通过：键盘预留纯函数/聚焦滚动/inset 380/428 夹取；桌面模拟截图；真机软键盘待 UAT |
| AC-002-24 | 自动/截图：导线详情/颜色粗细样式/恢复默认折角 | T-048 | 待验证 |
| AC-002-25 | 自动/截图：双击删除确认、取消不删 | T-049 | 待验证 |
| AC-002-26 | 自动/真机：单指空白拖动平移、轻点取消选择 | T-052 | 待验证 |
| AC-002-27 | 自动/截图：多导线并行车道 ≥8px、不重叠/不穿体 | T-055 | 待验证 |
| AC-004-8 | 自动：name 存档/作品码 round-trip、旧档兼容 | T-045 | G3 通过：旧档补默认名、空名保留、超长/控制字符拒绝；JSON/作品码 round-trip |
| AC-010-1 | 自动：产线脚本拆分后单文件 ≤600 行，API/行为不变 | T-043 | 待验证 |
| AC-010-2 | 自动：测试拆分后单文件 ≤800 行，运行器仍发现全部用例 | T-043 | 待验证 |
| AC-010-3 | 自动：拆分前后全量 0 失败、公共 API/节点路径不变 | T-043 | 待验证 |
| AC-010-4 | 自动/静态：常量与错误文案集中、无重复定义 | T-046 | 待验证 |
| AC-010-5 | 自动：GDScript 无装饰分隔注释 | T-046 | 待验证 |
| AC-009-1 | 自动：多选切换、组合入口/命名、组合无真值表 | T-040 | 待验证 |
| AC-009-2 | 自动：多画布跨画布连接求值 | T-041 | 待验证 |
| AC-009-3 | 自动：独立画布互不影响 | T-041 | 待验证 |
| AC-007-1 | 手工/配置检查：最近邻 + 整数缩放，截图放大无模糊 | T-001、T-014 | 自动断言通过（最近邻/整数缩放/浅底 #F4F5F2）；4× 截图视觉待 UAT |
| AC-007-2 | 手工：元件/导线/端口配色与描边 | T-004、T-014、T-019 | 调色板/描边常量自动断言通过；元件体/端口/类型色/电平色自动断言通过；导线高/低电平颜色随求值结果切换（`canvas_test::test_switch_toggle_updates_levels_and_wire_within_frame`）；屏幕观感待 UAT |
| AC-007-3 | 手工：UI 主题一致性 | T-010、T-014 | `theme.tres` 自动断言通过（主/次按钮、面板、文本）；页面走查待 T-010 与 UAT |
| AC-007-4 | 手工：网格对齐与 1× 直线锐利 | T-005、T-014 | 网格 32 常量与 2D 像素对齐配置自动断言通过；1× 直线视觉待 T-005 与 UAT |
| AC-007-5 | 手工：缩放保持最近邻 | T-005、T-014 | 最近邻过滤 + `msaa_2d=0` 自动断言通过；缩放视觉待 T-005 与 UAT |
| AC-007-6 | 手工：中文文本整数字号可读 | T-010、T-014 | 主题 Label 16px / 标题 32px 整数字号自动断言通过；中文可读性待 UAT |
| AC-007-7 | 手工：六类元件统一矩形体，仅色带/标签/端口数不同 | T-021 | `component_view_test::test_uniform_rectangular_body` 86 断言通过（六类 64×64 / 4 角点矩形轮廓 / 标签 / 端口数·编号 / 色带 / 描边 / 端口尺寸）；屏幕观感待 UAT |
| AC-007-8 | 自动/真机：网格点颜色可调、持久化、默认加深 | T-051 | 待验证 |

## 任务卡（详细）

### T-001 建立 Godot 工程骨架与导出基线（状态：DONE）

- 来源：CR-001 / R-005（v1）
- 关联需求：R-005 / AC-005-1、AC-005-4
- 目标：可启动的 Godot 4.7.2 2D 工程；目录结构、`project.godot`、`.gitignore`、占位主场景、Android debug 导出预设。
- 涉及文件/模块：`project.godot`、`.gitignore`、`scenes/main.tscn`、`scripts/`、`assets/`、`export_presets.cfg`。
- 前置依赖：无
- DoR：AC 可测 / 无依赖 / 目录决策已记录（03-design）/ 影响面已分析 / Godot 可执行文件可用 —— 满足
- 验证方式：`"D:/SOFT/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --quit` 退出码 0；编辑器可打开工程。
- 回归范围：无
- 发布/回滚：删工程即回滚
- 风险：Android 模板/SDK 未安装时导出预设只能先写配置，真机导出在 T-011 验证。
- 规模：M

### T-002 实现电路数据模型与序列化（状态：DONE）

- 来源：CR-001 / R-001、R-004（v1）
- 关联需求：R-001 / AC-001-5；R-004 / AC-004-1、AC-004-4、AC-004-6
- 目标：`CircuitGraph`（元件、端口、导线）、六类元件注册表、`to_dict/from_dict`（含 `schema_version`）、非法数据校验。
- 涉及文件/模块：`scripts/core/circuit_graph.gd`、`component_def.gd`、`port.gd`、`wire.gd`、`component_registry.gd`（元件 `.tres` 视觉资源归 T-004）。
- 前置依赖：T-001
- DoR：数据模型已在 03-design 固化 / 测试环境可用 / 影响面已分析 —— 满足
- 验证方式：headless 单元测试（T-012 提供 harness）：建模→序列化→反序列化 round-trip 相等；缺字段/错类型被拒绝。
- 完成证据（2026-11-29）：`tests/cases/core_model_test.gd` 11 个用例；headless 套件 198 断言全通过（退出码 0）。
- 回归范围：全部核心测试
- 发布/回滚：纯新增文件
- 风险：模型字段过早锁死；用版本号 + 兼容读取缓解。
- 规模：M

### T-003 实现信号求值引擎与环检测（状态：DONE）

- 来源：CR-001 / R-001（v1）
- 关联需求：R-001 / AC-001-1、AC-001-2、AC-001-3、AC-001-4、AC-001-6、AC-001-7
- 目标：事件驱动 + 脏标记求值；六种逻辑门；悬空输入默认低；反馈环有限轮次 + 振荡标记；求值结果发信号给视图。
- 涉及文件/模块：`scripts/core/circuit_evaluator.gd`、`logic_gate.gd`。
- 前置依赖：T-002
- DoR：求值语义（迭代 + 振荡定义）已记录在 03-design / 自动化测试可用 —— 满足
- 验证方式：headless 测试对六种元件遍历真值表；200 元件链式电路求值耗时 < 16ms（PC 参考值）；反馈环用例在 50 轮内终止。
- 完成证据（2026-11-29）：`tests/cases/evaluator_test.gd` 13 个用例 / 100 断言全通过；六类真值表、悬空默认低、断线归零、单 NOT 与 NOT+AND 环振荡标记、DAG 一轮（`get_round_count()==0`）、脏标记复用缓存；200 元件链式求值实测 3.6–9.8ms（< 16ms PC 参考，CI 阈值 100ms）。求值层只读 `CircuitGraph` 公开副本 API，无 UI/存盘依赖。
- 回归范围：R-001 全部 AC
- 发布/回滚：纯新增文件
- 风险：反馈环语义与玩家直觉不符；UI 明确标注振荡。
- 规模：M

### T-004 实现元件栏与元件视觉（状态：DONE）

- 来源：CR-001 / R-001、R-002（v1）
- 关联需求：R-001 / AC-001-1；R-002 / AC-002-1
- 目标：六种元件的可视化节点（程序化绘制）、端口标记、高/低电平配色、元件栏（可拖拽来源）。
- 涉及文件/模块：`scenes/editor/component_view.tscn`、`scripts/editor/component_view.gd`、`scenes/editor/palette.tscn`、`scripts/editor/palette.gd`、`resources/theme/`。元件类型由 `ComponentRegistry` 程序化注册，**不建 `resources/components/*.tres`**（D-007）。
- 前置依赖：T-001、T-014
- DoR：视觉规范（配色/尺寸/端口热区）已记录 / 影响面已分析 —— 满足
- 验证方式：PC 运行肉眼验收；截图对照 03-design 视觉规范。
- 完成证据（2026-11-29）：`tests/cases/component_view_test.gd` 7 个用例；headless 套件 7 文件 506 断言全通过（退出码 0）；临时绘制自检确认六类 `_draw()` 与元件栏绘制无脚本错误（自检文件已删除）。PC/GUI 观感与 UAT 截图仍未验证。
- 回归范围：无
- 发布/回滚：纯新增文件
- 风险：程序化绘制在低端机上的绘制开销；批量绘制合并。
- 规模：M

### T-005 实现画布与连线交互（状态：DONE）

- 来源：CR-001 / R-002（v1）
- 关联需求：R-002 / AC-002-1、AC-002-2、AC-002-3、AC-002-4、AC-002-5、AC-002-7、AC-002-8、AC-002-9、AC-002-10
- 目标：网格画布、元件拖放、端口拖拽连线（吸附 + 预览）、选择/删除、画布平移缩放、撤销重做；交叉导线按 03-design §2.4 绘制跨桥；元件栏拖入创建与预置元件同构的完整实例（完整端口、可连线、可求值）。
- 涉及文件/模块：`scenes/editor/canvas.tscn`、`scripts/editor/canvas.gd`、`wire_view.gd`、`selection.gd`、`undo_stack.gd`。
- 前置依赖：T-002、T-004
- DoR：交互规格已在 03-design / 测试环境可用 —— 满足
- 验证方式：PC 手工操作全部 AC；GTD（headless）验证撤销栈与图结构一致；构造水平与垂直两种交叉导线，截图确认跨桥方向正确、无回穿、且未误连。
- 回归范围：R-001 求值不受影响
- 发布/回滚：纯新增文件
- 风险：撤销栈与模型双写不一致；以模型快照为唯一真相。
- 已知事项（T-004 遗留，接入时收敛）：`palette.gd` 当前同时提供「左键按下即发 `request_drag` 信号」与「引擎 `_get_drag_data`」两条拖拽入口；T-005 只消费其中一条（推荐引擎拖拽 + drop），避免单击即拖拽或重复预览。
- 实现：画布 `EditorCanvas`（32px 网格、引擎 drop 放置、元件拖动、端口 24px 吸附、输出→输入连线与替换、选择/删除、0.5×–2.0× 缩放、中/右键平移、基于图快照的 20 步撤销/重做）；`WireView` 实时跟随端口并按 §2.4 画跨桥（水平上下跨 / 垂直左右跨、背景光晕、不改拓扑）；`CanvasSelection` 选中状态；`EditorUndoStack` 快照栈。另补 `CircuitGraph.move_component` / `set_component_state` 两个公开方法（画布拖动与开关切换）。
- 证据：`tests/cases/canvas_test.gd`（11 用例，含拖入元件完整端口/可求值）与 `tests/cases/core_model_test.gd::test_move_and_switch_state_api` 自动断言通过；全量 `用例文件 10 / 断言 1097 / 失败 0`，退出码 0。
- 规模：L

### T-006 实现触屏手势与移动端适配（状态：DONE）

- 实现状态：开发完成（G2，2026-11-29）；任务总览表由 Doc 维护，待其同步后置 DONE。

- 来源：CR-001 / R-002、R-005（v1）
- 关联需求：R-002 / AC-002-6；R-005 / AC-005-2、AC-005-3、AC-005-5
- 目标：统一输入抽象（鼠标/触摸）；单指拖拽、双指缩放平移；安全区；切后台恢复。
- 涉及文件/模块：`scripts/editor/input_router.gd`、`scripts/ui/safe_area.gd`、`scripts/editor/canvas.gd`、`scripts/autoload/app_state.gd`、`tests/cases/touch_input_test.gd`；`project.godot` 显示/输入基线未改。
- 前置依赖：T-005
- DoR：手势冲突规则已记录 / Android 设备可用 —— 满足
- 验证方式：Android 真机完成第 1 关；20:9 机型截图检查安全区。
- 回归范围：PC 鼠标路径
- 发布/回滚：配置可回退
- 风险：手势冲突（拖元件 vs 平移画布）；用长按/端口起手判定。
- 完成证据（2026-11-29）：`InputRouter` 把鼠标与原始触摸归一为 press/move/release/cancel/gesture_*，忽略触摸模拟鼠标（device=-1）避免重复；起手优先级端口 > 元件 > 导线，双指开始先发 cancel 取消单指连线预览/拖动；端口屏幕热区在 0.5×/1×/2× 均 ≥24px。`EditorCanvas` 统一消费指针动作，双指以中心平移 + 距离比缩放，取消拖动时元件回起手格。`SafeArea` 纯函数计算 16:9 / 20:9 安全矩形并支持 DisplayServer 安全区换算。`NOTIFICATION_APPLICATION_PAUSED` 经 `SaveManager` 自动存档画布、经 `AppState.save_progress()` 保存进度，`restore_autosave()` 可恢复。`touch_input_test` 14 用例覆盖上述可测部分；全量 headless `用例文件 12 / 断言 1276 / 失败 0`（退出码 0），冒烟退出码 0。真机触屏、APK 安装与 20:9 实机安全区仍待 T-011/UAT。
- 规模：M

### T-007 实现关卡系统与真值表判定（状态：DONE）

- 来源：CR-001 / R-003（v1）
- 关联需求：R-003 / AC-003-1、AC-003-2、AC-003-4、AC-003-5、AC-003-6
- 目标：关卡定义加载、允许元件限制、真值表全组合判定、错误定位提示、通关持久化与解锁。
- 涉及文件/模块：`scripts/levels/level_def.gd`、`level_runner.gd`、`truth_table_checker.gd`、`scripts/persistence/progress.gd`。
- 前置依赖：T-002、T-003
- DoR：关卡 JSON schema 已记录 / 测试数据可用 —— 满足
- 验证方式：headless 用 5 个关卡数据跑判定；错误用例返回具体组合。
- 回归范围：存档读写
- 发布/回滚：纯新增文件
- 风险：判定与玩家搭建的输入端口映射不一致；关卡定义显式绑定输入/输出元件 ID。
- 完成证据（2026-11-29）：新增 `scripts/levels/{level_def,level_runner,truth_table_checker,level_play}.gd`、`scenes/levels/level_play.tscn`、`tests/cases/levels_test.gd` 与 `tests/fixtures/levels/` 两份测试关卡；`canvas.gd` 增加整图载入与关卡规则（固定元件不可删、`allowed_components` 白名单）。`levels_test` 7 用例覆盖 JSON 加载/拒绝、全组合通过、失败行号-期望-实际定位、通关持久化、重置保留记录、4/5 与 5/5 解锁、玩法场景加载与规则限制（T-007 自身 103 断言）；同批全量 headless `用例文件 12 / 断言 1276 / 失败 0`（退出码 0，含并行 T-006 新增用例）；冒烟与 `level_play` 场景启动退出码 0。判定在电路副本上进行，不改变玩家画布开关；正式 5 关内容与文案仍归 T-008。GUI 观感、真实拖拽与真机 UAT 未验证。
- 规模：M

### T-008 编写 5 个递进教学关内容（状态：DONE）

- 来源：CR-001 / R-003（v1）
- 关联需求：R-003 / AC-003-3、AC-003-2
- 目标：① 导线点灯 ② AND ③ OR ④ NOT ⑤ XOR 的关卡 JSON、中文提示、目标真值表展示。
- 涉及文件/模块：`resources/levels/01_wire.json` ~ `05_xor.json`、文案表。
- 前置依赖：T-007
- DoR：每关目标真值表与允许元件已定 / 判定器可用 —— 满足
- 验证方式：人工按提示通关；判定器 100% 通过。
- 完成证据（2026-11-29）：新增 `resources/levels/01_wire.json` ~ `05_xor.json`（L01 只连线、L02 AND、L03 OR、L04 NOT、L05 XOR；中文标题/提示，goal 真值表覆盖 2^n 全组合）；`level_catalog.gd` 已固定 5 关标题/顺序且与关卡文件一致，未改 UI 结构。`levels_test` 新增 3 用例（结构/目录一致 56 断言、正确电路全组合 30 断言、未搭/错误电路失败 35 断言），同批全量 headless `用例文件 12 / 断言 1520 / 失败 0`（退出码 0，含并行 T-020/T-021 新增断言），冒烟退出码 0。真实玩家拖拽通关 UAT 未做。
- 回归范围：无
- 发布/回滚：数据文件可替换
- 风险：难度跳跃；每关只引入一个新概念。
- 规模：M

### T-009 实现本地存档与作品码导入导出（状态：DONE）

- 来源：CR-001 / R-004（v1）
- 关联需求：R-004 / AC-004-1、AC-004-2、AC-004-3、AC-004-4、AC-004-5、AC-004-6
- 目标：命名存档列表、保存/读取；作品码（版本 + 校验）；导入校验与错误提示；`ShareService` 接口 + `LocalShareService`。
- 涉及文件/模块：`scripts/persistence/save_manager.gd`、`codec.gd`、`scripts/services/share_service.gd`、`local_share_service.gd`。
- 前置依赖：T-002
- DoR：编码格式已在 03-design / 测试环境可用 —— 满足
- 验证方式：round-trip 测试；损坏码用例；跨目录（模拟另一设备）导入。
- 完成证据（2026-11-29）：`tests/cases/persistence_test.gd` 12 个用例 151 断言全通过；全量套件 7 文件 506 断言全通过（退出码 0）。返工 1（G3 P1/P2）后：base64url 补位按 `len % 4` 修正（新增 40 例覆盖余数 0/2/3 全部 round-trip）；自动 `save_id` 回写文档与存档，同一存档重复保存不新增条目；非 Object 入参返回 `{ok:false,error}` 失败信封；全量套件 7 文件 792 断言 0 失败。
- 回归范围：关卡进度存档
- 发布/回滚：存档路径隔离，删除即回滚
- 风险：`user://` 路径在导出包中的写入权限；用 Godot 标准用户目录。
- 规模：M

### T-010 实现主菜单、关卡选择与设置（状态：DONE）

- 来源：CR-001 / R-006（v1）
- 关联需求：R-006 / AC-006-1 ~ AC-006-5
- 目标：页面路由、锁定态、音量设置持久化、返回键处理、版本号。
- 涉及文件/模块：`scenes/ui/main_menu.tscn`、`level_select.tscn`、`settings.tscn`、`scripts/ui/router.gd`。
- 前置依赖：T-001、T-014；与 T-007 的解锁状态对接
- DoR：导航图已记录 / 影响面已分析 —— 满足
- 验证方式：PC 手工走查全部入口与返回；Android 返回键。
- 完成证据（2026-11-29）：新增 `scripts/ui/{main_menu,level_select,settings,router,level_catalog}.gd`、`scripts/autoload/app_state.gd`、`scenes/ui/{main_menu,level_select,settings}.tscn`、`tests/cases/ui_flow_test.gd`；`project.godot` 注册 `AppState`/`Router` autoload 并把启动场景切到主菜单。`ui_flow_test` 9 个用例覆盖路由/返回、主菜单不退出、0/5 关锁定、音量读写截断、版本号与 5 关列表；全量 headless 套件 9 文件 991 断言 0 失败（退出码 0）；冒烟与三个 UI 场景分别启动均退出码 0。GUI 观感与 Android 真机返回键仍待人工 UAT。
- 回归范围：无
- 发布/回滚：纯新增文件；启动场景改指 `scenes/ui/main_menu.tscn`，回退改回 `scenes/main.tscn` 即可
- 风险：与 T-007 的进度接口耦合；先按接口编程。
- 规模：M

### T-011 Android 导出与真机验证（状态：DOING）

- 来源：CR-001 / R-005（v1）
- 关联需求：R-005 / AC-005-2
- 目标：Android debug APK 构建、图标/启动画面、横屏锁定、安全区、真机安装运行。
- 涉及文件/模块：`export_presets.cfg`、`assets/icons/`、`project.godot`（display/window）。
- 前置依赖：T-001、T-010（可选 T-006）
- DoR：Android SDK/JDK 路径可用 / keystore（debug）就绪 —— **不满足（2026-11-29 探测）**：本机无有效 JDK（`JAVA_HOME` 未设、`java`/`keytool` 不存在）、无 Android SDK（`ANDROID_HOME`/`ANDROID_SDK_ROOT` 未设，所需 `platform-tools`/`build-tools`/`adb`/`apksigner` 均缺失）、Godot 导出模板目录为空（缺 `android_debug.apk`/`android_release.apk`）、无 debug keystore。
- 验证方式：`godot --headless --export-debug "Android" build/android/game.apk`；真机安装并完成第 1 关。
- 回归范围：PC 构建
- 发布/回滚：删除导出产物
- 风险：导出模板缺失；需在 G1 后确认本机 Android 环境。
- 完成证据（2026-11-29）：`export_presets.cfg` 已细化（包名 `com.losandzaiye.game`、版本 `0.1.0`、`arm64-v8a` + `armeabi-v7a`、无自定义权限、默认 debug keystore）；横屏沿用 `project.godot` `display/window/handheld/orientation=0`，未改显示/输入基线；`assets/icons/` 为空，暂用引擎默认图标占位。导出命令退出码 1，`build/android/` 未产出 APK；PC 冒烟退出码 0、核心/画布/求值/存档/UI 用例全通过（详见 `reports/dev-2026-11-29-T-011.md`）。
- 阻塞：本机 Android 导出环境缺失（JDK / Android SDK / 导出模板 / debug keystore）。需用户提供 JDK 与 Android SDK 路径、安装 Godot 4.7.2 导出模板后复跑导出与真机 UAT。
- 规模：M

### T-012 建立无第三方依赖的 headless 测试基线（状态：DONE）

- 来源：CR-001 / 全局质量
- 关联需求：支撑 AC-001-2、AC-001-3、AC-003-4、AC-004-1 的自动化
- 目标：`tests/run_tests.gd` 自建极简断言/用例运行器；`--headless --script` 可跑；退出码非 0 表示失败。
- 涉及文件/模块：`tests/run_tests.gd`、`tests/runner_judge.gd`、`tests/test_case.gd`、`tests/cases/*_test.gd`、`tests/fixtures/`。
- 前置依赖：T-001
- DoR：运行命令已写入 PROJECT_BRAIN / 不引入外部依赖 —— 满足
- 验证方式：`"D:/SOFT/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script tests/run_tests.gd` 退出码 0。
- 返工 1（2026-11-29，G3 P1）：运行器把「零断言 / 未调用 done()」判为失败（`tests/runner_judge.gd`），用例发现改为 `tests/cases/*_test.gd`，新增运行器自检用例；负向探针退出码 1，正式套件退出码 0。
- 回归范围：无
- 发布/回滚：纯新增文件
- 风险：Godot headless 的 `--script` 与节点生命周期差异；用 `SceneTree` 脚本模式。
- 规模：S

### T-013 发布合规准备清单（软著 / 版号 / TapTap 材料）（状态：TODO）

- 来源：CR-001 / 发行约束
- 关联需求：无代码 AC；支撑 CR-001「TapTap 中国大陆首发」
- 目标：软著申请材料清单、游戏版号申请前提与时间线、TapTap 上架材料、隐私政策草案、实名/防沉迷要求说明。
- 涉及文件/模块：`LosAngelousDocs/` 外？→ 仅文档根已登记路径内的 `03-design.md` 附录或独立报告；不新增未登记路径。
- 前置依赖：无
- DoR：无需代码；用户提供主体资质信息
- 验证方式：Doc 产出清单，用户确认；提交主体另行办理。
- 回归范围：无
- 发布/回滚：文档
- 风险：版号周期不可控；v0.1 不阻塞开发。
- 规模：S

### T-014 建立像素卡通视觉基线（状态：DONE）

- 来源：CR-001 / R-007（v1）
- 关联需求：R-007 / AC-007-1 ~ AC-007-6
- 目标：明亮浅底（`#F4F5F2`）、整数缩放、最近邻过滤；黑白灰主色（白元件体 + 黑描边 + 深色文字），彩色只作状态/类型提示；统一 `theme.tres`（按钮/面板/文本像素化）；网格 32px 对齐。
- 涉及文件/模块：`project.godot`（渲染/拉伸/过滤）、`resources/theme/theme.tres`、`scripts/ui/pixel_style.gd`（调色板常量）。
- 前置依赖：T-001
- DoR：调色板与尺寸已在 03-design §6 固化 / 影响面已分析 —— 满足
- 验证方式：PC 截图放大 4 倍检查无模糊；对照 03-design §6 色板；UI 走查。
- 回归范围：无
- 发布/回滚：配置与主题可回退
- 风险：整数缩放在非 16:9 机型出现黑边；用 `expand` + 安全区缓解。
- 规模：M

### T-015 补强测试运行器汇总层回归防护（状态：DONE）

- 来源：CR-001 / Review P2（`reports/review-2026-11-29-T-012-rework1.md`）
- 关联需求：支撑 AC-001-2、AC-001-3 的测试基线可信度
- 目标：为 `tests/run_tests.gd` 的「结构失败 → `_total_failures` → 退出码」汇总层增加回归用例；变异测试删除汇总计数行时必须被自检捕获。
- 涉及文件/模块：`tests/run_tests.gd`、`tests/cases/runner_self_test.gd`（或新增 `runner_aggregation_test.gd`）。
- 前置依赖：T-012
- DoR：P2 已记录 / 变异验证方法明确 —— 满足
- 验证方式：变异测试——删除汇总计数两行后正式套件应失败（退出码 1）；恢复后应通过（退出码 0）。
- 回归范围：测试运行器
- 发布/回滚：测试文件可回退
- 风险：自检若与运行器实现耦合过深，后续重构易误报。
- 规模：S

### T-016 电路模型只读访问与防御性拷贝（状态：DONE）

- 来源：CR-001 / Review P2-3（`reports/review-2026-11-29-T-002-T-014-T-015.md`）
- 关联需求：不直接对应 AC；提升 AC-001-5 / AC-004-1 的模型可靠性
- 目标：`get_wire()` / `get_wires()` 不返回内部可变 `Wire`；返回副本、只读视图或快照 API，外部无法绕过 `connect_ports` / `disconnect_ports` 校验。
- 涉及文件/模块：`scripts/core/circuit_graph.gd`、`scripts/core/wire.gd`、`tests/cases/core_model_test.gd`。
- 前置依赖：T-002
- DoR：P2-3 已记录 / 现有模型测试可用 —— 满足
- 验证方式：外部修改返回值后原图不变；绕过校验的写入用例被拒绝；全量测试 0 失败。
- 回归范围：Core 模型、T-003 求值入参
- 发布/回滚：纯内部 API 调整
- 风险：若返回副本，调用方需改为按快照读取；在 T-003/T-005 接入前完成成本最低。
- 规模：S

### T-017 将记录文件迁入文档根 `LosAngelousDocs/`（状态：DONE）

- 来源：用户 2026-11-29 要求
- 目标：把 `PROJECT_BRAIN.md`、`AUTHORIZATIONS.md`、`WORKLOG.md` 从项目根迁入 `LosAngelousDocs/`；同步更新 `AGENTS.md`、`CLAUDE.md`、`STATUS.md`、`DOCS_CONTRACT.md` 与文档内引用路径；`STATUS.md` 记录根写「文档根」。
- 前置依赖：当前 G3 评审结束（避免评审期间 WORKLOG 分裂）。
- DoR：用户已确认目录变更 / check-docs 支持文档根布局 —— 满足
- 验证方式：`check-docs LosAngelousDocs --project-root .` 0 ERROR / 0 WARN；`workflow-status.sh` 显示「记录根：LosAngelousDocs」；`finish-report.sh --project-root` 写入文档根；全量测试 792 断言 / 0 失败。
- 回归范围：文档与工作流脚本调用路径
- 发布/回滚：文件移动可回滚
- 风险：无（skill 默认已同步改为文档根）
- 规模：S

### T-018 存档写入成功后再回写 `doc.id`（状态：TODO）

- 来源：CR-001 / Review P3-3（`reports/review-2026-11-29-T-009-rework1.md`）
- 关联需求：R-004 / AC-004-1
- 目标：`SaveManager` 在文件写入成功后才把生成的 `save_id` 写回对象；保存失败时对象保持原状，不出现“有 id 但没存上”。
- 涉及文件/模块：`scripts/persistence/save_manager.gd`、`tests/cases/persistence_test.gd`。
- 前置依赖：T-009
- DoR：P3-3 已记录 / 现有持久化用例可用 —— 满足
- 验证方式：注入写入失败，断言对象 `id` 未变、无残留文件；成功路径仍回写。
- 回归范围：存档/作品码
- 发布/回滚：内部顺序调整
- 风险：低
- 规模：S

### T-019 画布接入求值器与视图绑定（状态：DONE）

- 状态说明：开发完成（G2，2026-11-29），待评审；总览表由 Doc 维护，DOING→DONE 由 Doc 同步。

- 来源：T-005 报告未验证项（`reports/dev-2026-11-29-T-005.md`）
- 关联需求：R-001 / AC-001-1；R-002 / AC-002-10
- 目标：画布实例化 `CircuitEvaluator`，在 `graph_changed`/开关切换后求值，把元件电平、灯亮灭、导线颜色回写到 `ComponentView` / `WireView`；振荡状态标红。
- 涉及文件/模块：`scripts/editor/canvas.gd`、`component_view.gd`、`wire_view.gd`、`scripts/core/circuit_evaluator.gd`。
- 前置依赖：T-003、T-005
- DoR：求值 API 与画布信号已就绪 / 测试环境可用 —— 满足
- 验证方式：开关切换后 1 帧内视图更新；删除导线后下游归零；振荡元件标红；全量测试 0 失败。
- 回归范围：Core 求值、Editor 视图
- 发布/回滚：新增绑定层，可回退
- 风险：每帧求值导致性能问题；只在图变更/开关切换时求值。
- 完成证据（2026-11-29）：画布 `ensure_ready` 实例化唯一 `CircuitEvaluator` 并订阅自身 `graph_changed`（放置/移动提交/连线/删线/开关切换/撤销重做/整图载入），标脏后 `evaluate_dirty()` 一次，空闲帧命中缓存不重算（`get_evaluation_count()` 可验证）。元件电平经 `signal_evaluated` 回写 `ComponentView.set_level`，导线高/低由结果字典 `get_value(源元件, 源端口)` 回写 `WireView`，振荡元件用 `set_oscillating` 红色边框提示。`editor.tscn` / `level_play.tscn` 复用 `canvas.tscn` 自动获得绑定；关卡判定 `TruthTableChecker` 仍在图副本上求值，不污染玩家画布。新增 `canvas_test` 用例：开关切换同帧更新、删线下游归零并重连恢复、AND/OR/NOT/XOR 门视图联动、反馈环标红不卡死、空闲缓存/变更重算、编辑器与关卡场景绑定、判定副本隔离。全量 `用例文件 12 / 断言 1570 / 失败 0`（退出码 0），冒烟退出码 0。GUI 颜色观感与真机 UAT 未验证。
- 规模：M

### T-020 编辑器场景装配与元件不重叠（状态：DONE）

- 来源：CR-001 / Review PG-3 P2-1/P2-2（`reports/review-2026-11-29-T-003-T-005-T-010.md`）
- 关联需求：R-002 / AC-002-1、AC-002-9、AC-002-10
- 目标：新增编辑器场景同时挂载 Palette 与 Canvas 并调用 `bind_palette`；拖入/移动时禁止同一网格叠加（或自动推开），补测试。
- 实现：`scenes/editor/editor.tscn` + `scripts/editor/editor.gd` 装配 Palette/Canvas/StatusLabel 并绑定；`CircuitGraph` 提供 `get_component_cells` / `is_cell_occupied` / `can_place_at`（2×2 占位）；Canvas 在放置/移动/拖动前拒绝重叠并发出 `placement_rejected`，编辑器状态栏显示提示；`load_graph` 预置元件不受占位校验拦截但计入占用。采用「拒绝 + 可见提示」，未做自动推开（任务允许二选一）。
- 涉及文件/模块：`scenes/editor/editor.tscn`、`scripts/editor/canvas.gd`、`palette.gd`、`scripts/core/circuit_graph.gd`、`tests/cases/canvas_test.gd`。
- 前置依赖：T-004、T-005
- DoR：P2-1/P2-2 已记录 / 现有画布与元件栏可用 —— 满足
- 验证方式：打开编辑器场景，从元件栏拖 AND 到画布可创建；同格二次放置被拒绝或推开；全量测试 0 失败。
- 回归范围：Editor 画布、元件栏
- 发布/回滚：新增场景与校验
- 风险：不重叠规则可能影响关卡预置布局，需允许预置元件固定占位。
- 规模：M

### T-021 元件视觉统一矩形（Godot）（状态：DONE）

- 来源：用户反馈 / D-015（`05-decisions.md` §D-015）
- 关联需求：R-007 / AC-007-7
- 目标：`ComponentView` 六类元件统一 64×64 矩形体，仅顶部色带、标签、端口数量/编号不同；移除 D 形/三角/盾形路径；更新 `component_view_test`。
- 涉及文件/模块：`scripts/editor/component_view.gd`、`tests/cases/component_view_test.gd`、`resources/theme/theme.tres`。
- 前置依赖：T-004
- DoR：D-015 已记录 / 现有元件视图测试可用 —— 满足
- 验证方式：六类 body 均为矩形；端口数量与 `ComponentDef` 一致；选中/错误/电平平色不退化；全量测试 0 失败。
- 交付记录：六类元件仅保留 64×64 白底 + 2px 黑描边 + 顶部 10px 类型色带，标签 SW/LAMP/AND/OR/NOT/XOR，端口输入/输出编号 "1".."n"；开关拨片与灯亮指示改为内部小方块，异形 `draw_polyline`/`draw_arc` 轮廓全部移除。
- 验证结果：冒烟 EXIT=0；全量 12 文件 / 1520 断言 / 0 失败；`component_view_test::test_uniform_rectangular_body` 86 断言通过。报告 `reports/dev-2026-11-29-T-021.md`。
- 回归范围：Editor 元件视图、T-005 画布
- 发布/回滚：视图层替换
- 风险：低
- 规模：S

### T-022 移动端接入与触摸 release 修复（状态：DONE）

- 来源：CR-001 / Review PG-4 P2-1/P2-2/P2-3（`reports/review-2026-11-29-T-006-T-007-T-011.md`）
- 关联需求：R-005 / AC-005-3、AC-005-5；R-002 / AC-002-6
- 目标：把 `SafeArea` 挂载到 UI/玩法场景；启动调用 `restore_autosave()`；修复画布内按下、画布外抬起导致触摸索引残留的问题。
- 涉及文件/模块：`scripts/ui/safe_area.gd`、`scripts/editor/canvas.gd`、`scripts/editor/input_router.gd`、`scenes/levels/level_play.tscn`、`tests/cases/touch_input_test.gd`。
- 前置依赖：T-006、T-007
- DoR：P2-1/2/3 已记录 / 现有触摸与安全区工具可用 —— 满足
- 验证方式：20:9 场景安全区生效；启动恢复自动存档；画布内外抬起不残留触摸索引；全量测试 0 失败。
- 回归范围：Editor 输入、UI 安全区、自动存档
- 发布/回滚：接入层，可回退
- 风险：恢复自动存档与关卡初始状态可能冲突，需明确优先级。
- 规模：M
- 完成证据（2026-11-29，工作区未提交）：
  - 安全区：`SafeArea` 挂到 `main_menu` / `level_select` / `settings` / `level_play` 四个场景；按场景绝对布局采用「收缩场景根 Control offsets + `Background` 反向扩展」，避免 Container 强制拉满破坏布局；`_ready`/`RESIZED` 读取 DisplayServer 安全区，桌面 insets 0 不改变现有布局。
  - 启动恢复：`level_play._load_pending_level` 明确优先级——显式待加载关卡 → 关卡初始状态（不恢复）；无待加载关卡/自由模式 → `restore_autosave()`；无存档时自由创造放种子电路、直接进入回退首关。自由创造使用固定自动存档 id `freeplay`，避免种子/清空更换 `graph.id` 后恢复找不到。
  - 触摸 release：`canvas._input` 仅过滤「首次按下」，已登记触摸的 move/release 越界仍上报；`InputRouter.is_touch_tracked` 支持判定；`NOTIFICATION_APPLICATION_PAUSED` 经 `handle_app_paused()` 先复位输入（回退未提交拖动、清空触摸索引、清预览）再存档。
  - 验证：冒烟 EXIT=0；`level_play.tscn` EXIT=0；全量 12 文件 / 1822 断言 / 0 失败 / EXIT=0。真机 20:9 刘海与切后台恢复待 T-011/UAT。报告 `reports/dev-2026-11-29-T-022.md`。
- 状态：G3 有条件通过（2026-11-29）；总览已由 Doc 同步。

### T-023 元件栏白名单过滤与可见拒绝提示（状态：DONE）

- 来源：CR-001 / Review PG-4 P2-4/P2-5；用户反馈 L01 拖元件无反应
- 已确认问题（2026-11-29）：开始游戏进入 L01，`01_wire.json` 的 `allowed_components` 为空，但元件栏仍显示六种元件；拖动 AND / 开关被 `Canvas.add_component` 拒绝，只写 `_last_message`，`level_play` 不展示 → 玩家看到「拖了没反应」。L02–L05 拖非允许元件同样静默失败；自由模式才允许全部。
- 复现证据：探针调用 `Canvas.add_component("and_gate")` 与 `("input_switch")` 均返回 `""`，`get_last_message()` 为「本关不允许放置该元件：…」。
- 关联需求：R-003 / AC-003-2；R-002 / AC-002-9、AC-002-13
- 目标：关卡内元件栏按 `allowed_components` 过滤/禁用；拖入不允许元件时在玩法 UI 显示可见原因（L01 提示「本关只需连线」），不再只写内部变量。自动判定由 T-031 负责，本任务不重复实现。
- 涉及文件/模块：`scripts/editor/palette.gd`、`scripts/levels/level_play.gd`、`scripts/levels/level_runner.gd`、`scripts/editor/canvas.gd`。
- 前置依赖：T-007、T-022（避免同时改 canvas.gd）
- DoR：P2-4/5 与 AC-002-13 已记录 / 关卡场景可用 —— 满足
- 验证方式：L01 元件栏置灰/隐藏并提示只需连线；L02–L05 只启用允许的门；拖入非允许元件有可见提示；全量测试 0 失败。
- 回归范围：关卡判定、编辑器放置
- 发布/回滚：行为调整
- 风险：元件栏隐藏/置灰后玩家找不到入口；需保留可见提示。
- 规模：S

### T-024 教学节奏与自由模式引导（状态：DONE）

- 来源：CR-001 / `03-design.md` §9（game-design-experience）
- 关联需求：R-003 / AC-003-3；R-006 / AC-006-1
- 开发状态（2026-11-29）：G2 开发完成，待评审；任务总览状态由 Doc 按流程同步。
- 目标：L01 压到 60 秒；L05 后加可选「半加器」顶点关；通关给「装机完成」毕业反馈；自由模式预放半成品电路 + 首个可选目标。
- 涉及文件/模块：`resources/levels/`、`scripts/levels/level_runner.gd`、`level_play.gd`、`scripts/ui/level_catalog.gd`、`level_select.gd`、`scripts/autoload/app_state.gd`、`scripts/persistence/progress.gd`、`tests/cases/levels_test.gd`、`ui_flow_test.gd`。
- 前置依赖：T-008、T-010
- DoR：§9 体验陈述与改造清单已记录 —— 满足
- 验证方式：L01 新玩家 ≤60 秒点亮；5 关总时长 10–15 分钟；通关后进入自由模式能看到种子电路与目标；不引入失败态。
- 回归范围：关卡内容、主菜单、自由模式
- 发布/回滚：内容与引导层，可回退
- 风险：毕业反馈过长打断节奏；控制为一次性短提示。
- 规模：M
- 验证结果（2026-11-29）：L01 提示改为「只要一根线」；L02–L05 补「先放门，再接线」；新增可选 `resources/levels/06_half_adder.json`（A/B、S/C、and/xor，4 组合正确电路通过），不进入 5 关解锁条件；自由创造预放 A/B+AND+灯种子（B 未接），显示「两个开关都开灯才亮」可选目标、隐藏检查、重置改为「清空」；通关 5 关首次进入显示「装机完成」并持久化 `graduation_seen`（旧档缺省 false）；自动化见 `levels_test::test_l01_is_single_wire_and_teaching_hints_put_gate_first` / `test_half_adder_bonus_level_is_optional_and_passes` / `test_free_play_seed_graph_is_half_built_and_clearable`、`ui_flow_test::test_free_play_graduation_feedback_once_and_seed_circuit` 等；全量 12 文件 / 1822 断言 / 0 失败。人工 60 秒通关、5 关总时长与 GUI 观感待 UAT。

### T-025 导线双击删除与中点弯折（状态：DONE）

- 来源：用户新需求（D-018）
- 关联需求：R-002 / AC-002-11、AC-002-12
- 目标：双击导线（触屏双击）删除；单击选中后在线段中点显示可拖拽手柄，拖动生成/移动弯折点；弯折点写入 `wires[].waypoints` 并随存档/作品码保存；跨桥只影响绘制，不参与手柄计算。
- 涉及文件/模块：`scripts/editor/canvas.gd`、`wire_view.gd`、`selection.gd`、`scripts/core/circuit_graph.gd`、`scripts/persistence/codec.gd`、`tests/cases/canvas_test.gd`、`core_model_test.gd`。
- 前置依赖：T-005、T-019
- DoR：D-018 与 03-design §2.2/§5 已记录 —— 满足
- 验证方式：双击/双触导线删除并触发求值；选中显示手柄；拖拽生成正交弯折；保存/读取后 waypoints 保留；带跨桥的导线每条逻辑线段只有一个中点；全量测试 0 失败。
- 回归范围：连线、跨桥、存档/作品码
- 发布/回滚：交互层 + 序列化字段，可回退
- 风险：弯折点与跨桥/端口吸附冲突，需先吸附再布线。
- 规模：M
- 验证结果（2026-11-29 返工1）：修复 G3 P1-1（选中/取消选中经 `_refresh_handles()` 同步视图手柄，不再只在 `_refresh_wires` 写入）、P1-2（手柄按下未拖动也参与双触判定，逻辑线段中点可删除导线）、P2-2（端口/元件/空白起手清空双击窗口，避免「导线→空白→导线」误删）、P3-2（waypoint 变更只刷新几何，不触发全量求值、不重复 `_refresh_wires`）。真实指针 press/release 集成用例：`canvas_test::test_select_wire_via_pointer_shows_handles_and_blank_clears`、`test_touch_double_tap_at_midpoint_deletes_wire`、`test_touch_double_tap_off_midpoint_deletes_wire`、`test_wire_blank_wire_taps_do_not_delete`、`test_handle_drag_via_pointer_inserts_waypoint_and_undo`、`test_waypoint_change_does_not_trigger_full_evaluation` 通过；原模型/存档用例如旧。全量 12 文件 / 1669 断言 / 0 失败。P3-1（端口同轴时首/末段水平约束）未改，待 UAT 决定观感。真机双触与手柄拖拽手感待 UAT。

### T-026 求值绑定回归：撤销/整图载入视图刷新（状态：DONE）

- 来源：CR-001 / Review T-019 P2-2（`reports/review-2026-11-29-T-019.md`）
- 关联需求：R-001 / AC-001-1；R-002 / AC-002-10
- 目标：为「撤销/重做」「整图载入」触发求值后的视图刷新补回归断言，防止只改代码路径、没有防线。
- 涉及文件/模块：`tests/cases/canvas_test.gd`、`scripts/editor/canvas.gd`。
- 前置依赖：T-019
- DoR：P2-2 已记录 / 现有画布测试可用 —— 满足
- 验证方式：撤销/重做后元件电平/导线颜色刷新；整图载入后视图刷新；全量测试 0 失败。
- 回归范围：Editor 求值绑定
- 发布/回滚：测试补充
- 风险：低
- 规模：S


### T-027 跨桥实机可见性验证与修正（状态：DONE）

- 来源：用户反馈「游戏内跨桥似乎未实现」+ AC-002-14
- 关联需求：R-002 / AC-002-8、AC-002-14
- 背景：`WireView` 已实现 `compute_hops` / `hop_detour` 且有单测；用户看不到的原因可能是同向重叠、交点距端点 <12px、或默认路由没有正交交叉。
- 目标：在真实画布构造两条正交交叉导线并截图；确认 12px 跨桥与光晕可见；若不可辨，调整 `HOP_RADIUS` / 光晕宽度 / 颜色或触发条件；补充 UAT 截图。
- 涉及文件/模块：`scripts/editor/wire_view.gd`、`tests/cases/canvas_test.gd`、`LosAngelousDocs/assets/`。
- 前置依赖：T-005、T-025
- DoR：AC-002-14 已记录 / 现有跨桥纯函数测试可用 —— 满足
- 验证方式：截图；同向重叠不画桥；交点距端口 <12px 不画桥且不误导；全量测试 0 失败。
- 回归范围：导线绘制、手柄数、求值无关
- 发布/回滚：视觉层，可回退
- 风险：桥过高会像折线；需在截图里确认可读。
- 规模：S

### T-028 导线手柄对齐 draw.io（状态：DONE）

- 来源：用户反馈「中点拖拽点的体验依然不好」，要求对齐 draw.io
- 关联需求：R-002 / AC-002-12、AC-002-15
- 现状问题：`canvas.gd:284-296` 只生成线段中点手柄；`_begin_handle_drag` 按 gap 推断移动/插入，gap=0 的线段只会再插一个点；`_apply_handle_drag` 把点吸到 32px 网格，抓取半格中点时会跳；没有弯折点手柄，无法直接调整已插入的点；手柄未移动时 release 仍登记导线双击，双击手柄会删整条线。
- 目标：
  1. `WireView` 手柄带类型（endpoint / waypoint / midpoint），视觉可区分；端点仅显示。
  2. 弯折点手柄直接命中、直接拖动对应 `waypoints[i]`；不因重路由跳走。
  3. 中点手柄插入新弯折点后，同一个手柄继续跟手；不叠加第二个点。
  4. 弯折点使用整数像素坐标，不强制 32px 网格；元件网格不变。
  5. 双击弯折点手柄删除该弯折点；双击导线体保持删除整条导线（AC-002-11）。
  6. 手柄优先级：弯折点 > 中点 > 导线体；触屏同样生效。
- 涉及文件/模块：`scripts/editor/wire_view.gd`、`scripts/editor/canvas.gd`、`tests/cases/canvas_test.gd`、`tests/cases/touch_input_test.gd`（必要时）、`LosAngelousDocs/assets/`（UAT 截图）。
- 前置依赖：T-025、T-027（同一批绘制文件，避免并发修改）
- DoR：AC-002-15 已记录 / T-025 手柄基础已验收 —— 满足
- 验证方式：自动化覆盖「拖弯折点不新增点」「中点插入后跟手」「双击弯折点删除」「双击导线体删线」「手柄优先级」；真实画布截图对比 draw.io；全量测试 0 失败。
- 回归范围：导线绘制、跨桥、手柄数、撤销/重做、触屏双击
- 发布/回滚：交互层，可整体回退到 T-025 行为
- 风险：手柄增多后触屏命中区重叠；端点手柄可能被误认为可拖动。需设最小间距与视觉区分。
- 规模：M

### T-029 关卡页布局收口：元件栏与真值表（状态：DONE）

- 来源：用户实测「目标真值表和左侧元件重合，影响观感」；用户决定真值表默认不显示、可查阅
- 关联需求：R-006 / AC-006-6
- 根因：`palette.gd` 6 项 ×48px + 5×8px 间距 = 328px，超出 `level_play.tscn` 中 Palette 的 292px 高；最后一项压到 `GoalLabel`（y=392）。
- 目标：
  1. 元件栏 6 项完整落在自身区域内：条目高 ≥44px，内容总高 ≤292px（单列压缩，不改成两列）。
  2. 目标真值表默认隐藏；顶栏新增「目标」按钮，点击展开/收起；展开后文本完整可读，不遮挡元件栏、画布和底部按钮。
  3. 自由创造的可选目标沿用同一展示规则（默认可见或按钮切换，二者取一并在报告说明）。
- 涉及文件/模块：`scripts/editor/palette.gd`、`scenes/levels/level_play.tscn`、`scripts/levels/level_play.gd`、`tests/cases/levels_test.gd`、`tests/cases/ui_flow_test.gd`、`LosAngelousDocs/assets/`。
- 前置依赖：无（与 T-028 文件不相交，可并行）
- DoR：AC-006-6 已记录 / 截图复现 —— 满足
- 验证方式：场景截图（默认态 + 展开态）；自动断言元件栏最小内容高 ≤ 容器高、真值表默认隐藏、按钮切换、展开文本含全部行；全量测试 0 失败。
- 回归范围：关卡标题/提示、按钮、自由模式可选目标、UI 流程测试
- 发布/回滚：纯 UI 布局，可回退
- 风险：44px 触控目标偏小；展开面板在 960×540 下空间有限。以截图确认可读性。
- 规模：S

### T-030 共线线段拖动合并（状态：DONE）

- 来源：用户要求「两个线段能融合在一个线段的时候（也许本来就从同一线段折出去），拖拽到同一行或同一列时合并」
- 关联需求：R-002 / AC-002-16
- 背景：T-028 已支持弯折点直接拖动与整数像素，但把弯折点拖回直线/同列时仍保留冗余 waypoint，路径可能保留台阶或零长段。
- 目标：
  1. 拖动弯折点时，若与相邻锚点同一行/列（差 ≤4px 先吸附），释放后删除该弯折点并合并两段。
  2. 连续多个共线弯折点一次性折叠；去除零长/重复点；合并后若回到两端口默认路由则清空 waypoints。
  3. 拖动中实时预览合并后的直线；释放后手柄数量减少；一次拖动只 commit 一次 undo，撤销恢复合并前。
  4. 不影响 T-028 的抓取跟手、三类手柄、双击删弯折点与 T-027 跨桥。
- 涉及文件/模块：`scripts/editor/canvas.gd`、`scripts/editor/wire_view.gd`、`scripts/core/wire.gd` 或 `circuit_graph.gd`（仅在模型层需要时）、`tests/cases/canvas_test.gd`、`tests/cases/touch_input_test.gd`、`LosAngelousDocs/assets/`。
- 前置依赖：T-028（同一批手柄/路由文件，必须等 G3 结束）
- DoR：AC-002-16 已记录 / T-028 手柄基础 —— 满足
- 验证方式：直线导线拖回原线→waypoints 清空；U 形拖平→只余必要点；两个共线 waypoint 折叠；差 4px 吸附；差 5px 不吸附；撤销恢复；触屏同路径；全量测试 0 失败；真实画布截图。
- 回归范围：手柄数量/位置、拖拽跟手、双击删弯折点、跨桥、存档 round-trip
- 发布/回滚：交互层，可回退
- 风险：吸附阈值过大导致误合并；合并时机（释放 vs 实时）影响手柄稳定性。以截图与触屏用例确认。
- 规模：M

### T-031 关卡页去 PPT 化与自动判定（状态：DONE）

- 来源：用户反馈「关卡页 PPT 味道重、文字过多，像教学工具不像游戏」
- 关联需求：R-003 / AC-003-7、AC-003-8；D-023
- 现状：默认同时显示长标题（「2. 与门：两个都按下才亮」）、整段 Hint、常驻「搭好电路后点「检查」」、真值表与「检查」按钮。
- 目标：
  1. 默认态：标题只显示冒号前名称（如「与门」）；目标只用**图形化组件小图标 + 箭头**（固定输入开关/允许门/输出灯），默认不显示目标短语或任何说明句；不设倒计时。目标短语放悬停提示（`tooltip_text`），触屏通过「?」查看。
  2. 顶栏「目标」按钮改为「?」帮助按钮：展开面板显示目标图标 + 完整 Hint + 真值表，再点关闭；面板放在画布外左侧（x=24..216, y=384..540），内容可滚动，不遮元件栏/画布/底部按钮。
  3. 移除「检查」按钮或移出默认流程：画布图变化后自动跑真值表判定；满足即写入通关、显示一次成功反馈（如「灯亮了！」+ 图形勾选/灯的图案）与「下一关」按钮；未满足时不持续报错、不阻塞编辑。
  4. 自由创造保持无判定、无成功态；「?」显示可选目标。
  5. 保留重置、返回；成功态不重复弹。按钮尽量使用图形符号（?、重置/下一关可用图标+短文字）。
- 涉及文件/模块：`scenes/levels/level_play.tscn`、`scripts/levels/level_play.gd`、`tests/cases/levels_test.gd`、`tests/cases/ui_flow_test.gd`、`LosAngelousDocs/assets/`。
- 前置依赖：T-029（布局）、T-007（runner/checker）
- DoR：AC-003-7/8 已记录 / 现有检查流程可用 —— 满足
- 验证方式：默认态截图无说明句/目标短语/常驻说明/真值表、有目标图标与箭头、无倒计时；悬停目标图形出现短语；「?」往返；接线正确后无需按钮即通关并只反馈一次；错误接线无持续报错；下一关可进入；自由模式不触发；全量测试 0 失败。
- 回归范围：关卡判定/进度/解锁、自由模式、帮助面板、布局
- 发布/回滚：UI+判定触发层，可回退到手动检查
- 风险：自动判定可能在高频 graph_changed 中重复触发；需状态锁与去抖；成功反馈不能误触发未完成关卡。
- 规模：M

### T-032 测试运行器解析失败假通过（状态：DONE）

- 来源：T-026 Dev 额外发现（2026-11-30）
- 影响：`tests/run_tests.gd:68-74` 对语法/解析失败的用例脚本执行 `load()` → `script.new()` 中断，未计入用例级失败，最终仍「0 失败 / 全部通过」、退出码 0；会掩盖整份测试文件失效。
- 目标：解析失败/无法实例化的用例脚本必须记为用例级失败（至少 1 失败、退出码 1），并打印文件名与原因；补一条真实子进程级回归（临时坏脚本 → EXIT=1 → 清理）。
- 涉及文件：`tests/run_tests.gd`、`tests/runner_judge.gd`（如需）、`tests/cases/runner_self_test.gd` 或子进程 fixture。
- 验证：好脚本全绿；坏脚本 EXIT=1 且有可读错误；零断言/断言前崩溃旧防线仍有效；全量 0 失败。
- 规模：S

### T-033 UI 视觉打磨：极客感（状态：TODO）

- 来源：用户反馈「UI 还是不美观，没有极客感」；用户明确「稍后交互式完善」
- 关联需求：R-007（版本待本次共创后升级）
- 现状：明亮黑白灰 + 类型色带 + 硬描边，功能清晰但偏工具/教学感；缺少统一的技术母题与细节层次。
- 待共创方向（不预设结论）：
  1. 底色：保持明亮实验室 vs 暗底终端/PCB；
  2. 主强调色与用量（当前彩色 ≤15%）；
  3. 字体：等宽/像素字体（需授权与登记）；
  4. 元件图形语言：芯片/引脚/丝印/端口编号；
  5. 画布：网格/蓝图/示波器/信号波形装饰；
  6. 面板与按钮：终端窗口、标签页、状态灯、扫描线/噪点；
  7. HUD 密度与动效（成功/错误/悬停）。
- 约束：960×540、像素对齐、PC/Android 一致；先出 2–3 个静态风格稿交互选择，再定 AC 与实现任务；不直接改主线 UI。
- 验证：用户选中方向后再补 R-007 v3 与 AC；本轮不实现。
- 规模：M（视觉方向）+ 后续拆实现任务

### T-034 无限画布与适应内容控件（状态：DONE）

- 来源：用户问「draw.io 画布可以无限延伸，我们的是否也可以」；当前 `_clamp_pan()` 把平移限制在内容包围盒内，属新需求。
- 关联需求：R-002 / AC-002-4、AC-002-17；D-024
- 目标：
  1. 去掉 `_clamp_pan()` 对内容包围盒的限制，允许平移到任意方向空白区；空白区仍绘制 32px 网格。
  2. 平移后的空白区可正常放置/拖动元件；缩放仍以指针为锚点，远处坐标正确。
  3. 增加「适应内容」控件（图标按钮 + 快捷键，如 `F`/`Home`）：把全部元件框入视口并留边距；空图回到原点；Android 触屏可点。
  4. 不破坏内容可找回：内容移出视口后可一键回到内容，不再依赖钳制。
  5. 回归：平移/缩放/拖放/连线/手柄/跨桥、关卡/编辑器场景。
- 涉及文件/模块：`scripts/editor/canvas.gd`、`scenes/editor/canvas.tscn`（FitButton 如需）、`tests/cases/canvas_test.gd`、`tests/cases/touch_input_test.gd`、`scenes/levels/level_play.tscn`/`editor.tscn`（如按钮放在场景层）。
- 前置依赖：T-005/T-028/T-030（画布交互已稳定）
- DoR：AC-002-17 已记录 / 现有 pan/zoom 测试可用 —— 满足
- 验证方式：平移到内容外不被拉回；空白区放置成功；Fit 后所有元件可见；空图回到原点；缩放锚点正确；全量 0 失败；UAT 截图。
- 回归范围：画布平移/缩放/放置/连线/手柄/跨桥、关卡与编辑器
- 发布/回滚：交互层，可恢复钳制
- 风险：完全无限平移后用户可能迷失方向；Fit 控件必须显眼；浮点坐标远处精度需测试。
- 规模：M

### T-035 元件详情工作台：详情栏 / 备注 / 旋转 / 设置菜单（状态：DONE）

- 来源：用户要求「像工作台一样沉浸式；点画布元件，右侧显示 ID/备注/旋转等信息」；PC/Steam 为主线。
- 关联需求：R-002 / AC-002-18、AC-002-19；R-004 / AC-004-7；R-006 / AC-006-7；D-025、D-026。
- 目标：
  1. 点击画布内已放置元件 → 右侧详情栏（约 200px，覆盖画布右侧）显示只读 ID、可编辑备注、类型、位置、端口/状态；点空白/选导线/Esc 自动隐藏。
  2. 备注 `note`（≤40，拒控制字符）写入模型，随存档/作品码 round-trip；失焦/回车保存并计入撤销。
  3. 顺/逆时针旋转：90° 步进，端口随 `rotation` 旋转，导线重路由，标签保持正向；0/90/180/270 循环；撤销/重做。
  4. 右上角齿轮按钮菜单：返回主页、设置、关闭；鼠标/键盘/触屏可开，Esc 关闭。
  5. 移动端优先：详情栏/按钮触控目标 ≥44px，横屏安全区；PC 鼠标悬停、键盘快捷键作为兼容增强，不反向限制触屏布局。
  6. 详情栏/菜单滚轮与触摸不得穿透画布；Esc 只关闭面板；详情栏局部视觉打磨（标题/分组/分隔线/44px 控件），整体风格仍留 T-033。
- 涉及文件/模块：`scripts/editor/canvas.gd`、`scripts/editor/component_view.gd`、`scripts/core/circuit_graph.gd`、`scripts/core/wire.gd`（如需）、`scripts/persistence/codec.gd`/`save_manager.gd`（note round-trip）、新增 `scenes/editor/component_inspector.tscn` + `scripts/editor/component_inspector.gd`、`scenes/levels/level_play.tscn`/`scripts/levels/level_play.gd`（齿轮菜单）、`tests/cases/canvas_test.gd`、`core_model_test.gd`、`levels_test.gd`、UAT 截图。
- 前置依赖：T-034（无限画布/详情栏定位）
- DoR：AC-002-18/19、AC-004-7、AC-006-7 已记录 —— 满足
- 验证方式：选中/空白隐藏；备注保存/重载/作品码；四向旋转端口坐标 + 导线重路由 + 撤销；标签不旋转；齿轮菜单返回主页/设置；全量 0 失败；PC/触屏截图。
- 回归范围：画布选择/拖拽/手柄/跨桥/求值、关卡、存档/作品码、T-031 布局。
- 发布/回滚：UI+模型字段，可回退；note 为可选字段旧档兼容。
- 风险：右侧栏遮挡画布；旋转后端口/导线/命中热区不同步；note 长度/编码；PC/触屏布局冲突。
- 规模：L

### T-036 PC 构建与 Steam 上架准备（状态：TODO）

- 来源：用户先提出 PC/Steam，随后因 PC 竞争激烈回调为移动端主线；本任务暂缓。
- 关联需求：R-005 v3 / AC-005-6、AC-005-7；R-008（P2 暂缓）/ AC-008-1~4；D-028。
- 目标：移动端主线稳定后再评估 Windows x64 构建、窗口/分辨率、Steam depot 与 Auto-Cloud；不接 SDK。当前不排期。
- 涉及文件/模块：`export_presets.cfg`、`project.godot`、构建脚本/文档、Steam depot 说明；不改 Steamworks SDK。
- 前置依赖：T-034/T-035；Steamworks SDK 另立任务并需用户确认。
- 验证方式：Windows 构建在无编辑器环境启动、完成全部关卡；窗口/全屏/分辨率切换截图；Steam depot 试装；Auto-Cloud 路径核对；全量回归。
- 风险：Steamworks 第三方插件与 D-006 冲突；商店素材/合规另立任务。
- 规模：M

### T-038 长按详情与真值表（状态：TODO）

- 来源：用户明确「每个元件长按可以显示真值表；真值表放到详情里；详情要长按元件打开」
- 关联需求：R-002 / AC-002-18、AC-002-21；D-029、D-033
- 目标：
  1. 单击元件只切换选中（多选预留），不自动打开详情；长按约 500ms（触屏/鼠标按住）打开右侧详情栏，真值表作为详情内的只读区块；移动超过阈值取消长按并继续拖动。
  2. AND/OR/NOT/XOR 显示全输入组合；开关显示开/关→1/0；灯显示输入 1/0→亮/灭；组合单元默认不显示真值表。
  3. 详情点空白/Esc 关闭，不改变电路与选中；不遮工具栏关键操作。
  4. 长按与 T-035 详情栏合并，不再新增独立弹层。
- 涉及文件/模块：`scripts/editor/canvas.gd`、`scripts/editor/component_inspector.gd`/`.tscn`、`scripts/editor/component_view.gd`（如需）、`scripts/core/component_def.gd`/`component_registry.gd`、`tests/cases/canvas_test.gd`/`touch_input_test.gd`/`component_inspector_test.gd`、UAT 截图。
- 前置依赖：T-037（悬浮布局）
- 验证方式：500ms 触发/移动取消/短按只选中；四类门真值表逐行正确；开关/灯映射；组合无真值表；不改变电路/选中；触屏与鼠标；全量 0 失败。
- 风险：长按与拖动/双击/多选冲突；触屏长按阈值；详情栏内容变长需滚动。
- 规模：M

### T-037 移动端全屏工作台布局（状态：DONE）

- 来源：用户反馈「左右留白太多、画布太小、工具栏宽文字条丑」；要求画布全屏、工具栏靠左、详情靠右、系统按钮右上。
- 关联需求：R-006 / AC-006-8；D-030
- 目标：
  1. 画布铺满安全区（960×540 全屏），不再被左右栏切窄。
  2. 左侧悬浮 6 个 48×48 方形工具图标（竖排，x≈8，y≈88，间距 8），只画元件小图标/色带，不显示宽文字条；名称放 tooltip；拖拽行为不变。
  3. 右侧详情栏继续悬浮（约 200px），选中显示、空白/Esc 隐藏；系统按钮（齿轮/帮助/返回）固定右上角；标题左上、目标图标顶部中间（避免盖住 y=64 预置元件）；底部重置/下一关/状态悬浮。
  4. 删除画布右上角 Fit 箭头；「适应内容」移入齿轮菜单，PC 保留 F。
  5. 所有浮层（工具栏/顶栏/详情/底部/弹层）注册触摸屏蔽，不穿透画布；关卡选择标题下不显示「· 已通关/可游玩/未解锁」。
- 涉及文件/模块：`scenes/levels/level_play.tscn`、`scripts/levels/level_play.gd`、`scripts/editor/palette.gd`、`scripts/editor/canvas.gd`（Fit 按钮）、`scripts/ui/level_select.gd`、`tests/cases/levels_test.gd`/`ui_flow_test.gd`/`canvas_test.gd`、UAT 截图。
- 前置依赖：T-034、T-035
- 验证方式：手机截图画布铺满、左方图标/右详情/右上系统按钮/底部悬浮；工具栏不遮预置元件；点浮层不穿透；Fit 菜单项可用；关卡选择无状态点文字；全量 0 失败。
- 风险：全屏画布与预置元件/目标图标重叠；浮层触摸屏蔽遗漏；方形图标辨识度不足，需 tooltip/色带。
- 规模：L

### T-039 设计讨论：多选组合与多画布（状态：TODO）

- 来源：用户 2026-11-30 新需求；明确「之后进行讨论和设计」
- 关联需求：R-009 v0.1 草案；D-031
- 交付（仅设计，不写实现）：
  1. 多选交互与「组合」按钮状态机（选择集合、再次点击取消、≥1 显示组合、命名弹层）。
  2. 组合单元数据模型：内部子图、暴露端口、命名、是否可展开/嵌套、长按无真值表。
  3. 多画布数据模型：画布列表、跨画布连接（端口映射）、独立画布、循环与求值顺序。
  4. schema/存档/作品码升级方案；性能预算（多画布求值/渲染/存档）。
  5. 分阶段实现建议与风险。
- 前置依赖：用户讨论排期；当前 T-037/T-038 完成后
- 验证：设计评审通过后再拆实现任务（T-040 多选组合、T-041 多画布连接）。
- 规模：M（设计）

### T-042 调试构建默认解锁自由创作（状态：TODO）

- 来源：用户要求测试阶段默认开启自由创作；旧存档可清空。
- 关联需求：R-006 / AC-006-9；D-032
- 目标：`LevelCatalog.is_free_play_unlocked` 在移动调试构建默认 true（不写通关记录）；正式构建仍要求 5 关；桌面调试支持 `--unlock-all`；主菜单提示按实际解锁状态。
- 涉及：`scripts/ui/level_catalog.gd`、主菜单提示、`tests/cases/ui_flow_test.gd`/`levels_test.gd`。
- 验证：debug APK 直接可进自由创作；release 仍锁定；`--unlock-all` 生效；进度不因调试解锁被写；全量 0 失败。
- 规模：S

### T-040 多选与组合元件（状态：TODO）

- 来源：用户 2026-11-30；单击切换多选、≥1 显示「组合」、组合命名、组合无真值表。
- 关联需求：R-009 / AC-009-1；D-031
- 目标（待设计定稿）：选择集合（点击加入/再次点击取消/不会因点其它元件清空）；≥1 显示「组合」；命名弹层；组合作为命名单元存在；组合详情/长按无真值表；与 T-038 长按详情不冲突。
- 前置依赖：T-039 设计评审通过。
- 规模：L

### T-041 多画布与跨画布连接（状态：TODO）

- 来源：用户 2026-11-30；自由组合界面可有多个画布，画布间可连接，也可完全独立。
- 关联需求：R-009 / AC-009-2、AC-009-3；D-031
- 目标（待设计定稿）：画布列表/切换；一个画布输入接另一个画布输出；独立画布；循环与求值顺序；存档/作品码 schema。
- 前置依赖：T-039 设计评审通过；T-040 可选。
- 规模：L

### T-043 大文件拆解重构（状态：TODO）

- 来源：用户 2026-11-30「大文件拆解」
- 关联需求：R-010 / AC-010-1~3；D-034
- 现状：`scripts/editor/canvas.gd` 2175 行、`scripts/levels/level_play.gd` 1184 行；`tests/cases/canvas_test.gd` 2086 行、`levels_test.gd` 1014 行、`component_inspector_test.gd` 845 行。
- 目标（先出拆分设计，再分阶段实施）：
  1. `canvas.gd` 按职责拆：生命周期/世界变换/放置与拖动/导线与手柄/输入（鼠标/触摸/键盘）/求值绑定/详情栏宿主。保持 Canvas 对外 API 与节点路径不变，可用内部节点/组合类。
  2. `level_play.gd` 拆：关卡加载与进度、自动判定、帮助/设置浮层、自由模式 chrome。
  3. 测试按行为拆文件（放置、导线编辑、求值绑定、手柄/合并、跨桥、关卡流程、Inspector、触屏），单文件目标 ≤800 行。
  4. 每阶段独立提交/评审；不改变存档/作品码/用户行为。
- 前置依赖：T-037/T-038/T-042 收口后，避免与 UI 重构冲突。
- 验证：拆分前后全量测试断言数不下降、0 失败；公共 API 清单与场景节点路径核对；每阶段 G3。
- 风险：拆分引入信号/初始化顺序回归；测试文件拆分可能漏发现；需逐阶段跑全量。
- 规模：L（分多个 S/M 阶段）

### T-044 删除关卡目标图形行（状态：DONE）

- 来源：用户反馈「目标图标没必要显示，教学关只要灯亮」
- 关联需求：R-006 / AC-006-10；R-003 v3；D-035
- 目标：移除 level_play 顶部 GoalIcons/目标图形行（含帮助面板顶部图标组）；默认只留标题/画布/工具/系统按钮/底部操作；保留「灯亮了」反馈与「?」内的提示/真值表；自由创造也不显示目标图标。
- 涉及：`scenes/levels/level_play.tscn`、`scripts/levels/level_play.gd`、`tests/cases/levels_test.gd`/`ui_flow_test.gd`、UAT 截图。
- 验证：默认截图无目标图标行；帮助/真值表仍可开；自动判定/成功反馈不变；全量 0 失败。
- 规模：S

### T-045 元件名称与键盘安全编辑（状态：DONE）

- 来源：用户反馈备注输入被键盘遮挡；要求名称默认 `SW_n`、以小字显示在元件正上方；详情提供名称+备注。
- 关联需求：R-002 v13 / AC-002-22、AC-002-23；R-004 v3 / AC-004-8；D-036
- 目标：
  1. 模型新增可选 `name`（≤24，拒控制字符），默认按类型生成 `SW_1`/`AND_1`（同类型最大序号+1）；关卡固定元件有 label 时可沿用 label；随存档/作品码 round-trip。
  2. `ComponentView` 在元件正上方用小字显示名称（靠近、不旋转、不遮挡端口）；无名/空名不显示。
  3. 详情栏提供名称与备注两个输入；编辑名称后即时更新上方小字；失焦/回车保存并一步撤销。
  4. 触屏聚焦名称/备注时，详情栏或输入区滚动/上移到软键盘上方，键盘关闭恢复；输入过程始终可见，不被键盘遮挡。
  5. 保持长按详情（T-038 待做）、单击选中、备注现有行为。
- 涉及：`circuit_graph.gd`、`component_view.gd`、`component_inspector.gd/tscn`、`canvas.gd`、`codec/save`、测试、UAT。
- 前置依赖：T-044 收口；T-038 长按详情可并行/之后调整触发。
- 验证：默认命名序列、重命名持久化、作品码 round-trip、上方小字位置、键盘打开时输入可见、全量 0 失败。
- 规模：M

### T-046 常量/错误文案集中与注释规范（状态：TODO）

- 来源：用户 2026-11-30 代码审视：宏/字符串常量与错误文案应统一；GDScript 不要装饰分隔注释。
- 关联需求：R-010 / AC-010-4、AC-010-5
- 目标：
  1. 新建 `scripts/common/game_strings.gd`（错误/UI 文案）与 `scripts/common/game_config.gd`（共享数值/枚举）；视觉常量继续用 `PixelStyle`；业务文件不散落重复字符串。
  2. 错误信息、提示、按钮文案引用同源常量；测试引用常量或精确值，避免文案漂移。
  3. 清理 `# ----------` / `# =====` 装饰横幅，统一 `#`/`##`；新增代码遵守，旧文件在 T-043 拆分时顺带清理。
  4. 增加静态测试：扫描 `scripts/**/*.gd`，禁止装饰分隔行；检查关键错误文案只在一处定义（可抽样）。
- 前置依赖：T-045 收口（避免同名/文案冲突）；与 T-043 协同，不单独大改文件。
- 验证：全量 0 失败；静态检查通过；公共常量被至少一处生产代码与测试引用。
- 风险：大范围改字符串易引入文案/测试漂移；按模块小步提交。
- 规模：M

### T-047 真全屏边距、工具栏外框、按钮放大（状态：DONE）

- 来源：用户手机实测：内容仍有黑边/左侧灰边，工具栏未贴最左，画布非真全屏；按钮偏小。
- 关联需求：R-006 v7 / AC-006-11；D-037
- 目标：用真机 adb 探针确认 SafeArea/视口边距根因；修正为只避让刘海/圆角；画布与背景铺满；左侧工具栏加 2px 外框；工具/系统/底部按钮 ≥52px；保持 T-037 悬浮布局与触摸屏蔽。
- 涉及：`scripts/ui/safe_area.gd`、`scenes/levels/level_play.tscn`、`scripts/levels/level_play.gd`、`scripts/editor/palette.gd`、测试、UAT。
- 验证：手机截图无额外留白、工具栏贴左、按钮可点；960/1200 布局不回归；全量 0 失败。
- 规模：M

### T-048 导线详情与恢复默认折角（状态：TODO）

- 来源：用户要求线也有详情页：颜色/粗细/样式/名字，并可恢复默认折角。
- 关联需求：R-002 v14 / AC-002-24（待补）；D-038（待补）
- 目标：选中导线 → 右侧详情（线名称、颜色、粗细、样式、端点/waypoints）；按钮「恢复默认折角」清空 waypoints 并重路由；字段持久化；高/低电平信号色与自定义样式不冲突。
- 规模：M

### T-049 双击删除确认弹窗（状态：TODO）

- 来源：用户要求双击删除时弹窗确认。
- 关联需求：R-002 v14 / AC-002-25（待补）；D-039（待补）
- 目标：双击导线（以及组件删除）先弹模态确认「删除/取消」；确认后才删并刷新求值；点空白/Esc 取消；触屏与鼠标一致。
- 规模：S

### T-050 详情栏滚动容器与真机键盘可见（状态：TODO）

- 来源：用户真机反馈详情栏与顶部按钮重叠；键盘弹出时仍看不到输入框。
- 关联需求：R-006 v8 / AC-006-12；D-040
- 目标：详情栏独立滚动容器，顶部避开系统按钮；聚焦名称/备注时按真机键盘高度收缩并滚动到字段，键盘关闭恢复；真机截图验证。
- 前置：T-047 布局收口。
- 规模：M

### T-051 网格点颜色可调并默认加深（状态：TODO）

- 来源：用户反馈画布点太浅。
- 关联需求：R-007 v3 / AC-007-8；D-041
- 目标：设置页新增网格点颜色/亮度（至少三档或滑杆），持久化；默认比当前更深；画布刷新即时生效。
- 规模：S

### T-052 单指空白拖动平移画布（状态：TODO）

- 来源：用户反馈触屏要双指才能拖动画布，希望单指空白拖动即可平移。
- 关联需求：R-002 v15 / AC-002-26；D-042
- 目标：单指按在空白画布，移动超过阈值后平移；未移动的轻点仍只取消选择；元件/端口单指移动/连线不变；双指缩放/平移保留；不与长按详情冲突。
- 涉及：`scripts/editor/input_router.gd`、`scripts/editor/canvas.gd`、`tests/cases/touch_input_test.gd`。
- 验证：空白拖动 pan 变化、轻点清选、元件拖动/连线不受影响、双指仍工作、长按不误触。
- 规模：S

### T-053 自由创造去标题与底部提示容器（状态：TODO）

- 来源：用户 UI 反馈：删「自由创造」赘余标题；底部提示加 UI 并自动隐藏。
- 关联需求：R-006 v9 / AC-006-13；D-043
- 目标：自由创造模式隐藏标题；底部提示/状态改为带边框小容器（2px 描边、内边距），显示 ≥3s 后自动隐藏；成功/错误提示一致；不遮挡画布/底部按钮。
- 涉及：`scripts/levels/level_play.gd`、`scenes/levels/level_play.tscn`、测试/UAT。
- 验证：自由创造无标题；提示出现后自动消失；成功反馈仍可见后消失；全量 0 失败。
- 规模：S

### T-054 清空/重置按钮移到左上角（状态：TODO）

- 来源：用户反馈底部「清空」位置奇怪，应放左上角。
- 关联需求：R-006 v10 / AC-006-14；D-044
- 目标：关卡「重置」/自由创造「清空」固定左上角 52px（安全区内）；标题让位右侧，自由创造不显示标题；底部只保留提示/状态；触摸屏蔽与 T-037 布局不回归。
- 规模：S

### T-055 多根导线并行分离（状态：TODO）
- 补充：车道数超过 64px 边长容量（约 7 根）时，允许在输出边做**纯视觉扩展条**（每车道 +8px，均匀分布接线点），逻辑端口/网格占位不变；若用户要求改网格占位则另立任务。

- 来源：用户反馈同一输出到多个元件时多根线重叠，难分辨。
- 关联需求：R-002 v16 / AC-002-27；D-045
- 目标：按共享端口/共享路径的导线序号分配车道偏移（≥8px），并行段明显错开；端点仍接端口、正交、不穿元件体；跨桥/手柄/waypoints/求值不变。
- 涉及：`scripts/editor/wire_view.gd`、`scripts/editor/canvas.gd` 路由、测试、UAT。
- 验证：1 输出接 2/3 输入的截图与几何断言；同路径多线不重叠；单线行为不变；全量 0 失败。
- 规模：M
