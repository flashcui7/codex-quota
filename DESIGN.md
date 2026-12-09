---
version: alpha
name: "Codex 额度"
description: "macOS 26 原生菜单栏额度扫视工具（支持 Codex 与 Antigravity 多工具切换与并显）"
colors:
  primary: "#1D1D1F"
  primary-dark: "#F5F5F7"
  secondary: "#6E6E73"
  secondary-dark: "#A1A1A6"
  separator: "rgba(60, 60, 67, 0.29)"
  separator-dark: "rgba(84, 84, 88, 0.65)"
  capacity-track: "rgba(29, 29, 31, 0.22)"
  capacity-track-dark: "rgba(245, 245, 247, 0.28)"
typography:
  summary:
    fontFamily: "SF Pro Display, -apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "42px"
    fontWeight: 600
    lineHeight: 1
    letterSpacing: "-0.02em"
  title:
    fontFamily: "SF Pro Text, -apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "15px"
    fontWeight: 500
    lineHeight: 1.25
  body:
    fontFamily: "SF Pro Text, -apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "15px"
    fontWeight: 400
    lineHeight: 1.25
  secondary:
    fontFamily: "SF Pro Text, -apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "13px"
    fontWeight: 400
    lineHeight: 1.25
  menu-value:
    fontFamily: "SF Pro Text, -apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "12px"
    fontWeight: 600
    lineHeight: 1
spacing:
  xxs: "4px"
  xs: "8px"
  sm: "12px"
  md: "16px"
  lg: "20px"
  xl: "24px"
rounded:
  none: "0px"
components:
  menu-bar-status-light:
    textColor: "{colors.primary}"
    typography: "{typography.menu-value}"
    height: "18px"
    width: "auto"
  menu-bar-status-dark:
    textColor: "{colors.primary-dark}"
    typography: "{typography.menu-value}"
    height: "18px"
    width: "auto"
  menu-bar-logo:
    size: "14px"
  menu-bar-ring-light:
    textColor: "{colors.primary}"
    size: "16px"
  menu-bar-ring-dark:
    textColor: "{colors.primary-dark}"
    size: "16px"
  menu-bar-ring-track-light:
    textColor: "{colors.capacity-track}"
    size: "16px"
  menu-bar-ring-track-dark:
    textColor: "{colors.capacity-track-dark}"
    size: "16px"
  panel-content-light:
    textColor: "{colors.primary}"
    typography: "{typography.body}"
    rounded: "{rounded.none}"
    padding: "20px"
    width: "360px"
  panel-content-dark:
    textColor: "{colors.primary-dark}"
    typography: "{typography.body}"
    rounded: "{rounded.none}"
    padding: "20px"
    width: "360px"
  summary-value-light:
    textColor: "{colors.primary}"
    typography: "{typography.summary}"
  summary-value-dark:
    textColor: "{colors.primary-dark}"
    typography: "{typography.summary}"
  secondary-copy-light:
    textColor: "{colors.secondary}"
    typography: "{typography.secondary}"
  secondary-copy-dark:
    textColor: "{colors.secondary-dark}"
    typography: "{typography.secondary}"
  quota-row-light:
    textColor: "{colors.primary}"
    typography: "{typography.body}"
    height: "54px"
  quota-row-dark:
    textColor: "{colors.primary-dark}"
    typography: "{typography.body}"
    height: "54px"
  reset-credit-summary:
    typography: "{typography.body}"
    height: "64px"
  reset-credit-detail:
    typography: "{typography.secondary}"
    height: "28px"
  separator-light:
    backgroundColor: "{colors.separator}"
    height: "1px"
    width: "100%"
  separator-dark:
    backgroundColor: "{colors.separator-dark}"
    height: "1px"
    width: "100%"
  footer-action-light:
    textColor: "{colors.primary}"
    size: "28px"
    height: "28px"
    width: "28px"
  footer-action-dark:
    textColor: "{colors.primary-dark}"
    size: "28px"
    height: "28px"
    width: "28px"
---

