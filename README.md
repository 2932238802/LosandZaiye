# LosandZaiye

逻辑电路拼装沙盒：把开关、与/或/非/异或门和灯连起来，让灯亮。

- 引擎：Godot 4.7.2 + GDScript
- 平台：Android / TapTap 主线；Windows PC 兼容
- 画面：960×540 逻辑分辨率，整数缩放 + 最近邻，明亮黑白灰像素风
- 状态：开发中，尚未发布；当前主线是移动端全屏工作台

## 快速开始

1. 安装 Godot 4.7.2（本机路径示例：`D:/SOFT/Godot/Godot_v4.7.2-stable_win64_console.exe`）。
2. 用 Godot 打开本目录的 `project.godot`，按 F6/F5 运行。
3. Windows 也可双击 `run.bat` 启动。

## 操作

| 操作 | 鼠标 / 键盘 | 触屏 |
|---|---|---|
| 放置元件 | 从左侧工具栏拖到画布 | 从左侧工具栏拖到画布 |
| 移动元件 | 按住元件拖动 | 单指拖动 |
| 连线 | 输出端口拖到输入端口 | 单指从端口拖到端口 |
| 选择 | 点击元件/导线 | 点按 |
| 删除 | `Delete` / 删除按钮 | 选中后点删除 |
| 平移画布 | 右键/中键拖拽 | 双指拖动 |
| 缩放 | 滚轮 | 双指捏合 |
| 适应内容 | `F` / `Home`，或齿轮菜单 | 齿轮菜单 → 适应内容 |
| 撤销/重做 | `Ctrl+Z` / `Ctrl+Y` | 界面按钮 |

选中元件后右侧显示详情栏；可编辑备注、顺/逆时针旋转。备注随本地存档与作品码保存。

## 构建 Android APK

前置：
- JDK（Android Studio 自带 JBR 或 Temurin 17）
- Android Studio + Android SDK（Build-Tools、Platform-Tools）
- Godot 4.7.2 导出模板（`%APPDATA%/Godot/export_templates/4.7.2.stable/`）
- Debug keystore（`%APPDATA%/Godot/keystores/debug.keystore`）

Godot 编辑器设置：

- `Editor Settings → Export → Android → Android SDK Path` 指向 SDK
- `Java SDK Path` 指向 JBR/JDK
- `Debug Keystore` 指向 debug keystore

导出：

```bash
export JAVA_HOME="D:/SOFT/Android Studio/jbr"
export ANDROID_HOME="C:/Users/<you>/AppData/Local/Android/Sdk"
"D:/SOFT/Godot/Godot_v4.7.2-stable_win64_console.exe" \
  --headless --path . --export-debug "Android" build/android/game.apk
```

安装到已连接设备：

```bash
adb install -r build/android/game.apk
```

无线调试（Android 11+）：

```bash
adb tcpip 5555
adb connect <phone-ip>:5555
```

## 测试

```bash
"D:/SOFT/Godot/Godot_v4.7.2-stable_win64_console.exe" \
  --headless --path . --script tests/run_tests.gd
```

测试运行器会拒绝零断言、未调用 `done()`、解析失败或无法实例化的用例脚本，失败时退出码为 1。

## 目录

```text
scenes/         主菜单、关卡选择、编辑器画布、关卡玩法
scripts/        core（电路模型/求值）、editor（画布/元件/导线）、levels、persistence、ui
resources/      关卡 JSON、主题
tests/          headless 测试与用例
LosAngelousDocs/ 需求、设计、决策、任务、状态、报告与 UAT 截图
```

## 文档

- 项目大脑：[`LosAngelousDocs/PROJECT_BRAIN.md`](LosAngelousDocs/PROJECT_BRAIN.md)
- 需求：[`01-requirements.md`](LosAngelousDocs/01-requirements.md)
- 设计：[`03-design.md`](LosAngelousDocs/03-design.md)
- 任务与状态：[`04-tasks.md`](LosAngelousDocs/04-tasks.md)、[`STATUS.md`](LosAngelousDocs/STATUS.md)
- 决策：[`05-decisions.md`](LosAngelousDocs/05-decisions.md)
- 变更记录：[`CHANGELOG.md`](LosAngelousDocs/CHANGELOG.md)

## 说明

- 单分支 `main` 开发。
- 旧存档在开发阶段可直接清空，不做兼容迁移。
- Steam/PC 上架暂缓；Android 为当前发行主线。
