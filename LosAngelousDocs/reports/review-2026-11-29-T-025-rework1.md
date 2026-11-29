# Review Agent 评审报告 — T-025 返工第 1 轮复审

<!-- report-meta
role: review
gate: G3
cr: CR-001
task: T-025
status: 有条件通过
action: 首轮两条 P1（选中不显示手柄、中点双触被手柄吞掉）与空白误删均经真实 press/release 独立复现通过，全量 12/1669/0；仅余 1 项 P2（丢 release 时手柄拖拽状态泄漏，交 T-022）与 5 项 P3
commit: 工作区未提交（HEAD=82062ed）
auth_level: A1c
auth_action: commit
auth_policy: 06-authorization §1.1 A1c（Review 在 G3 后批准，单分支 main）
auth_evidence: D:/PROJECT/LosandZaiye/LosAngelousDocs/reports/review-2026-11-29-T-025-rework1.md
auth_scope: scripts/core/wire.gd、scripts/core/circuit_graph.gd、scripts/editor/canvas.gd、scripts/editor/wire_view.gd、tests/cases/canvas_test.gd、tests/cases/core_model_test.gd；LosAngelousDocs/04-tasks.md（T-025 卡片/总览行、AC-002-8/11/12 行）、CHANGELOG.md（T-025 条）；reports/dev-2026-11-29-T-025.md、reports/dev-2026-11-29-T-025-rework1.md、reports/review-2026-11-29-T-025.md、reports/review-2026-11-29-T-025-rework1.md、reports/review-index.md；记录同步 00-overview.md、PROJECT_BRAIN.md、STATUS.md、WORKLOG.md、AUTHORIZATIONS.md；不含 01-requirements.md、03-design.md、05-decisions.md、.tmp_archify.md、.vscode/
auth_expires: 随 CR 结束
auth_key: CR-001:T-025:commit:A1c
-->

- 工作日志：LOG-20261129-200350（已追加）
- 范围：T-025 返工第 1 轮 / 工作区未提交（HEAD=`82062ed`）/ 全量未提交实现（`scripts/core/wire.gd`、`scripts/core/circuit_graph.gd`、`scripts/editor/canvas.gd`、`scripts/editor/wire_view.gd`、`tests/cases/canvas_test.gd`、`tests/cases/core_model_test.gd` + 文档/报告）
- 评审类型：变更复审（返工第 1 轮，复用首轮基线与首轮 P1/P2 编号）
- 来源 CR：CR-001（已确认；STATUS「G1 已确认：是」，R-002 v3）
- G1 / DoR：通过（R-002 v3 / AC-002-11/12 已登记；03-design §2.2/§5 与 D-018 已记录；前置 T-005/T-019 已 DONE）
- 结论：有条件通过
- 一句话理由：首轮两条 P1 与空白误删均在真实指针路径上修复并由独立探针复现通过，AC-002-11/12 的交互证据成立；唯一 P2 是「丢失 release 时手柄拖拽状态泄漏」这一继承自输入层的边界缺陷，已明确移交 T-022，不阻塞本任务提交。

## 评审基线

- 范围：T-025 的完整未提交实现与返工补丁（HEAD 仍为 `82062ed`，无 commit/push）；工作区 14 个已修改文件 + 4 个未跟踪报告。
- 明确不在范围：T-011 Android 导出、T-022 触摸 release 修复本体、T-023/T-024/T-026 未开始任务；真机/UAT 手感；`.tmp_archify.md`、`.vscode/` 等无关未跟踪物。
- 并发产物（评审期间新出现，非 T-025，不得混入本次提交）：`.archify/`、`LosAngelousDocs/assets/losandzaiye-gd-dataflow*.json`、`LosAngelousDocs/assets/losandzaiye-mindmap*`。`check-docs` g3 仍为 0 ERROR（`assets/` 属登记目录），但这些文件未被任何文档引用且与 T-025 无关，建议由 Doc/Steward 单独收口或移出。
- 必须满足的契约：03-design §2.2（`wires[].waypoints` 可选、网格 `{x,y}`）、§2.4（跨桥只影响绘制）、§5（单击选中显示各逻辑线段中点手柄；拖动插入/移动弯折点并保持正交；双击/触屏双触删除）、D-018。
- 影响面与回归范围：Core `Wire`/`CircuitGraph`（序列化、校验、副本）、Editor `Canvas`（输入/命中/手柄/撤销/求值刷新）、`WireView`（路由/手柄绘制/跨桥）、作品码与存档、既有 T-005/T-019 行为。
- 文档树：`check-docs`（无 gate）退出码 0（0 ERROR / 0 WARN）；`--gate g3` 退出码 0（0 ERROR / 0 WARN）。
- 范围边界说明：`STATUS.md`、`AUTHORIZATIONS.md`、`00-overview.md`、`PROJECT_BRAIN.md`、`04-tasks.md` 总览行的写入时间为 19:50–19:55，晚于 Dev 返工报告（19:47）与代码改动（19:44），属交接自检/账簿同步，不是返工实现期间的 A1w 越界；`01-requirements.md`、`03-design.md`、`05-decisions.md` 未被修改。