# Design System: Codex 额度

## Overview

**Creative North Star: “系统电池式扫视”**

Codex 额度应当像 macOS 自带的电池状态工具：用户无需理解界面，只需扫一眼就能知道当前工具的最低剩余额度。菜单栏状态项只承担一个任务——用各工具客户端官方 LOGO、比例真实的容量圆环和环外百分比回答“是谁、还剩多少”；展开面板再用顶部工具切换、一个大号摘要、紧凑额度行和两个底部动作回答“何时重置、其他模型池或重置券状态、数据是否新鲜”。

本工具从单产品（Codex）演进为同 App 多工具架构（当前支持 Codex 与 Antigravity，后续可按同一规范接入更多 AI 编码工具）。核心视觉纪律不变：单层轻浅表面、一个面板只放一个大号百分比、不引入绿色进度条、仪表盘卡片或复杂设置中心。

用户确认的视觉基准约束面板信息层级、留白、分隔方式和动作密度。原始确认图包含本机桌面、Apple 系统界面和 OpenAI 图标素材，不随公开源码分发；本文件保留可执行的设计契约。图中的环内数字已被用户后续确认的“圆环在左、数字在环外右侧”取代；左侧桌面组件只作为历史参考，不属于当前版本。ImageGen 只定义 App 自有内容层，系统选中态、Liquid Glass、面板外形、阴影和墙纸透射由真实 macOS 宿主管理，禁止逐像素仿制。

当前内容层以用户确认的无 Spark 精修预览为准：摘要和菜单栏只取 Codex，菜单行使用官方 GPT 单色标志，数值统一右对齐，到期批次分列对齐。预览中的日期是示例，不进入运行数据；生成图残留的横向偏移不进入实现。浅色、轻薄、平整的实际观感与简洁券形均属于验收要求，不能仅凭系统符号名称或字号参数相同就判定一致。

**Key Characteristics:**

- 一眼读懂，信息层级少而明确。
- 外壳保留系统轮廓，内容以轻浅、低干扰的单层表面承载，没有玻璃套玻璃。
- 菜单栏状态项（无论单栏位还是双栏位并显）均前置对应工具客户端自己的原版官方 App LOGO，避免多工具接入后混淆；圆环只出现在菜单栏状态项，面板行内不重复图表。
- Codex 面板行保持官方 GPT 单色模板标志；Antigravity 客户端 LOGO、Codex 菜单栏/切换条客户端 LOGO 及未来接入的其他工具 LOGO 均使用原版官方图标原样渲染，不对带底色圆角图标套用单色模板遮罩（避免糊成实心方块）。重置券使用下文定义的简洁线稿；刷新、更多、第三方模型池与展开箭头使用简洁线稿或原生 SF Symbols。
- 系统语义优先，但视觉基准不因“更原生”之名随意改版。

**The Visual Freeze Rule.** 任何实现变更只要会改变圆环位置、面板层级、行内信息、动作数量或视觉密度，都必须先更新本文件并获得用户确认。

## Colors

颜色策略是克制型的系统语义单色。YAML 中的浅色与深色 token 是 macOS 默认外观的参考值；实际 SwiftUI 实现必须使用对应的系统语义颜色，让系统处理选中态、提高对比度和降低透明度。

### Primary

- **主前景（Primary）**：标题、百分比、行名、右侧值、重置券到期明细和菜单栏模板图像。浅色参考为 `#1D1D1F`，深色参考为 `#F5F5F7`；运行时使用系统标签色。
- **历史容量蓝**：静态确认稿曾用系统蓝表达容量，但真实菜单栏状态项使用系统模板图像。蓝色不再是运行时 token，不得为了保留蓝色而自绘选中背景。

### Neutral

- **次级前景（Secondary）**：窗口说明、重置时间和更新时间；运行时使用系统次级标签色。
- **发丝分隔（Separator Hairline）**：摘要、状态行和页脚之间的系统级轻分隔。
- **容量轨道（Capacity Track）**：与有效弧共享系统模板前景，只通过较低 alpha 表示未使用部分。

