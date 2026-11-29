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
### 变更

- 工程渲染基线显式关闭 2D 多重采样（`msaa_2d=0`）并开启 2D 变换/顶点像素对齐，配合整数缩放保持像素锐利。

### 修复

- 测试运行器不再把「零断言 / 未调用 `done()`」的用例判为通过：修复用例在断言前崩溃或中途中断时套件仍退出 0 的假绿问题；用例文件统一按 `tests/cases/*_test.gd` 发现。
- 测试运行器汇总层（`tests/run_summary.gd`）独立可测：结构失败计入失败总数、失败时退出码 1、全通过退出码 0，并新增子进程级回归防止汇总层被绕过。

### 移除
