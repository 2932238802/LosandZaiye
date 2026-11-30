# 03 — 设计（接口 / 数据模型 / 流程 / 配置）

> 维护者：Doc Agent ｜ 状态：G1 待确认 ｜ 最近更新：2026-11-29
> 接口、数据模型、流程与配置的唯一落点。

## 1. 工程与目录约定

```text
project.godot
run.bat          # Windows 双击启动（转发 --headless / 其它参数）
export_presets.cfg
scenes/
  main.tscn
  editor/  component_view.tscn  wire_view.tscn  canvas.tscn  palette.tscn
  ui/      main_menu.tscn  level_select.tscn  settings.tscn
scripts/
  core/          circuit_graph.gd  component_def.gd  component_registry.gd
                 port.gd  wire.gd  circuit_evaluator.gd  logic_gate.gd
  editor/        canvas.gd  input_router.gd  component_view.gd  wire_view.gd
                 palette.gd  selection.gd  undo_stack.gd
  levels/        level_def.gd  level_runner.gd  truth_table_checker.gd
  persistence/   save_manager.gd  codec.gd  progress.gd
  services/      share_service.gd  local_share_service.gd
  ui/            router.gd  main_menu.gd  level_select.gd  settings.gd  safe_area.gd
  autoload/      app_state.gd
resources/
  components/    （不建 .tres：六类元件由 ComponentRegistry 程序化注册，见 D-007）
  levels/        01_wire.json  02_and.json  03_or.json  04_not.json  05_xor.json
  theme/         theme.tres
tests/
  run_tests.gd   cases/
assets/          icons/  (Android 图标等)
```

- Godot：2D 渲染，基础分辨率 960×540（像素风低分辨率基底），`stretch/mode=canvas_items`、`aspect=expand`、`scale_mode=integer`，纹理过滤最近邻；Android 锁定横屏。
- 语言 GDScript；不使用 C#；不引入插件。

## 2. 电路数据模型

### 2.1 元件类型注册表

| type | 显示名 | 输入端口 | 输出端口 | 备注 |
|---|---|---|---|---|
| `input_switch` | 输入开关 | — | `out` | 玩家可点击切换开/关 |
| `output_lamp` | 输出灯 | `in` | — | 高电平点亮 |
| `and_gate` | 与 | `a`,`b` | `out` | 两输入与 |
| `or_gate` | 或 | `a`,`b` | `out` | 两输入或 |
| `not_gate` | 非 | `a` | `out` | 取反 |
| `xor_gate` | 异或 | `a`,`b` | `out` | 两输入异或 |

端口值类型：`bool`（高/低）。后续可扩展 `int` 总线，v0.1 不做。

### 2.2 电路文档 JSON（存档与作品码共用）

```json
{
  "schema_version": 1,
  "kind": "circuit",
  "id": "c-8f3a1b",
  "name": "我的第一个电路",
  "author": "",
  "created_at": "2026-11-29T12:00:00Z",
  "updated_at": "2026-11-29T12:05:00Z",
  "components": [
    { "id": "sw1", "type": "input_switch", "pos": { "x": 2, "y": 3 }, "rotation": 0, "state": true },
    { "id": "lamp1", "type": "output_lamp", "pos": { "x": 8, "y": 3 }, "rotation": 0 }
  ],
  "wires": [
    { "id": "w1", "from": { "component": "sw1", "port": "out" },
      "to": { "component": "lamp1", "port": "in" }, "waypoints": [] }
  ]
}
```

- `components[].rotation` 为 0/90/180/270（视图旋转，端口随动）；`components[].name` 可选字符串 ≤24 字符，默认按类型生成 `SW_1/AND_1...`（同类型序号递增；关卡固定元件有 label 时沿用 label），显示在元件正上方；`components[].note` 可选字符串 ≤40 字符，默认空；name/note 均随本地存档与作品码保存；旧档缺失时按空字符串/默认名处理。
- `wires[].waypoints` 可选：数组元素为整数像素坐标 `{x,y}`，用于保存玩家拖拽出的弯折点；不要求 32px 网格倍数，空数组或缺失时按默认三段正交路由。旧版按 32px 网格写入的弯折点会按像素解释而几何错位；v0.1 未发布、无生产存档，暂不做迁移，如后续需要兼容另立任务并加版本标记。

校验规则：

