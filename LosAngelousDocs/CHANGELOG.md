# CHANGELOG

> 维护者：Dev ｜ 只写使用者能感知的变化 ｜ 状态：草稿（待填）

## [未发布]

### 新增

- Godot 4.7.2 工程骨架：960×540 基础分辨率、`canvas_items`/`expand`/`integer` 缩放、最近邻纹理过滤、Android 横屏、Mobile 渲染器，版本号 `0.1.0`。
- 占位主场景 `scenes/main.tscn`：明亮浅底 `#F4F5F2` + 正文 `#111315` + 2px 黑色边框，显示「LosandZaiye 0.1.0」，应用统一像素主题。
- 明亮黑白灰像素视觉基线：`scripts/ui/pixel_style.gd` 集中定义 03-design §6 调色板与尺寸常量；`resources/theme/theme.tres` 提供 2px 黑描边 + 硬阴影的按钮/面板/文本主题（主按钮黑底白字、次按钮浅灰底黑字）。
- 无第三方依赖的 headless 测试基线：`tests/run_tests.gd` + `tests/cases/smoke_test.gd`，失败时退出码 1。
- Android debug 导出预设 `export_presets.cfg`（导出产物与真机验证留给 T-011）。
- 电路数据模型 `scripts/core/`：六类元件注册表、端口/导线数据结构、`CircuitGraph` 增删查与 `schema_version = 1` 的 `to_dict/from_dict`；白名单反序列化、高版本拒绝、未知元件类型拒绝、单输入端口重复入线拒绝、名称/作者名长度与非法字符校验。
- 元件视觉与元件栏：六类元件用程序化 `_draw()` 绘制（64×64 白底 + 2px 黑描边、顶部 10px 类型色带、8px 端口 / 24px 热区、高/低电平配色、灯点亮光晕、选中与错误态钩子）；端口位置读取 `ComponentDef`；元件栏提供六个可拖拽条目与 `component_drag_started` 信号（画布放置归 T-005）。
- 本地存档与作品码：命名存档保存/读取/列表（`user://saves/`，先写 `.tmp` 再原子替换，索引损坏可按文件重建）；`ZW1-<base64url(compact_json)>-<crc32>` 作品码导入导出（64KB 上限、损坏/截断/高版本有明确提示）；本地进度与音量持久化（`user://progress.json`，损坏或高版本回落默认值且不覆盖原文件）；`ShareService` 抽象与 `LocalShareService` 本地实现。
### 变更

- 工程渲染基线显式关闭 2D 多重采样（`msaa_2d=0`）并开启 2D 变换/顶点像素对齐，配合整数缩放保持像素锐利。
- 电路模型查询接口 `get_wire()` / `get_wires()` 改为返回导线副本（防御性拷贝），外部修改查询结果不再影响内部图；导线拓扑只能经模型方法变更。

### 修复

- 作品码 base64url 补位修正：payload 长度 ≡3 (mod 4) 的合法作品码此前被误判为「损坏」，现按未补位长度余数正确补 `=`（余数 1 才拒绝）；跨设备还原覆盖多种文档长度。
- 命名存档自动生成 `save_id` 后回写到文档与存档文件：同一存档重载后再保存不再生成重复条目。
- 作品码与存档对非 CircuitGraph 入参（Dictionary/Array/字符串等）返回可展示的失败信息，不再抛引擎脚本错误。
- 测试运行器不再把「零断言 / 未调用 `done()`」的用例判为通过：修复用例在断言前崩溃或中途中断时套件仍退出 0 的假绿问题；用例文件统一按 `tests/cases/*_test.gd` 发现。
- 测试运行器汇总层（`tests/run_summary.gd`）独立可测：结构失败计入失败总数、失败时退出码 1、全通过退出码 0，并新增子进程级回归防止汇总层被绕过。

### 移除