## AC 判定

| AC | 判定 | 证据 |
|---|---|---|
| AC-002-11 双击导线删除并触发求值刷新 | **满足** | 独立探针（真实 `apply_pointer_action` press/release）：中点双触 `wire_count=0` 且下游灯同帧灭、进撤销栈；非中点双触 `wire_count=0`；导线→空白→导线 `wire_count=1`；超 350ms 两次点击不删除；同线相距较远的两点不误判。鼠标双击经 `_gui_input` 独立复跑删除成功。删除后两端端口由模型移除导线自然恢复未连接。 |
| AC-002-12 单击选中显示中点手柄、拖拽正交弯折 | **满足** | 独立探针：真实点击后 `get_wire_handle_view_points()` 非空（直线 1、三段路由 3），点空白清空；真实 press→move→release 从视图手柄插入弯折点、waypoints 为网格坐标、可撤销；弯折后手柄数=逻辑线段数，并在新逻辑线段中点双触可删除；双指 cancel 恢复原弯折点且不新增撤销步；直线带跨桥仍只有 1 个手柄（`compute_hops` 只影响绘制）；模型/JSON/作品码 round-trip 与校验通过。 |
| AC-002-8 跨桥只影响绘制、不增加手柄（T-025 部分） | **满足** | `test_handle_count_ignores_cross_bridge_decorations` 通过；独立探针确认手柄数等于 `route_segments` 的逻辑线段数，跨桥点不参与。 |

## 验证执行

- `"D:/SOFT/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --quit` → 退出码 0，仅版本行，无脚本错误。
- `"... --headless --path . --script tests/run_tests.gd"` → 退出码 0：`用例文件：12，断言：1669，失败：0，结果：全部通过`（与 Dev 报告一致；较首轮 1644 +25）。
- 独立探针 1（`tests/fixtures/review_probe2/`，运行后已删除，临时文件未留工作区）：11 个真实路径用例 / 28 断言 / 0 失败。
  | 探针 | 操作 | 观察 | 期望 |
  |---|---|---|---|
  | A | 真实 press/release 点击导线 | `selected=true`，视图手柄 1，点空白后 0 | 通过 |
  | B | 真实双触，落点为逻辑线段中点 | `wire_count=0`，下游灯灭，可撤销 | 通过 |
  | C | 真实双触，偏离中点 30px | `wire_count=0` | 通过 |
  | D | 导线→空白→导线（快速） | `wire_count=1`，第三次点击重新选中 | 通过 |
  | E | 同点两次点击间隔 >350ms | `wire_count=1` | 通过 |
  | F | 同一导线两个相距 >30px 的中点各点一次 | `wire_count=1` | 通过 |
  | G | 选中→按手柄→move→release | waypoints=1，坐标 `(5,2)`，撤销后 0 | 通过 |
  | H | 按手柄→move→双指 cancel | 恢复 waypoints=0，撤销步数不变 | 通过 |
  | I | 鼠标双击导线（`_gui_input`） | `wire_count=0` | 通过 |
  | J | `set_wire_waypoints` 前后求值次数 | 不变 | 通过 |
  | K | 带 waypoints 的导线在新逻辑线段中点双触 | `wire_count=0`，手柄数=线段数 | 通过 |