**The No Green Rule.** 容量状态永远不使用系统电池绿、成功绿或绿色线性填充；当前运行版本只使用系统模板前景色。

**The Color Restraint Rule.** 菜单面板内容层保持系统语义单色；官方 GPT 模板标志随系统前景色显示；客户端原版 App LOGO（如 Codex 蓝云图标、Antigravity 彩色 A 拱形图标及未来接入的其他客户端图标）仅用于菜单栏前置标识、顶部工具切换条与对应工具主行，原样保持官方视觉辨识度，不重绘、不加外框阴影，也不对其强行套用单色遮罩。

**The Quiet Surface Rule.** `MenuBarExtra(.window)` 继续管理外壳。内容使用一层系统 `windowBackgroundColor`、84% 不透明度的背景，让少量原生材质透出，同时压低后方文字和强色块的干扰；不得再用近不透明白层把通透感完全盖住。降低透明度开启时为 100%。浅色目标为确认稿中轻浅、略有通透感的表面，深色环境跟随系统；不把参考图的色偏写成固定填色，不强制更改用户系统外观。不额外绘制模糊、折射、高光或渐变。

## Typography

**Display Font:** SF Pro Display（系统回退）
**Body Font:** SF Pro Text（系统回退）

**Character:** 单一系统字体家族，数字清晰、标签安静、层级紧凑。百分比是唯一允许显著放大的数据；其余文字保持 macOS 工具密度，不引入展示字体或品牌字体。

### Hierarchy

- **Summary**（semibold，42px，1.0）：只用于面板顶部最低剩余百分比。
- **Title**（medium，15px，1.25）：用于“Codex 额度”面板标题。
- **Body**（regular，15px，1.25）：用于 Codex、重置券及右侧值。
- **Secondary**（regular，13px，1.25）：用于“Codex · 本周剩余”、重置时间、重置券到期明细和数据新鲜度；到期明细使用主前景，其他辅助文字使用次级前景。
- **Menu Value**（semibold，12px，1.0）：仅用于菜单栏圆环右侧的百分比；保持正常菜单栏字号和等宽数字，不因位数变化缩小。

所有百分比使用等宽数字。系统字体缩放或本地化导致拥挤时，保持面板总宽 360pt，允许原字号换行并增加行高，或缩短非关键辅助文案；禁止截断到期信息、压扁字体、减小主要数字或改变层级。

**The One Large Number Rule.** 一个面板只能出现一个大号百分比；行内值保持正文尺寸，禁止把每行都做成指标卡。

## Layout

布局使用 4pt 微间距与 8–24pt 主间距刻度。菜单栏状态项是 14pt 客户端官方 LOGO、4pt 间距、16pt 圆环、4pt 间距和环外百分比；面板总宽 360pt，包含四周 20pt 内边距，内部内容宽 320pt。顶部工具切换条、摘要、额度行和页脚沿同一左右边线排列，不使用侧栏或嵌套容器。

Codex 行固定为 54pt 高。重置券有到期信息或状态说明时，收起区域为 64pt；无可用券且数据一致时为 54pt。展开后每增加一条普通明细增加 28pt，面板随内容自然增高。明细从行名处缩进 34pt，可用宽度为 286pt；极端长文本允许原字号换行并增加行高，不截断到期信息、不压缩字号或改变总宽度。

Antigravity 视图沿用同一垂直节奏：主力池（Gemini）收起态展示行标题 + 1 行最紧窗口（约 64pt），点击展开该池全部窗口（每增加 1 条窗口行增加 26–28pt）；其他模型池（如 Claude & GPT）默认收起为 54pt 单行，点击展开该池各窗口明细（同样缩进 34pt、等宽数字对齐）。

## Elevation & Depth

系统外壳仍由 macOS 26 管理，App 自有内容采用一层轻浅背景，压低宿主默认玻璃透出的杂乱内容。背景覆盖整个 360pt 内容区域，不形成卡片套卡片。内容层不添加阴影、背景模糊、渐变或内发光。层级通过留白、字重和发丝分隔表达。