- `schema_version` 必须存在且为整数；高于当前支持版本 → 拒绝导入/读取并提示。
- `components[].type` 必须在注册表白名单内；未知类型 → 拒绝并指出类型名。
- `id` 唯一；`pos` 为网格整数坐标。
- 每条 wire 的 from 必须是输出端口、to 必须是输入端口；不允许输出→输出。
- 一个输入端口最多一条入线；导入时若冲突 → **整份拒绝并报告**（不静默，符合 AC-001-5）。
- `name` 长度 ≤ 40 字符，`author` ≤ 24 字符；拒绝控制字符与 `<>:"/\|?*`（D-010，可调）。
- 反序列化只接受上述白名单字段与类型，未知字段忽略且不报错（前向兼容）。

### 2.3 求值语义

1. 值为 `bool`；未连接输入 = `false`。
2. 求值触发：图结构变化、开关状态变化、关卡判定切换输入；**不每帧全图重算**。
3. 求值方式：按组件 ID 排序做确定性迭代；DAG 场景一轮内完成，含环场景最多 `max(50, N*2)` 轮。
4. 环判定：超过轮次上限仍未收敛 → 标记该子图为 `oscillating`，保持最后一次值，UI 以红色边框提示（v0.1 稳定，不闪烁），不崩溃、不无限循环。
5. 结果信号：`signal_evaluated(component_id: String, outputs: Dictionary)`；视图只读取结果，不参与计算。
6. 单输入端口被重复连接：`CircuitGraph.connect_ports()` 返回失败并给出原因；编辑器负责提示与替换策略（默认替换旧线）。
7. API 命名：`connect_ports(from_component, from_port, to_component, to_port)` / `disconnect_ports(from_component, from_port, to_component, to_port)` / `remove_wire(wire_id)`——避免与 Godot `Object.connect/disconnect` 原生方法重名；断线按端点匹配。
8. 模型只读访问（T-016）：`get_component()` / `get_components()` 返回字典副本；`get_wire()` / `get_wires()` 返回 `Wire` 副本（`Wire.duplicate()`，字段值相同、对象独立）。修改返回值不影响内部图；导线拓扑只能经 `connect_ports()` / `disconnect_ports()` / `remove_wire()` 改变，整图替换只经 `from_dict()`。求值器与编辑器读取导线一律使用副本，不得依赖对象同一性。**限制说明**：GDScript 下划线字段无强制可见性，`_wires` / `_components` 仅是命名约定；在外部直接访问或改写内部字段属违约用法，Code Review 一律拒绝。

### 2.4 导线交叉绘制（跨桥 / hop）

- 两条导线**正交**相交、且交点距线段端点 ≥ `HOP_MARGIN=12px` 时，后绘制的一条在交点处做半径 12px 的跨桥（桥宽 24px）：水平线上下跨，垂直线左右跨。同向重叠或拐角相接不算交叉，不画桥。
- **方向规则**：必须从入线侧绕出——向右走时先左后右，向左走时先右后左；向上走时先下后上，向下走时先上后下。绕行段不得回穿被跨线，否则视觉上等于没跨。
- 桥线带背景色光晕（`HALO_WIDTH=16px`，线宽 4px，导线两侧各 6px casing），遮住下方导线，视觉上明确「跨过」而非连接；光晕颜色 = 画布背景色 `#F4F5F2`。
- 跨桥不改变拓扑：两条线在交点处电气上不相连。
- 同一条线连续跨桥时，桥间距 ≥ 32px，避免识别困难。
- 桥线颜色仍随自身信号变化（高 `#16A34A` / 低 `#A8ADB3`）；光晕不参与信号表达。
- 若两条线在端口处相交，则不画桥，按端口连接规则处理。

### 2.5 性能约束

- 200 元件 / 400 导线的一次全图求值目标 < 16ms（PC 参考）；仅图变更时触发。
- 导线与元件视图复用节点或批量绘制；不为每根线创建独立控制节点的高频更新。

## 3. 关卡定义

### 3.1 关卡 JSON

