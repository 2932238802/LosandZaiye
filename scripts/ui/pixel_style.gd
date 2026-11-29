class_name PixelStyle
extends RefCounted

## 视觉基线常量（T-014 / R-007）。
## 单一事实来源：LosAngelousDocs/03-design.md §6「视觉规范：明亮像素风」。
## 只放调色板、尺寸常量与取色辅助函数；不放任何业务逻辑或场景状态。

# --- 基础色（承担结构与 UI，占比 >= 85%） ---
const CANVAS_BG: Color = Color("#F4F5F2")       ## 画布背景：明亮中性灰白
const PAGE_BG: Color = Color("#E9EBE7")         ## 页面背景：画布外的深一档浅灰
const GRID: Color = Color("#D7DAD5")            ## 网格点
const OUTLINE: Color = Color("#000000")         ## 统一 2px 深色描边
const COMPONENT_BODY: Color = Color("#FFFFFF")  ## 元件体
const PANEL: Color = Color("#FFFFFF")           ## 面板/顶栏
const FILL_SECONDARY: Color = Color("#E8EAE7")  ## 次级填充（次按钮/表头）
const TEXT: Color = Color("#111315")            ## 正文近黑
const TEXT_SECONDARY: Color = Color("#5F6670")  ## 次要文本灰

# --- 提示色（只用于状态与类型识别，占比 <= 15%） ---
const LEVEL_HIGH: Color = Color("#16A34A")      ## 高电平导线/端口
const LEVEL_LOW: Color = Color("#A8ADB3")       ## 低电平导线/端口
const TYPE_SWITCH: Color = Color("#E0A800")     ## 开关类型色带
const TYPE_LIGHT: Color = Color("#E8730C")      ## 灯类型色带/光晕
const TYPE_AND: Color = Color("#2E9E5B")        ## AND 类型色带
const TYPE_OR: Color = Color("#1E88C7")         ## OR 类型色带
const TYPE_NOT: Color = Color("#8B4BC2")        ## NOT 类型色带
const TYPE_XOR: Color = Color("#D64545")        ## XOR 类型色带
const SELECTION: Color = Color("#111315")       ## 选中虚线外框
const ERROR: Color = Color("#D93025")           ## 错误/振荡闪烁描边

# --- 尺寸与像素对齐（单位：像素） ---
const GRID_SIZE: int = 32                       ## 网格 32px
const COMPONENT_SIZE: int = 64                  ## 元件 64x64（2x2 格）
const PORT_SIZE: int = 8                        ## 端口直径 8px
const PORT_HOTZONE: int = 24                    ## 端口热区 24px
const OUTLINE_WIDTH: int = 2                    ## 常规描边 2px
const SELECTION_WIDTH: int = 4                  ## 选中描边 4px
const TYPE_STRIP_HEIGHT: int = 10               ## 元件顶部类型色带 10px
const FONT_SIZE_BODY: int = 16                  ## 正文字号（>= 16px 等效）
const FONT_SIZE_TITLE: int = 32                 ## 标题字号


## 取色辅助：把十六进制字符串（可带 #）转成 Color。
static func from_hex(hex_code: String) -> Color:
	return Color(hex_code)


## 取色辅助：把 Color 转成小写、不带 alpha 的 #RRGGBB 字符串。
static func to_hex(color: Color) -> String:
	return "#" + color.to_html(false)