菜单栏选中反馈与面板的锚定关系由 `MenuBarExtra(.window)` 提供。在“降低透明度”模式下，内容背景切换为 100% 不透明；系统外壳继续遵循系统设置，不额外绘制玻璃效果。

**The One Surface Rule.** 系统外壳内只允许一层覆盖全部内容的轻浅背景；摘要、状态行和页脚直接落在该平面上，不增加局部卡片或嵌套表面。

**The No App Shadow Rule.** App 代码禁止为面板或行项目添加自定义阴影。若运行效果看起来像漂浮网页卡片，视为失败。

## Shapes

App 自有内容不使用圆角容器，`rounded.none` 只表达内容层为零圆角；系统面板的圆角、锚点和轮廓不进入 App token。菜单栏容量环是 16pt 正圆，当前实现线宽为 1.5pt，有效弧使用圆头端点。刷新和更多使用原生 SF Symbols；重置券使用与确认图对应的单层线稿。

## Lifecycle and Refresh

- 用户级后台监听器随登录静默运行，不显示菜单栏或 Dock 图标；它同时观察 `com.openai.codex` 与 `com.google.antigravity` 的进程状态。
- 任一被监听应用启动时，后台打开额度工具且不抢焦点；仅当所有被监听应用全部真正退出后，才关闭额度工具。仅关闭应用窗口不算退出。
- 用户从菜单中手动退出额度工具后，当前会话内不得强行拉起；下次任一被监听应用启动时恢复自动显示。
- Codex 与 Antigravity 拥有各自独立的刷新协调器、防抖器、重置点调度器与本地缓存文件（`quota-state-v1.json` 与 `antigravity-quota-state-v1.json`），任一源读取失败或未安装均不影响另一源的展示与刷新。
- 额度工具启动后立即读取已可用源的额度。
  - Codex 端监听 `~/.codex/sessions` 路径活动，停止变化约 3 秒后读取一次，只走短生命周期 `codex app-server --stdio` 的 `initialize → initialized → account/rateLimits/read`（初始化 8 秒、请求 3 秒、单行/缓冲上限 1 MiB）。
  - Antigravity 端监听 `~/.gemini/antigravity/conversations` 路径活动，停止变化约 3 秒后读取一次，只走官方短生命周期 CLI `agy usage --json`（超时 12 秒、输出上限 1 MiB）。不得读取凭据文件、Cookie、Keychain 或探测未公开本地服务。
- 两个源均不得打开或解析会话正文；本地活动只决定何时读取，不参与额度估算。
- 自动兜底周期固定为 5 分钟。显示器或 Mac 进入休眠时，取消待执行的活动防抖、兜底与重置点任务；首次唤醒通知恢复调度并立即读取，连续到达的第二类唤醒通知不得增加读取。页脚手动刷新保持可用。
- 当前可见额度的最早重置点若早于下一次兜底，在重置后 30 秒补读一次；最短等待 5 秒。已经跨过该重置点成功读取或已经尝试过的边界不得重复。Codex 端隐藏的 Spark 不参与菜单取值或重置点调度；Antigravity 端以主力池（Gemini）可见窗口驱动菜单栏取值与重置点调度。
- 成功或失败都必须回收子进程。读取失败时继续显示该源的最后成功数据及过期提示。

## Components

### Menu Bar Status