```json
{
  "schema_version": 1,
  "id": "L02",
  "order": 2,
  "title": "与门：两个都按下才亮",
  "hint": "把 A、B 接到「与」的两个输入，把输出接到灯。",
  "allowed_components": ["and_gate"],
  "fixed_components": [
    { "id": "A", "type": "input_switch", "pos": {"x":1,"y":1}, "label": "A", "state": false },
    { "id": "B", "type": "input_switch", "pos": {"x":1,"y":4}, "label": "B", "state": false },
    { "id": "Y", "type": "output_lamp", "pos": {"x":9,"y":2}, "label": "Y" }
  ],
  "goal": {
    "type": "truth_table",
    "inputs": [ {"component": "A", "key": "A"}, {"component": "B", "key": "B"} ],
    "outputs": [ {"component": "Y", "key": "Y"} ],
    "table": [
      {"A": false, "B": false, "Y": false},
      {"A": false, "B": true,  "Y": false},
      {"A": true,  "B": false, "Y": false},
      {"A": true,  "B": true,  "Y": true}
    ]
  }
}
```

- 固定元件由关卡预置、不可删除；玩家只能添加 `allowed_components` 中的元件并连线。
- `goal.inputs[]/outputs[]` 的 `port` 可选；缺省时按元件的唯一输入/输出端口解析，多端口元件必须显式写 `port`。
- `goal.table` 必须覆盖全部输入组合（2^n 行），缺行、重复组合、未知键一律拒绝加载。
- 判定器按 `table` 逐行设置输入开关 → 求值 → 读取输出灯 → 比对；失败返回行号、期望、实际。
- 关卡 1 允许元件为空（只连线）；关卡 2–5 分别允许 and / or / not / xor。

### 3.2 关卡列表

| order | id | 主题 | 新概念 |
|---|---|---|---|
| 1 | L01 | 点亮灯泡 | 端口与导线 |
| 2 | L02 | 与门 | AND |
| 3 | L03 | 或门 | OR |
| 4 | L04 | 非门 | NOT |
| 5 | L05 | 异或门 | XOR |
| 6（可选） | L06 | 半加器 | AND + XOR 组合 |

- L06 为 L05 后的可选挑战，**不参与 5 关解锁链**；自由创造解锁仍只看 L01–L05。

## 4. 存档、进度与作品码

### 4.1 本地存档

- 进度：`user://progress.json` → `{ "schema_version": 1, "completed_levels": ["L01"], "settings": { "volume": 0.8 }, "graduation_seen": false }`
- 作品：`user://saves/index.json` + `user://saves/<save_id>.json`（内容为 2.2 的电路文档）。
- 自动存档：`user://autosave/`（应用切后台时由 Canvas 写当前图；自由模式固定 id `freeplay`，启动恢复入口由 T-022 接入）。
- 写入策略：先写 `<file>.tmp` 再原子替换；Android `NOTIFICATION_APPLICATION_PAUSED` 时立即落盘。

### 4.2 作品码格式

```text
ZW1-<base64url(utf8(compact_json))>-<crc32_hex>
```

- `compact_json`：电路文档规范化（字段排序、无多余空白）。
- 校验：解码后核对 CRC32；失败 → 明确提示「作品码损坏或不完整」。
- 长度限制：作品码建议 ≤ 64KB；超出时提示「电路过大，无法生成作品码」。

### 4.3 分享服务接口

```gdscript
class_name ShareService
extends RefCounted

# publish(doc) -> { ok: bool, code: String, error: String }
# fetch(code)  -> { ok: bool, doc: CircuitGraph, error: String }
# list(query)  -> Array[Dictionary]  # { save_id, name, author, updated_at }
func publish(doc: Variant) -> Dictionary
func fetch(code: String) -> Dictionary
func list(query: Dictionary = {}) -> Array
```

- `publish` 只接收电路文档（`CircuitGraph` 或任何提供 `to_dict()` 的文档对象），作品码内的元数据直接取自文档本身；无独立 `meta` 参数（与 `scripts/services/share_service.gd`、`local_share_service.gd` 一致）。
- `list` 元素键为 `save_id`（不是 `id`），与 `SaveManager.list()` 返回一致。

- 返回值为 `Dictionary` 信封（D-011）：UI 只读字段，不依赖新增 Resource 类型。
- `publish` 生成的 `code` 即 4.2 的作品码；CRC32 覆盖 `compact_json` 的 UTF-8 字节，长度上限按作品码字符串 64KB 计。
- 进度文件损坏 / 高版本 / 字段类型错误时回落默认值并返回提示，保留原文件不静默覆盖；音量默认 0.8 且截断到 0~1。
- `save_id` 仅允许 `[A-Za-z0-9_-]`、长度 1~64，禁止 `index` 与路径分隔符（D-012）。
- v0.1：`LocalShareService` 实现（publish/fetch 走本地码或剪贴板；list 返回本地作品）。
- 后续：`HttpShareService` 实现同一接口，UI 不感知差异。
- 默认由 `AppState.share_service` 注入，便于测试替换。

