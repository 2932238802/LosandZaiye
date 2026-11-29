# 00 — 项目总览

> 维护者：Doc Agent ｜ 状态：G1 待确认 ｜ 最近更新：2026-11-29

## 一句话定位

《LosandZaiye》是给零基础玩家（手机为主、PC 兼顾）的**逻辑电路拼装沙盒**：明亮黑白灰像素风，拖动「与 / 或 / 非 / 异或 / 开关 / 灯」零件、用导线连起来，搭出会运行的电路；先通过 5 个递进教学关，再进入自由创造，并用作品码分享作品。

## 目标与非目标

- 目标：
  - 让没学过数字电路的玩家在 5 分钟内完成第一个可运行的电路。
  - 教学关 → 自由创造的平滑过渡。
  - 同一工程支持 Windows PC 与 Android（TapTap 载体）。
  - 作品可保存、可导出作品码、可跨设备导入；分享能力通过接口预留云端。
- 非目标（本项目明确不做）：
  - 云端账号 / 社区浏览 / 审核后台（v0.1）。
  - 时序元件（时钟、触发器、RAM）、模拟电路、CPU 级玩法。
  - 玩家自制关卡与关卡编辑器。
  - 多人联机、内购、广告。
  - iOS / Web / 主机。

## 运行方式

| 命令 | 用途 | 是否已验证 |
|---|---|---|
| 双击 `run.bat` | Windows 一键启动游戏（GUI） | 是（`--headless --quit` 转发路径已验证；GUI 窗口待人工） |
| `"D:/SOFT/Godot/Godot_v4.7.2-stable_win64.exe" --path .` | 直接运行游戏（GUI） | 是 |
| `"D:/SOFT/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --quit` | 无头启动冒烟 | 是 |
| `"D:/SOFT/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script tests/run_tests.gd` | 运行测试基线 | 是（12 文件 / 1669 断言 / 0 失败） |
| `"D:/SOFT/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless --export-debug "Android" build/android/game.apk` | 导出 Android debug APK | 否（T-011 后） |

## 目录地图

| 目录 | 一句话 |
|---|---|
| `LosAngelousDocs/` | 工作流文档（本目录），契约见 `DOCS_CONTRACT.md` |
| `LosAngelousDocs/assets/` | 文档图片、项目思维导图（`losandzaiye-mindmap.html`）与 GDScript 类数据流图（`losandzaiye-gd-dataflow.html`） |
| `scenes/` | Godot 场景：编辑器、UI、主场景 |
| `scripts/` | GDScript：core / editor / levels / persistence / services / ui / autoload |
| `resources/` | 元件定义、关卡 JSON、主题 |
| `tests/` | 自建 headless 测试 |
| `assets/` | 图标等静态资源 |

## 构建与测试基线

- 能否构建：尚未建立工程（T-001 后更新）。
- 测试是否通过：尚无测试（T-012 后更新）。
- 已知限制：Android 导出环境（SDK/JDK/keystore）未确认；TapTap 中国大陆上架需版号。

## 术语

| 术语 | 定义 |
|---|---|
| 元件 | 可放置的零件，如开关、灯、逻辑门 |
| 端口 | 元件上的输入/输出连接点 |
| 导线 | 连接一个输出端口与一个输入端口的连线 |
| 电路文档 | 元件 + 导线 + 元数据的 JSON 表示（存档/作品码共用） |
| 作品码 | 带版本与校验的 Base64 字符串，可复制分享 |
| 振荡 | 反馈环导致求值不收敛的状态，UI 标红 |
| 真值表判定 | 遍历全部输入组合，比对输出是否符合关卡目标 |