- 菜单栏状态项采用固定三段结构：**左侧 14pt 对应客户端原版官方 LOGO + 4pt 间距 + 16pt 细线容量圆环 + 4pt 间距 + 右侧 12pt semibold 等宽百分比**。未来接入其他工具时同样默认前置各自客户端原版 LOGO，确保多工具场景下扫一眼即可准确区分。
- 客户端 LOGO 使用原版图像原样显示，不得强行套用单色模板遮罩；容量圆环继续使用系统模板图像跟随浅色/深色菜单栏。
- 圆环内部保持留白，不放数字、Logo 或其他符号；百分比必须以正常菜单栏字号完整显示。
- 有效弧从 12 点方向开始，顺时针绘制；弧长严格等于 `clamp(percent, 0, 100) × 3.6°`。
- 数字与弧长必须来自同一个百分比值，禁止分别计算或动画到不同状态。
- 0% 显示完整轨道和 `0%`；100% 显示闭合有效环和 `100%`。
- 支持两种菜单栏显示模式，可在页脚「更多 ⋯」菜单中随时切换并持久化：
  - **单栏位模式（默认）**：菜单栏始终占 1 个位置，显示当前选中工具的「客户端 LOGO + 圆环 + 百分比」；在面板顶部切换工具时菜单栏同步切换。仅单个被监听工具运行时，默认跟随该运行中工具。
  - **双栏位并显模式**：每个正在运行的工具各自拥有独立菜单栏状态项（Codex 与 Antigravity 同时运行时并排显示，任一退出即自动隐藏对应栏位）；点击哪个状态项即打开面板并定位到该工具视图。
- 状态项不显示第二组重复百分比、彩色胶囊或自定义选中背景；选中态、悬停态、按下态和背景材质完全交给系统。

### Menu Panel

- 使用 `MenuBarExtra(.window)`，App 自有内容宽度为 360pt、四周内边距为 20pt。
- 顶部放置原生分段切换控件（`Codex | Antigravity`，每项前置 14pt 客户端官方 LOGO），下方内容随选中工具切换：
  - **Codex 视图**：摘要 → Codex 行 → 重置券行 → 页脚（菜单面板不显示 Spark）。
  - **Antigravity 视图**：摘要 → Gemini 主力池行 → 其他模型池行（如 Claude & GPT）→ 页脚。
- 只允许一层系统面板，不允许额外卡片、分组背景、Sidebar、Tab 栏叠加或标题栏。
- 自然内容高度，不为视觉稿硬编码系统面板圆角、箭头、阴影或总高度。

### Summary

- **Codex 视图**：顶部显示“Codex 额度”，下方显示 Codex 各窗口中最低的剩余百分比；并列时保持既有稳定顺序，不借用 Spark 数值。
- **Antigravity 视图**：顶部显示“Antigravity 额度”，下方显示主力模型池（Gemini）各窗口中最低的剩余百分比；并列时优先较短窗口（5 小时优先于本周）。
- 百分比下方同一行：左侧显示来源与额度窗口（如“Codex · 本周剩余”或“Gemini · 5 小时剩余”），右侧显示下一次重置日期和时间（如“下次重置 12月9日 16:12”）。菜单栏、百分比、来源、窗口和重置时间必须来自同一个额度项。
- 摘要与第一行之间使用一条系统发丝分隔。
- 不在摘要中重复圆环、进度条或第二个百分比。

### Quota Rows

- **Codex 视图**固定两个区块：Codex、重置券；摘要下、Codex 下与页脚上保留系统发丝分隔。
  - Codex 行左侧使用本地构建包内的官方 GPT 模板标志，可见尺寸 18pt，居中于 22pt 图标框；图标框与行名相距 12pt。
  - Codex 的右侧只显示普通尺寸百分比；重置券显示“3 张”等带单位的总数，两项数值共享右边线。
  - 没有 Codex 数据时进入 Empty 状态，即使接口仍有 Spark 也不借用其数值；原始数据和诊断数据不因此删除。
- **Antigravity 视图**按模型池分段展示，每段之间保留系统发丝分隔：
  - **主力模型池（Gemini）**：左侧使用本地构建包内官方 Antigravity 客户端原版 LOGO（18–20pt，居中于 22pt 图标框），行名右侧有 10pt 次级色上下箭头，右侧显示主力池最低剩余百分比。**每次打开默认收起，仅在行下缩进 34pt 显示 1 行最紧窗口**（窗口名、百分比、重置时间，13pt 等宽数字）；点击整行展开该池全部窗口（如 5 小时与本周）。若主力池仅 1 个窗口则直接完整显示、不显示无作用的箭头。
  - **其他模型池（如 Claude & GPT）**：使用简洁单层线稿图标，**每次打开默认收起为 54pt 单行**（显示池名、展开箭头与该池最低剩余百分比）；点击整行展开该池各窗口的剩余百分比与重置时间（未消耗无重置时间时显示“未消耗”）。