## 5. 编辑器交互规格

| 操作 | 鼠标 | 触摸 |
|---|---|---|
| 放置元件 | 从元件栏拖到画布松手 | 从元件栏拖到画布松手 |
| 移动元件 | 按住元件拖 | 单指拖元件 |
| 连线 | 从输出端口拖到输入端口 | 单指从端口拖到端口 |
| 取消连线 | 拖到空白松手 | 拖到空白松手 |
| 选择 | 点击元件/导线 | 点击元件/导线 |
| 删除 | Delete 键 / 删除按钮 | 选中后点删除按钮 |
| 平移画布 | 中键拖 / 空白处右键拖 | 双指拖 |
| 缩放 | 滚轮 | 双指捏合 |
| 切换开关 | 点击开关 | 点击开关 |

规则：

- 端口吸附半径：≥ 24px（1x），命中优先于元件体拖动。
- 画布为无限平移：世界坐标不设内容包围盒限制，可平移到空白区域继续放置；空白区域仍按 32px 网格绘制；缩放范围 0.5×–2.0×。内容可能被移出视口，提供「适应内容/回到内容」控件（快捷键 + 图标按钮）保证可找回，不再用平移钳制。
- 双指手势开始后，取消当前单指连线预览。
- 关卡内元件栏必须按 `allowed_components` 过滤/禁用；固定元件只读。拖入不允许的元件时拒绝并在玩法 UI 显示原因，不得静默失败；L01 只连线，元件栏可置灰并提示「本关只需连线」。
- 导线编辑（对齐 draw.io）：单击导线选中后，显示三类手柄——两端端点手柄（只标示连接位置，v1 不可拖动重接）、每个已有弯折点的独立手柄、每条逻辑线段中点的插点手柄。拖动弯折点手柄直接移动该弯折点；拖动中点手柄在该线段插入新弯折点，插入后同一手柄继续跟手，不再额外产生手柄。手柄命中优先级：弯折点 > 中点 > 导线体。双击弯折点手柄删除该弯折点并合并线段；双击导线体仍按 AC-002-11 删除整条导线。
- 弯折点使用整数像素坐标（吸附到整数像素），不强制 32px 网格；元件仍按 32px 网格。`waypoints` 仍为整数 `{x,y}`，旧存档兼容。
- 共线合并：拖动弯折点时，若其与相邻锚点落在同一行/列（间距 ≤4px 时先吸附到该行/列），释放后删除该冗余弯折点并合并两段；多个连续共线弯折点一次性折叠；合并后若只剩两端口默认路由则清空 `waypoints`。一次拖动只提交一步撤销。
- 跨桥只影响绘制，不参与手柄与逻辑线段计算；手柄按 `waypoints` 路由后的逻辑线段计算，每条逻辑线段一个中点，弯折点手柄不因跨桥增减。
- 关卡玩法页布局（960×540，移动端主线）：画布铺满安全区；左侧 6 个 48×48 悬浮方形工具图标（名称 tooltip，不显示宽文字条）；右侧详情栏悬浮（约 200px）；系统按钮（齿轮/帮助/返回）固定右上角；标题左上；底部重置/下一关/状态悬浮。默认不显示目标图标/目标图形行。所有浮层注册触摸屏蔽，不遮挡关键画布操作；关卡选择不显示状态小点文字，用 24×24 状态图标。
- 目标真值表/完整提示默认隐藏，通过顶栏「?」面板按需展开；帮助面板可覆盖画布空白区域，但不得遮挡工具栏、系统按钮与底部操作。自由创造的可选目标按同样规则展示。
- 元件详情（工作台）：长按/选中画布内已放置元件，右侧滑出详情栏（宽约 200px，覆盖画布右侧）；点空白/选导线/Esc 隐藏。内容：只读 ID、可编辑名称（≤24，默认 `TYPE_n`）、可编辑备注（≤40）、顺/逆时针旋转、类型、位置、端口与开关状态。名称以小字显示在元件正上方；输入聚焦时详情栏滚动/上移到软键盘上方，键盘关闭恢复。详情栏开关不改变画布选中状态；名称/备注失焦/回车即写模型并可撤销。
- 单击元件只切换选中（多选预留），不打开详情。长按元件：触屏/鼠标按住约 500ms 打开右侧详情栏，真值表作为详情内只读区块（AND/OR/NOT/XOR 全组合；开关/灯状态映射；组合单元无真值表）；移动超过阈值取消长按并继续拖动；点空白/Esc 关闭，不改变电路与选中。
- 旋转：顺/逆时针每次 90°，`rotation` 四态循环；端口位置随旋转，导线重路由，标签保持正向可读；旋转计入撤销/重做并随存档/作品码保存。
- 右上角设置按钮（齿轮）：菜单包含返回主页、设置、关闭；键盘 Esc 关闭菜单，不遮挡画布关键操作。
- 撤销/重做基于图快照（JSON dict），上限 20 步；新操作清空重做栈。
- **元件栏拖入 = 创建完整元件实例**：必须复用同一 `ComponentDef` 与 `ComponentView`，带完整端口、可连线、可求值；不得使用无端口的简化令牌。预置元件与拖入元件只差 `fixed` 标记，不差外观与端口。

