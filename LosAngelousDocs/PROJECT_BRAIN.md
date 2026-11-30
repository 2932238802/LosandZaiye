# LosandZaiye — 项目大脑

> 所有 Agent 开工第 0 步读本文件；只读与任务相关的模块卡，不要通读全仓库。
> 状态：L2（开发中）｜ 最后验证：2026-11-30（全量 2990 断言 / 0 失败）
> 维护：稳定事实由 Doc 更新；增量由 Steward 在 G2.5 合并；代码级细节不写进来。

## 1. 一分钟地图

- 一句话：**LosandZaiye**——明亮黑白灰像素风的逻辑电路拼装沙盒：拖动与/或/非/异或等元件、连导线、搭出会跑的电路；5 关递进教学后开放自由创造，作品可用作品码分享。
- 入口：`scenes/main.tscn`（T-001 创建）；Autoload `AppState`、`Router`。
- 运行方式：Windows 双击 `run.bat`；或 `"D:/SOFT/Godot/Godot_v4.7.2-stable_win64.exe" --path .`；无头冒烟见 §5。
- 文档根目录：`D:/PROJECT/LosandZaiye/LosAngelousDocs`
- 记录根：文档根（`LosAngelousDocs/`）
- 文档树契约：`LosAngelousDocs/DOCS_CONTRACT.md`
- LosSKILL 路径（`$LOSSKILL_HOME`）：`D:/PROJECT/LosSKILL`（所有脚本用 `$LOSSKILL_HOME/scripts/...`）
- 技术栈：Godot 4.7.2 stable + GDScript（2D，PC/Android）；不引入第三方插件。
- 发行目标：TapTap 中国大陆首发（需软著+版号）；v0.1 只交付可安装测试包。

## 2. 架构与边界

| 模块 | 路径 | 职责 | 不负责 |
|---|---|---|---|
| Core 模型 | `scripts/core/` | 电路图数据结构、校验、序列化 | 输入、绘制、存盘路径 |
| Core 求值 | `scripts/core/circuit_evaluator.gd` | 脏标记/有限轮次求值、环检测、结果信号 | UI 状态、持久化 |
| Editor | `scripts/editor/`、`scenes/editor/` | 画布、拖放、连线、选择、缩放、撤销 | 规则判定、存档格式 |
| Levels | `scripts/levels/`、`resources/levels/` | 关卡加载、元件限制、真值表判定、解锁 | 通用编辑能力 |
| Persistence | `scripts/persistence/` | 本地存档、进度、作品码编解码 | 网络 |
| Services | `scripts/services/` | `ShareService` 抽象 + 本地实现 | 真实云请求（v0.1 无） |
| UI | `scripts/ui/`、`scenes/ui/` | 主菜单/关卡选择/设置/路由/安全区 | 电路逻辑 |
| Autoload | `scripts/autoload/` | `AppState`（当前文档/进度/设置/分享服务） | 业务规则 |

数据流：

```text
输入(鼠标/触摸) → editor(canvas/input_router) → circuit_graph
  → circuit_evaluator(脏标记, 图变更时触发) → signal_evaluated
  → component_view 刷新颜色
旁路：save_manager / codec（user://）、level_runner + truth_table_checker、share_service
```

详见 `LosAngelousDocs/02-architecture.md` 与 `03-design.md`。

## 3. 不变量（改之前先确认）

- [ ] 存档与作品码必须带 `schema_version`；高版本数据必须拒绝，不得静默降级。
- [ ] 一个输入端口最多一条入线；输出→输出、输入→输入连线一律非法。
- [ ] 求值只在图结构/开关/判定切换时触发，不得每帧全图重算。
- [ ] 反馈环必须在有限轮次内结束并标记振荡，不得卡死主线程。
- [ ] UI 不得直接写文件；存档必须经 `SaveManager`，分享必须经 `ShareService` 接口。
- [ ] 第一版必须离线可玩，不引入网络依赖与统计 SDK。
- [ ] 业务代码只放在 `scripts/`、`scenes/`、`resources/`；文档只放在 `LosAngelousDocs/` 已登记路径。