- 所有行禁止圆环、线性 Gauge、进度条、状态徽章和独立卡片背景。

### Reset Credits

- 重置券图标为 18×12pt 简洁线稿，居中于 22pt 图标框：一层圆角矩形外轮廓、左侧短撕线、右侧短竖线，线宽 1.25pt、圆端点。不得替换为有内外双框和密集孔眼的系统 `ticket`。图标不使用填充或图片贴图。名称和总数均为 15pt regular，不因可点击而额外加粗。
- 有隐藏明细时，名称右侧相隔 6pt 显示 10pt 次级色上下箭头；箭头不占右侧数值列。标题整行可点击，并具备键盘焦点和展开、收起读屏语义。
- 到期文字为 13pt regular、系统主标签色及等宽数字，与行名左对齐。按“数量、日期、时间、到期”四列显示，移除原来的连接圆点。列间距为 12pt，最小列宽依次为 36、60、46、26pt。
- 先格式化全部已知批次，再按实际字体测量共享列宽，最后选择可见行；收起和展开使用同一组列宽，不能用空格或 Spacer 拉齐。全部列及间距限制在 286pt 内，极端长文本允许单元格换行并增加行高。未知和待刷新提示仍作为完整一行显示。
- 收起时显示最早一批；展开后第一批保持原位置，只在下面追加其他批次，不重复摘要。视觉分列不拆分读屏条目，VoiceOver 一次读出数量、完整日期时间和“到期”。
- 每次打开面板默认收起。只有一批且信息完整时直接展示全部信息，不显示无作用的箭头；零张券不显示到期文字。
- 仅使用官方接口中状态为可用的逐券记录，按完整到期时间分组并升序显示。时间使用本机时区，跨年显示年份；不同批次在同一分钟到期时，仅对这些批次补显示秒数，避免看起来重复。不得把预览日期写入生产数据。
- 总数始终使用官方返回值。部分日期缺失时收起显示“部分到期时间未知”，展开后显示已知批次及“另有 N 张到期时间未知”；全部缺失时显示“到期时间未知”。旧缓存只保留最早日期时，也视为没有逐券明细，不反推数量。
- 可用记录数超过官方总数，或任一缓存到期点已到达时，显示“到期信息待刷新”，隐藏批次明细，不自行扣减总数。刷新失败继续保留原有页脚过期提示。
- 不添加兑换或新的页脚动作。到期提醒仅通过下述系统通知提供，不在券行增加按钮、徽标或警告色。

### Reset Credit Reminders

- 默认关闭。“更多”菜单提供“重置券到期提醒”开关；首次主动开启才申请系统通知权限，仅申请普通提示，不添加声音、角标、紧急提醒或专注模式例外。拒绝权限时明确显示未开启，不反复申请。
- 每个完整到期时刻为一批，提前 72 小时和 24 小时各提醒一次。首次开启或首次确认的批次已进入提醒范围时，只补最近一档，已到期的不补。刷新、重启及重新授权不得重复提醒。
- 通知标题为“重置券即将到期”；正文包含批次数量、本机时区的完整到期日期时间及“如已使用，请忽略。”跨年显示年份，必要时补秒。通知由 macOS 展示，不自绘弹窗，不增加常驻读取。
- 点击通知打开通知来源“Codex 额度”的现有概览窗口并直接定位重置券区，展开全部当前批次；复用同一个窗口身份，不打开 Codex 本体，不自动使用券，不使用通知中的旧数量填充界面。概览窗口保留现有系统 Form 样式。
- 菜单面板的 360pt 宽度、20pt 留白、图标、字号、背景及默认收起行为不变。通知进入概览窗口的展开状态与菜单面板独立。
- 成功读取后只为已知、有效的到期批次安排提醒；零张、全部未知或冲突时撤销旧提醒，部分未知只安排已知批次。读取失败保留原队列。关闭提醒或卸载时清除本功能的待发和已送达通知。
- 后台跟随启动仍服从 Codex 生命周期。用户点击通知或主动打开 App 时，即使 Codex 未运行也可以查看现有窗口、读取缓存并刷新一次，不启动自动刷新；关闭窗口后完成进行中的读取清理并退出。真正退出 Codex 仍关闭额度 App，但不撤销系统已安排的提醒。