## 6. 视觉规范：明亮像素风（黑白灰主色）

原则：**明亮浅底 + 黑色描边 + 深色文字**，保证高对比与辨识度；**彩色只作状态/类型提示**（高电平、元件类别色带、选中、错误、振荡），不铺大面积彩色。低分辨率基底 + 整数缩放 + 最近邻；坐标与线条落在整数像素；不启用线性过滤与抗锯齿。首版不依赖外部贴图，形状用 `_draw()` 绘制。

### 6.1 调色板

基础色（承担结构与 UI，占比 ≥ 85%）：

| 用途 | 颜色 | 说明 |
|---|---|---|
| 画布背景 | `#F4F5F2` | 明亮中性灰白 |
| 页面背景 | `#E9EBE7` | 画布外的深一档浅灰（仅预览页/宿主背景） |
| 网格点 | `#D7DAD5` | 32px 间距 |
| 描边 | `#000000` | 统一 2px 深色描边 |
| 元件体 | `#FFFFFF` | 白色主体 |
| 面板/顶栏 | `#FFFFFF` | 侧栏、顶栏、弹窗 |
| 次级填充 | `#E8EAE7` | 次级按钮、表头 |
| 正文 | `#111315` | 近黑 |
| 次要文本 | `#5F6670` | 灰 |

提示色（只用于状态与类型识别，占比 ≤ 15%）：

| 用途 | 颜色 | 使用位置 |
|---|---|---|
| 高电平 | `#16A34A` | 导线/端口（低电平用 `#A8ADB3` 灰） |
| 开关类型 | `#E0A800` | 元件顶部 10px 色带 |
| 灯类型 | `#E8730C` | 元件顶部 10px 色带 / 点亮光晕 |
| AND | `#2E9E5B` | 元件顶部 10px 色带 / 指示点 |
| OR | `#1E88C7` | 同上 |
| NOT | `#8B4BC2` | 同上 |
| XOR | `#D64545` | 同上 |
| 选中 | `#111315` | 黑色虚线外框（浅底上最醒目） |
| 错误/振荡 | `#D93025` | 红色描边（v0.1 稳定，不闪烁） |

规则：

- 背景、面板、按钮、表格底色一律取浅灰/白色；彩色只出现在小面积提示（顶部色带、状态灯、高电平导线），单处不超过 64×64。
- 元件体白底黑描边，保证在明亮背景上仍然清晰；文字一律深色。
- 高/低电平除色相外必须有明度差（≥30%），照顾色弱玩家。
- 主按钮用黑底白字（最强识别）；次级按钮用白/浅灰底 + 黑字；彩色圆点只用于标识功能含义。
- 避免大面积彩色背景、渐变与半透明叠色；保持像素风的硬边缘。

### 6.2 尺寸与像素对齐

- 网格 32px；元件 64×64（占 2×2 格）；端口直径 8px，热区 24px。
- **所有元件统一 64×64 矩形体**（SW/LAMP/AND/OR/NOT/XOR）；类型仅由顶部 10px 色带、标签与端口数量/编号区分，不使用 D 形、三角、盾形等异形轮廓。
- 所有绘制坐标取整；1× 缩放下直线不出现半像素模糊。
- 描边 2px；选中描边 4px；不使用圆角抗锯齿阴影。
- 值变化用 80ms 颜色切换（阶梯，不用平滑插值），保持像素感。