- 独立探针 2（`tests/fixtures/review_probe3/`，运行后已删除）：1 用例 / 5 断言 / **2 失败**，复现 P2（见缺陷清单）。
- 回归测试：
  | 受影响区域 | 执行的测试 / 验证 | 结果 |
  |---|---|---|
  | Editor 画布/导线编辑 | `canvas_test` 全量（含 6 个真实输入用例） | 通过 |
  | Core 模型 / waypoints / 作品码 | `core_model_test`（waypoints 校验/旧数据/作品码）、`persistence_test` | 通过 |
  | 触屏 / 手势 / 求值 / 关卡 / UI / 主题 / 运行器 | `touch_input_test`、`evaluator_test`、`levels_test`、`ui_flow_test`、`theme_test`、`runner_*`、`smoke_test` | 通过 |
  | T-019 求值绑定不退化 | 开关→导线/灯、撤销、整图载入相关用例 | 通过 |
- `check-docs.sh <文档根目录>` → 退出码 0（0 ERROR / 0 WARN）。
- `check-docs.sh <文档根目录> --gate g3` → 退出码 0（0 ERROR / 0 WARN）。
- `git diff --check` → 退出码 2：`tests/cases/canvas_test.gd:889: new blank line at EOF`（P3，见建议）。
- 无法执行：真机双触、手柄拖拽手感、0.5× 缩放下的命中体验（headless 无真实触摸/窗口）→ 相关结论为真实指针入口探针 + 静态分析，手感置信度下降；不影响 AC 功能判定。

## 影响面覆盖

| 影响维度 | 是否覆盖 | 证据 / 缺口 |
|---|---|---|
| 模块 / 接口 | 覆盖 | Core `Wire.waypoints` / `CircuitGraph.set_wire_waypoints`；Editor 新增 `delete_wire`、`register_wire_tap`、`drag_wire_handle`、`get_wire_handle_points`、`get_wire_handle_view_points`、`get/set_wire_waypoints`；`get_wire_points` / `_find_wire_at` / `_refresh_wires` 统一走 `route_through`；`set_handles/get_handles` 由 `_refresh_handles` 单点同步。 |
| 数据 / 配置 | 覆盖 | `waypoints` 可选；`to_dict` 恒输出数组；缺字段旧数据可读；`schema_version` 未变；作品码 round-trip 通过。 |
| 测试 / 回归 | 覆盖 | 全量 12 文件 / 1669 断言；首轮 P1 全部用真实 press/release 复现；新增用例断言视图对象（`get_wire_handle_view_points`）而非计算函数。 |
| 文档 | 覆盖 | 04 矩阵/卡片按真实用例重写；CHANGELOG 与实现一致；00/大脑断言数 1669 与实测一致；03 §2.2/§5 与实现一致。 |
| 兼容 / 迁移 / 回滚 | 覆盖 | 无迁移；不写 waypoints 即旧行为；回滚删除新增字段/方法即可。 |

## NFR 检查

| 项 | 目标 | 结果 |
|---|---|---|
| 性能 | 不新增每帧全图重算 | 满足：waypoint 变更不再 `graph_changed`/求值（独立探针求值次数不变）；拖拽仅刷新几何。删除路径仍有两次 `_refresh_wires`（继承 T-019 P3）。 |
| 安全 / 隐私 | 无新增外部输入面 | 不涉及网络/文件；waypoints 反序列化有类型/整数/缺字段校验，拒绝时不改原数据。 |
| 兼容 | 旧存档/作品码可读 | 满足（用例 + 代码）。 |
| 可观测性 | 交互失败可定位 | 删除/设置失败写 `_last_message`；手柄命中仍无提示（可接受）。 |
| 成本 | 无新增依赖/服务 | 满足（D-006）。 |

## 维度结论