### Footer

- 左侧单行显示“上次更新 1 分钟前”或等价的系统相对时间。
- 右侧只有“刷新”和“更多”两个原生符号动作，尺寸一致、无文字胶囊。
- 刷新中保持原位置和面板尺寸，只把刷新动作替换为系统不确定进度反馈。
- 更多菜单包含“在窗口中打开”、菜单栏显示方式切换（“单栏位（随面板切换）” / “双栏位（运行中并排显示）”）、“重置券到期提醒”、“关于 Codex 额度”、“退出 Codex 额度”，使用系统菜单外壳和分组。权限或安排失败时在菜单中给出简短状态，不增加设置中心。“在窗口中打开”与通知点击复用现有概览窗口。

### Loading, Empty, and Unavailable States

- 菜单栏状态项保持“14pt 客户端 LOGO + 16pt 空环 + 环外短横线”的固定结构，未知数值不改变菜单栏布局。
- 面板复用同一系统表面；Loading、Unavailable 和无任何可展示数据的 Empty 状态用状态文案替代摘要与数据行，不创建新的卡片或模态框。
- 没有 Codex 数据时显示“暂无 Codex 额度信息”，菜单栏读屏使用相同含义，不声称整个账户没有限额。仍有可用重置券时，Empty 文案下保留重置券行，不得被空额度状态吞掉。
- 缓存失败时保留最后成功数据，页脚显示“无法更新”与上次成功时间。
- 错误、空状态和加载状态必须具备完整 VoiceOver 语义。

## Do's and Don'ts

### Do:

- **Do** 使用本文件约束面板层级、留白和动作密度；菜单栏采用“客户端原版 LOGO + 16pt 圆环 + 环外右侧百分比”的固定结构，单栏位与双栏位均可切换。
- **Do** 使用系统 `MenuBarExtra(.window)`、系统字体、系统分隔线、系统菜单与 SF Symbols。
- **Do** 让菜单栏圆环弧长与环外数字共享同一个 0–100% 数据源。
- **Do** 保持顶部切换 + 一个大号摘要 + 紧凑可展开区块 + 两个底部动作的固定层级；Antigravity 主力池默认收起只展示最紧窗口，其他模型池默认收起为单行。
- **Do** 在本地构建产物中从用户已安装的 ChatGPT/Codex Desktop 与 Antigravity Desktop 复制官方图标资源并在安装前验证哈希；禁止通过 ImageGen 或代码重新绘制，也禁止把官方图像提交到公开源码仓库。
- **Do** 在浅色、深色、提高对比度、降低透明度和 VoiceOver 下验证真实运行效果。

### Don't:

- **Don't** 使用网页账单页或 SaaS 仪表盘式布局。
- **Don't** 使用绿色粗进度条、厚重填充条和大面积彩色标题区。
- **Don't** 在面板行内加入 `.linearCapacity`、圆环、进度条或装饰性图表。
- **Don't** 使用自绘蓝色玻璃、霓虹发光、玻璃套玻璃和重阴影。
- **Don't** 使用饼图、实心扇形或与数字比例不一致的圆环。
- **Don't** 使用卡片套卡片、每行一个圆角容器和装饰性指标。
- **Don't** 重新设计 Codex 图标，或用近似图标替换官方资源。
- **Don't** 把左侧桌面组件带入当前菜单栏版本。
- **Don't** 把 ImageGen 静态稿冒充真实 macOS 运行效果；最终一致性必须由真实 App 截图证明。
