# CHANGELOG

> 维护者：Dev ｜ 只写使用者能感知的变化 ｜ 状态：草稿（待填）

## [未发布]

### 新增

- Godot 4.7.2 工程骨架：960×540 基础分辨率、`canvas_items`/`expand`/`integer` 缩放、最近邻纹理过滤、Android 横屏、Mobile 渲染器，版本号 `0.1.0`。
- 占位主场景 `scenes/main.tscn`：显示「LosandZaiye 0.1.0」，使用设计调色板背景 `#1B2230` / 文本 `#F5EFE6`。
- 无第三方依赖的 headless 测试基线：`tests/run_tests.gd` + `tests/cases/smoke_test.gd`，失败时退出码 1。
- Android debug 导出预设 `export_presets.cfg`（导出产物与真机验证留给 T-011）。
### 变更

### 修复

- 测试运行器不再把「零断言 / 未调用 `done()`」的用例判为通过：修复用例在断言前崩溃或中途中断时套件仍退出 0 的假绿问题；用例文件统一按 `tests/cases/*_test.gd` 发现。

### 移除