### 6.3 UI 主题

- 按钮/面板/弹窗使用浅灰白底 + 2px `#000000` 描边 + 硬阴影；不使用系统默认圆角/阴影控件外观。
- 主按钮：黑底白字；次按钮：白底或 `#E8EAE7` 底 + 黑字；危险/错误用 `#D93025` 仅作小面积提示。
- 文本使用引擎默认字体，字号取整数（正文 ≥ 16px 等效）；后续可替换为 OFL 像素字体（需单独授权与登记）。
- 非状态类装饰不得使用大面积彩色；彩色块面积单处不超过 64×64。`

## 7. 配置项

| 配置 | 值 | 位置 |
|---|---|---|
| 基础分辨率 | 960×540 | `project.godot` |
| 拉伸模式 | `canvas_items` / `expand` / `scale_mode=integer` | `project.godot` |
| 纹理过滤 | 最近邻（Nearest） | `project.godot` |
| 2D 像素对齐 | `snap_2d_transforms_to_pixel=true`、`snap_2d_vertices_to_pixel=true` | `project.godot` |
| 2D 抗锯齿 | `msaa_2d=0` | `project.godot` |
| Android 方向 | 横屏 | `project.godot` |
| 渲染器 | 移动端兼容（Mobile） | `project.godot` |
| 版本号 | `0.1.0` | `project.godot` `application/config/version` |
| 存档目录 | `user://` | Godot 默认 |

## 8. 待定事项

- 撤销栈上限、端口吸附半径、配色可在 T-005 实测后微调（不改变 AC 语义）。
- Android 导出模板与 SDK 路径需在 T-011 前确认。

## 9. 核心体验与教学节奏（game-design-experience）

### 9.1 体验陈述

> 让零基础玩家在碎片时间里亲手拼出会运行的电路，获得「我造出来了」的掌控感。

### 9.2 场景约束（可排除方案）

- 手机横屏，单次 5–15 分钟，随时中断 → 排除长教程与强制连续任务。
- 触屏单指/双指混合，无键盘 → 排除快捷键依赖。
- 离线、低失败成本 → 排除惩罚性失败、实时多人、必须联网的社区。

### 9.3 体验特征 → 表达手段

| 体验特征 | 表达手段 | 验证方式 |
|---|---|---|
| 立刻看到因果 | 连线后灯/导线 1 帧内变化；开关即时反馈 | 首次尝试即可点亮，不设限时 |
| 逐步胜任 | 每关只引入一个概念：线 → AND → OR → NOT → XOR | 按玩家自己的节奏，不设限时 |
| 创造所有权 | 自由模式空白板 + 作品码 + 命名 | 通关后 1 分钟内能放下第一个元件 |
| 安全试错 | 无失败态、删除/重置、振荡只提示 | 玩家愿意反复改线 |

### 9.4 兴趣曲线与改造

- 钩子：L01 一根线点亮灯（不设限时）。
- 上升：L02 AND、L03 OR，每关一个新概念。
- 峰值：L05 XOR 的「原来异或能这样」。
- 低谷：5 关刚通、进入空白沙盒时不知道做什么。
- 恢复：毕业时刻 + 可选「半加器」顶点关 + 沙盒种子电路。

改造清单（按优先级）：
1. L01 只留一根线，不堆元件库；不设限时。
2. L05 后加可选「半加器」顶点关，作为教学峰值。
3. 通关自由模式时给「装机完成」毕业反馈，并预放半成品电路 + 一个可选目标。
4. 沙盒第一个可选目标：「两个开关都开灯才亮」，不计失败。
5. 反馈保持即时：开关、灯、导线颜色 1 帧内变化；错误只提示不惩罚。
6. 去 PPT 化：默认页只留短标题 + 画布/工具栏，不显示目标图形/目标图标；长提示/真值表收进「?」；满足真值表自动通关，用成功反馈替代常驻说明文字；不设倒计时。

### 9.5 风险

- 教学过长 → 玩家在自由模式前流失：控制 5 关总时长 10–15 分钟。
- 空白沙盒 → 通关后无事可做：必须提供种子电路与首个可选目标。
- XOR 难度跳变：L05 前用 L04 NOT 做一次「反向」铺垫，失败只提示不惩罚。