| # | 维度 | 结论 | 说明 |
|---|---|---|---|
| 1 | 需求覆盖 | 满足 | AC-002-11/12 两条主交互均由真实输入路径覆盖；AC-002-8 手柄部分保持。 |
| 2 | 正确性 | 基本正确 | 手柄同步、双触判定、空白清理、几何路由、撤销均正确；丢 release 的状态泄漏见 P2。 |
| 3 | 边界与错误处理 | 部分 | 空/缺字段/非整数/非数组拒绝且不改原数据；手柄段越界返回 false；丢 release 的孤儿拖拽未处理（P2）。 |
| 4 | 安全 | 未发现问题 | 无外部输入/网络/注入面。 |
| 5 | 性能与资源 | 已检查，无阻断 | waypoint 去求值；删除路径双刷新为既有 P3。 |
| 6 | 并发与一致性 | 未发现问题 | 单线程 UI；拖拽期间不提交撤销，cancel 可回滚；双击窗口清理覆盖导线/空白/元件，未覆盖 cancel（P3）。 |
| 7 | 可维护性 | 良好 | 手柄计算集中在 `WireView.route_segments` 纯函数，同步集中在 `_refresh_handles` 单点。 |
| 8 | 测试有效性 | 满足 | 新增交互用例走 `apply_pointer_action`/`_gui_input` 并断言 `WireView` 状态；独立探针能复现首轮 P1，已不再假绿。 |
| 9 | 文档一致性 | 一致 | 04/CHANGELOG/00/大脑与实现、断言数一致；03 未改且与实现一致。 |
| 10 | 范围与风险 | 未发现越界 | 未 commit/push；01/03/05 未改；STATUS/AUTHORIZATIONS/00/大脑为交接同步（时间戳晚于 Dev 报告），代码/测试改动集中在 Editor 与 Core。 |
| 11 | 用户注释保护 | 未发现问题 | 变更文件中未扫描到 `LosAngelous:` / `LOS:` 注释，diff 无相关增删。 |
| 12 | 回归与影响面 | 覆盖 | 全量 12/1669/0；T-005/T-019 行为未退化。 |
| 13 | AC ↔ 验证追溯 | 成立 | 矩阵引用的每个用例存在且通过；关键交互断言读视图对象。 |
| 14 | NFR 目标 | 无专项目标 | 任务未定义专项 NFR；按编辑交互核查无阻断。 |
| 15 | 文档树与契约 | 合规 | check-docs 0 ERROR；报告命名规范；单一事实来源符合。 |

## 缺陷清单（按严重度降序）

### [P2] 丢失 release 时手柄拖拽状态泄漏，下一次空白拖动会移动旧导线弯折点

- 位置：`scripts/editor/canvas.gd:797-798`（越界 release 直接 `return`）、`scripts/editor/canvas.gd:848`（`_on_pointer_press` 未清理 `_handle_drag`）、`scripts/editor/canvas.gd:904-908`（`_on_pointer_move` 先消费非空 `_handle_drag`）、`scripts/editor/canvas.gd:916-930`（下一次 release 才补交撤销）
- 问题：`_input` 对画布矩形外的触摸 release 直接丢弃，`_on_pointer_release` 不会执行，`_handle_drag` 与 `_pointer_mode=HANDLE_MODE` 残留；`_on_pointer_press` 入口没有清理孤儿拖拽状态，后续任何位置的 move 仍会调用 `_apply_handle_drag` 操作旧导线；直到下一次 release 才 `_commit_undo`，此时弯折点已被移动到错误位置。
- 触发条件：触摸/鼠标在画布内按住手柄 → 拖到画布边缘外（或窗口外）抬起，release 未送达 → 下一次在画布任意位置按下并拖动（例如点空白）。
- 影响：旧导线的弯折点被移动到空白处（独立探针实测从 `(5,2)` 变为 `(16,15)`），且因为选中已被清除，用户看不到手柄；撤销记录只在后续 release 补交，无法只回退这次误操作。
- 证据：独立探针 2（真实 `apply_pointer_action` 序列，press→move 后不 release，再 press 空白→move）2 条断言失败：`期望 (5, 2)，实际 (16, 15)`（两条）。
- 建议：在 `_on_pointer_press` 入口检测非空 `_handle_drag` 并按其 `original` 回滚或直接提交，然后清空；或在 `_input` 的越界 release 分支派发 `{"type":"cancel"}`。根因（press 内 / release 外丢事件）已登记在 review-index 的 Editor 输入行，并属 T-022「移动端接入与触摸 release 修复」范围。
- 置信度：高（状态泄漏可复现）；真机触发频率中（画布非全屏或手指拖出窗口时成立）。