## 4. 契约

- 接口：`ShareService.publish/fetch/list`（`scripts/services/share_service.gd`）；`CircuitEvaluator.signal_evaluated(component_id, outputs)`。
- 数据模型：电路文档 JSON、关卡 JSON、进度 JSON、作品码格式 → `LosAngelousDocs/03-design.md` §2–§4。
- 配置：基础分辨率 960×540、`canvas_items`/`expand`/PC 使用 `scale_mode=integer`；移动端运行时 fractional 铺满（最近邻不变）、纹理过滤最近邻、Android 横屏、版本 `0.1.0`；视觉为明亮浅底 + 黑白灰主色 + 彩色提示，调色板与像素规范见 `03-design.md` §6。
- 环境：Godot 4.7.2 可执行文件路径见 §5；Android SDK/JDK 路径待 T-011 确认。

## 5. 验证命令

| 改动 | 命令 | 最后验证 |
|---|---|---|
| 默认冒烟 | `"D:/SOFT/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --quit` | 2026-11-29 通过（EXIT=0） |
| 单元测试 | `"D:/SOFT/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script tests/run_tests.gd` | 2026-11-30 通过（13 文件 / 2990 断言 / 0 失败） |
| Android 导出 | `"D:/SOFT/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless --export-debug "Android" build/android/game.apk` | 未执行（待 T-011） |

## 6. 热点与雷区

| 区域 | 风险 | 触发信号 | 处理 |
|---|---|---|---|
| 求值引擎 | 反馈环/性能退化 | 卡顿、无限循环、帧率掉 | 有限轮次 + 振荡标记；200 元件基准 |
| 触屏输入 | 拖元件与平移画布冲突 | 真机误触、连不上线 | 端口热区 24px；手势起手判定 |
| 存档/作品码 | 数据结构漂移 | 旧档打不开、导入崩溃 | schema_version + 白名单反序列化 |
| Android 导出 | SDK/模板缺失 | 导出失败 | T-011 前确认环境 |
| 发行合规 | 版号缺失无法上架 | TapTap 审核驳回 | 先测试包；T-013 清单 |
| Godot 4.7.2 | 社区资料滞后 | 插件/API 不兼容 | 只用引擎内置能力 |

## 7. 测试地图

| 模块 | 测试位置 | 必跑命令 |
|---|---|---|
| Core 模型 | `tests/cases/core_model_test.gd` | 单元测试命令（§5） |
| Core 求值 | `tests/cases/evaluator_test.gd`（T-003 新增） | 单元测试命令（§5） |
| Editor 视觉 | `tests/cases/component_view_test.gd` | 单元测试命令（§5） |
| Editor 画布/求值绑定 | `tests/cases/canvas_test.gd` | 单元测试命令（§5） |
| Levels 判定 | `tests/cases/levels_test.gd` | 单元测试命令（§5） |
| UI 流程 | `tests/cases/ui_flow_test.gd` | 单元测试命令（§5） |
| 触屏输入 | `tests/cases/touch_input_test.gd` | 单元测试命令（§5） |
| Persistence | `tests/cases/persistence_test.gd` | 单元测试命令（§5） |
| 主题/渲染 | `tests/cases/theme_test.gd` | 单元测试命令（§5） |
| 测试运行器 | `tests/cases/runner_self_test.gd`、`runner_aggregation_test.gd` | 单元测试命令（§5） |
| 冒烟 | `tests/cases/smoke_test.gd` | 单元测试命令（§5） |
| Android | 真机 | 手工完成第 1 关 |

## 8. 决策索引

