# 02 — 架构

> 维护者：Doc Agent ｜ 状态：G1 待确认 ｜ 最近更新：2026-11-29
> 本文件是架构的完整落点；`PROJECT_BRAIN.md` §2 只放一行索引。

## 系统上下文

单机离线 2D 游戏，无服务端。Godot 引擎负责渲染、输入、场景与文件系统。

```text
玩家输入（鼠标/触摸）
   → 编辑器交互层（Editor: canvas / input_router）
   → 电路模型（Core: CircuitGraph）
   → 求值引擎（Core: CircuitEvaluator）
   → 视图刷新（Editor: component_view / wire_view）
   ↔ 存档 / 作品码（Persistence）
   ↔ 关卡判定（Levels）
```

## 模块表

| 模块 | 路径 | 职责 | 不负责 | 依赖 |
|---|---|---|---|---|
| Core 模型 | `scripts/core/` | 元件/端口/导线的数据结构、增删改、序列化、校验 | 输入、绘制、存盘路径 | 无（纯 GDScript/RefCounted） |
| Core 求值 | `scripts/core/circuit_evaluator.gd` | 脏标记求值、逻辑门语义、反馈环处理、发信号 | UI 状态、持久化 | Core 模型 |
| Editor | `scripts/editor/`、`scenes/editor/` | 画布、拖放、连线、选择、缩放、撤销 | 规则判定、存档格式 | Core、UI 主题 |
| Levels | `scripts/levels/`、`resources/levels/` | 关卡加载、元件限制、真值表判定、通关状态 | 通用编辑能力 | Core、Persistence |
| Persistence | `scripts/persistence/` | 本地存档、进度、作品码编解码 | 网络 | Core |
| Services | `scripts/services/` | `ShareService` 抽象与本地实现 | 真实云请求（v0.1 无） | Persistence |
| UI | `scripts/ui/`、`scenes/ui/` | 主菜单、关卡选择、设置、路由、安全区 | 电路逻辑 | Persistence、Levels |
| Autoload | `scripts/autoload/` | `AppState`（当前文档/进度/设置）、`Router` | 业务规则 | 以上 |

## 关键数据流

1. **放置元件**：palette 拖拽 → canvas 计算落点 → `CircuitGraph.add_component()` → 生成 `ComponentView` → 求值入队。
2. **连线**：端口按下 → 拖拽预览 → 命中目标输入端口 → `CircuitGraph.connect_ports()`（校验单入线）→ `WireView` → 求值入队。
3. **求值**：任何图变更 → `CircuitEvaluator.mark_dirty()` → 在 `_process` 或下一帧批量求值 → 更新元件状态 → 发 `signal_evaluated(component_id, value)` → 视图改色。
4. **关卡判定**：玩家点「运行/检查」或自动检测 → `TruthTableChecker` 遍历输入组合，临时设置输入值 → 求值 → 读取指定输出元件 → 比对 → 返回 `{pass, failures[]}`。
5. **存档**：`CircuitGraph.to_dict()` → JSON → `user://saves/<slot>.json`；作品码 = 规范化 JSON + 版本 + 校验 → Base64。
6. **导入**：Base64 解码 → 版本检查 → 校验和 → `from_dict()` → 校验通过才替换当前画布（失败保持原状）。

事务边界：导入、关卡判定、读档都以「先在临时对象上构建并校验，成功后再切换」为原则，避免半成品污染当前状态。

## 外部依赖

| 依赖 | 用途 | 失败模式 | 超时/重试 |
|---|---|---|---|
| Godot 4.7.2 引擎 | 全部运行时与导出 | 版本不一致时工程可能打不开 | 固定版本；不用插件 |
| Android SDK/JDK | APK 导出 | 路径未配置则导出失败 | 构建期失败即报错，不静默 |
| TapTap 开发者平台 | 发行 | 版号缺失无法上架 | 非开发期依赖 |

## 技术选型

- **Godot 4.7.2 + GDScript**：用户指定；2D 节点树与信号机制适合电路图；跨 PC/Android 一套代码。
- **不引入第三方插件**（含测试框架）：减少依赖审批与版本风险；自建 headless 测试脚本。
- **纯 2D 程序化绘制 + 像素风渲染**：960×540 基底、整数缩放、最近邻、有限调色板；首版无美术资源依赖，降低包体与制作成本。
- **JSON 存档 + Base64 作品码**：可读、可校验、易跨设备复制。
- **单场景 + 多面板**（编辑器）与**独立 UI 场景**（菜单）并存：编辑体验不被页面切换打断。