## 已检查且未发现问题的区域

- `_refresh_handles()` 覆盖所有选中状态变化入口：`select_wire`/`select_component`/空白清除/`_apply_snapshot`（撤销/载入）均经 `_apply_selection_visuals` 或 `_refresh_wires` 调用，取消选中即清空。
- 双击/双触语义：中点与非中点均删除；>350ms 不删除；位置相距较远不误判；空白/端口/元件起手清空窗口；删除后清空临时状态。
- 手柄拖拽：插入/移动同一弯折点、网格吸附、正交重排、撤销/重做、双指 cancel 回滚且不新增撤销步。
- 跨桥不参与手柄与命中计算；`compute_hops` 仅绘制。
- 手柄绘制不依赖命中（`_find_handle_at` 用几何计算）；命中半径与绘制尺寸常量一致。
- Core `Wire.waypoints` 的 `duplicate()`/`to_dict()`；`CircuitGraph.set_wire_waypoints` 的整数校验与拒绝不改原数据；`from_dict` 对缺失/空/非数组/缺 x/y/非整数的校验与旧数据兼容；`schema_version` 未变；作品码 round-trip。
- `graph_changed` 全仓只有 `canvas.gd:140` 内部监听，waypoint 变更去掉该信号不会漏外部刷新；撤销栈仍正常提交。
- `delete_selected` 导线分支改为复用 `delete_wire`，行为等价（选中清除、求值、撤销、信号）。
- 无调试 `print` 残留；未引入依赖。
- 无 `01-requirements.md`、`03-design.md`、`05-decisions.md` 改动；HEAD 仍为 `82062ed`，未 commit/push。

## 文档树检查

- `check-docs.sh <文档根目录>`：退出码 0（0 ERROR / 0 WARN），无未登记路径。
- `check-docs.sh <文档根目录> --gate g3`：退出码 0（0 ERROR / 0 WARN）。
- 契约变更：无。
- 报告命名：`reports/dev-2026-11-29-T-025.md`、`dev-2026-11-29-T-025-rework1.md`、`review-2026-11-29-T-025.md`、`review-2026-11-29-T-025-rework1.md` 均符合 `reports/<角色>-<日期>-<范围>.md`。
- 单一事实来源：需求仍在 01（未改）、任务/矩阵在 04、决策在 05、当前状态在 STATUS，符合。

## 文档同步检查

- `04-tasks.md` 状态：正确——T-025 总览行与任务卡均为 DONE，当前进行中为「无（返工完成，待 G3 复审）」；矩阵 AC-002-8/11/12 证据与真实用例一致；引用的用例均存在且通过。
- `CHANGELOG.md`：已更新（T-025 使用者说明），与实现一致；真机手感待 UAT 已标注。
- `03-design.md`：一致（§2.2 waypoints 可选、§5 手柄/双击规则），本次未改。

## 用户注释保护检查

- 扫描到 `LosAngelous:` / `LOS:` 注释：0 处。
- 被修改/删除/重排：0 处。

## 残留风险

- 真机双触与手柄拖拽手感未验证；0.5× 缩放下手柄命中半径 12 世界单位约 6px，可能难点中，需 UAT。
- 弯折点保存绝对网格坐标，元件移动后弯折点不跟随（既有设计选择，需另立需求）。
- 「继续添加弯折点」只能在端口相邻首段插入；既有弯折点之后只能移动该点，无法在中间追加（P3，建议在 03 §5 写明口径）。
- 端口与相邻弯折点同轴时首/末段可能垂直离开/进入（仍正交，观感待 UAT；Dev 已记录为 P3-1）。
- 双击窗口在双指 cancel 时不清空，极端情况下 cancel 后快速点击同点可能被记为双触（概率极低）。

## 建议（非阻塞）