| ID | 决策 | 影响 | 文档 |
|---|---|---|---|
| D-001 | Godot 4.7.2 + GDScript | 全部 | 05-decisions §D-001 |
| D-002 | 本地作品码 + ShareService 预留 | R-004 | 05-decisions §D-002 |
| D-003 | 5 关教学后解锁沙盒 | R-003/R-006 | 05-decisions §D-003 |
| D-004 | TapTap 中国首发，先测试包 | 发行 | 05-decisions §D-004 |
| D-005 | 迭代求值 + 振荡标记 | R-001/T-003 | 05-decisions §D-005 |
| D-006 | 不引入第三方插件/测试框架 | T-012 | 05-decisions §D-006 |
| D-007 | 无外部美术，程序化绘制 | T-004 | 05-decisions §D-007 |
| D-008 | 文档根 `LosAngelousDocs/` | 文档 | 05-decisions §D-008 |
| D-009 | 视觉风格：沙盒 + 卡通 + 像素（程序化绘制） | R-007/T-014 | 05-decisions §D-009 |
| D-010 | 作品名 40 / 作者名 24，过滤非法字符 | T-002/T-009/T-010 | 05-decisions §D-010 |
| D-011 | 持久化 Dictionary 信封、CRC 覆盖、进度容错 | T-009 | 05-decisions §D-011 |
| D-012 | save_id 字符与长度约束 | T-009 | 05-decisions §D-012 |
| D-013 | 记录文件放文档根 `LosAngelousDocs/` | T-017 | 05-decisions §D-013 |
| D-014 | 决策文档采用「总览表 + 详情块」 | 文档/流程 | 05-decisions §D-014 |
| D-015 | 元件统一矩形外观，仅端口数/色带/标签区分 | R-007/T-021 | 05-decisions §D-015 |

## 9. 最近变更（最多 10 条，Steward 维护）

| 日期 | CR/T | 改了什么 | 影响模块 | 报告 |
|---|---|---|---|---|
| 2026-11-29 | CR-001 / T-001,T-012 | 工程骨架、测试基线与首个提交 | 全部 | `reports/dev-2026-11-29-T-001-T-012.md` |
| 2026-11-29 | CR-001 / T-002,T-014,T-015 | 电路数据模型、明亮视觉基线、测试汇总层 | Core/UI/Tests | `reports/dev-2026-11-29-T-002.md` 等 |
| 2026-11-29 | CR-001 / T-004,T-009,T-016 | 元件视觉、存档/作品码、模型只读访问 | Editor/Persistence/Core | `reports/dev-2026-11-29-T-009-rework1.md` 等 |
| 2026-11-29 | CR-001 / T-017 | 记录文件迁入文档根；skill 默认记录根改为文档根 | 工作流 | `04-tasks.md` T-017 |
| 2026-11-29 | CR-001 / T-003,T-005,T-010 | 求值引擎、画布/连线、主菜单/关卡选择/设置 | Core/Editor/UI | `reports/review-2026-11-29-T-003-T-005-T-010.md` |
| 2026-11-29 | CR-001 / T-006,T-007,T-011 | 触屏/安全区/自动存档、关卡系统与真值表、Android 预设（导出阻塞） | Editor/Levels/Build | `reports/review-2026-11-29-T-006-T-007-T-011.md` |
| 2026-11-29 | CR-001 / T-008,T-020,T-021 | 5 关内容、编辑器场景/不重叠、元件统一矩形 | Levels/Editor/UI | `reports/review-2026-11-29-T-008-T-020-T-021.md` |

## 10. 模块卡（大项目按需）

暂无。任务涉及 Core/Editor 时先读 `03-design.md` §2–§3。

## 维护规则

- 只写**稳定事实**与**导航**；不复制代码，不写会立刻过期的实现细节。
- 每条结论尽量带 `文件:行号` 或命令证据。
- 超过 90 天未复验的验证命令标「可能过期」。
- 架构/契约/不变量发生变化时，Steward 必须在本文件留下变更记录。