- [P3] waypoint 变更不再发 `graph_changed`；当前全仓无外部监听者，但 03-design §2.3 第 2 条「图结构变化触发求值」未记录该例外。建议 Doc 在 §2.3 或 §5 补一句「几何（waypoints）变化只刷新绘制，不触发求值」，避免后续宿主依赖该信号做自动存档/脏标记。
- [P3] `_begin_handle_drag` 只在 `gap==0` 插入、`gap>=1` 移动，导致「中间追加弯折点」不可用；建议在 03 §5 写明「新增只发生在端口相邻段」，或在后续任务支持线段中点插入。
- [P3] 删除导线仍触发两次 `_refresh_wires`（`delete_wire` 直刷 + `graph_changed`→求值再刷），继承 T-019 的同类 P3，可后续合并。
- [P3] `MODE_WIRE` 的 release 不区分是否拖动，沿导线拖动后 350ms 内再点同点会被视为双触；建议用 InputRouter 的 moved 状态抑制拖动后的 tap 登记。
- [P3] `tests/cases/canvas_test.gd:889` 文件末尾多一个空行（`git diff --check` 报 `new blank line at EOF`），提交前可删。
- [P3] 真机 UAT：双触删除、手柄拖拽、0.5× 命中半径、端口同轴观感。

## 授权记录

- 批准的 AUTH：`AUTH-20261129-009`（A1c / commit / 范围见 `report-meta.auth_scope`；证据为本报告；幂等键 `CR-001:T-025:commit:A1c`）。提交时请回填实际 commit 哈希（`finish-report.sh --backfill --auth AUTH-20261129-009 --commit <hash>`）。
- 拒绝或升级的请求：无。
- 本轮 G3 结论接受：未接受（Review 不得自批；由 Steward 或用户记 WORKLOG `gate=G3`，不写台账）。
- 越界检查：Dev 未 commit/push，未改 01/03/05；STATUS/AUTHORIZATIONS/00/大脑/04 总览的改动时间戳晚于 Dev 报告，属交接同步，未发现 T-025 实现期间的 A1w 越界。

## 上下文增量

- 评审范围：T-025 返工第 1 轮（工作区未提交，HEAD=82062ed）。
- 发现的过期信息：Dev 返工报告「未更新 CHANGELOG/STATUS/AUTHORIZATIONS/PROJECT_BRAIN、建议 Doc 将 1644 同步为 1669」与实际工作区不符——上述文件已在 19:50–19:55（报告 19:47 之后）被同步为 1669/T-025 状态，但无对应 Doc WORKLOG 行；建议 Steward 在 G2.5 记一行来源。
- review-index 更新：是（新增「Editor 导线编辑（返工复审）」行：丢 release 状态泄漏 P2 + 手柄/双触回归检查要点）。

## 下一步交接

- 有条件通过 → Meta Agent（G4 复核）/ 同时由 Doc 或 Steward 记 G3 接受。
- 携带材料：本报告、Dev 返工报告、首轮评审报告、基线 HEAD `82062ed`、R-002 v3 / AC-002-11/12、全量测试 12/1669/0。
- 给 Meta 的 Prompt（可直接复制）：

  【项目路径】D:/PROJECT/LosandZaiye
  【本次范围】T-025（CR-001，R-002 v3 / AC-002-11、AC-002-12）返工第 1 轮复审；基线 HEAD=82062ed（工作区未提交）
  【已有材料】`LosAngelousDocs/reports/review-2026-11-29-T-025-rework1.md`（有条件通过）、`reports/review-2026-11-29-T-025.md`（首轮不通过）、`reports/dev-2026-11-29-T-025-rework1.md`、`reports/dev-2026-11-29-T-025.md`；全量测试 12 文件 / 1669 断言 / 0 失败；check-docs g3 = 0 ERROR
  【复核重点】P2：丢 release 时 `_handle_drag` 泄漏（canvas.gd:797,848,904-908），确认移交给 T-022 且不阻塞本批；A1c 已批准 `AUTH-20261129-009`，提交范围见报告 auth_scope（排除 01/03/05、.tmp_archify.md、.vscode/）
  【文档位置】D:/PROJECT/LosandZaiye/LosAngelousDocs
  【授权】Review 仅评审并批准 A1c，未 commit；commit 由持有 A1c 的一方执行并在台账回填哈希

结论：有条件通过
