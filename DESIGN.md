---
version: alpha
name: "Codex 额度"
description: "macOS 26 原生菜单栏额度扫视工具"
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

Codex 额度应当像 macOS 自带的电池状态工具：用户无需理解界面，只需扫一眼就能知道最低剩余额度。菜单栏状态项只承担一个任务——用一个比例真实的容量圆环和环外百分比回答“还剩多少”；展开面板再用大号摘要、三行状态和两个底部动作回答“具体是哪项、何时重置、数据是否新鲜”。

用户确认的视觉基准约束面板信息层级、留白、分隔方式和动作密度。原始确认图包含本机桌面、Apple 系统界面和 OpenAI 图标素材，不随公开源码分发；本文件保留可执行的设计契约。图中的环内数字已被用户后续确认的“圆环在左、数字在环外右侧”取代；左侧桌面组件只作为历史参考，不属于当前版本。ImageGen 只定义 App 自有内容层，系统选中态、Liquid Glass、面板外形、阴影和墙纸透射由真实 macOS 宿主管理，禁止逐像素仿制。

**Key Characteristics:**

- 一眼读懂，信息层级少而明确。
- 外壳通透，内容扁平，没有玻璃套玻璃。
- 圆环只出现在菜单栏状态项，面板行内不重复图表。
- 官方 Codex 图标保留原貌，其余图标使用原生 SF Symbols。
- 系统语义优先，但视觉基准不因“更原生”之名随意改版。

**The Visual Freeze Rule.** 任何实现变更只要会改变圆环位置、面板层级、行内信息、动作数量或视觉密度，都必须先更新本文件并获得用户确认。

## Colors

颜色策略是克制型的系统语义单色。YAML 中的浅色与深色 token 是 macOS 默认外观的参考值；实际 SwiftUI 实现必须使用对应的系统语义颜色，让系统处理选中态、提高对比度和降低透明度。

### Primary

- **主前景（Primary）**：标题、百分比、行名、右侧值和菜单栏模板图像。浅色参考为 `#1D1D1F`，深色参考为 `#F5F5F7`；运行时使用系统标签色。
- **历史容量蓝**：静态确认稿曾用系统蓝表达容量，但真实菜单栏状态项使用系统模板图像。蓝色不再是运行时 token，不得为了保留蓝色而自绘选中背景。

### Neutral

- **次级前景（Secondary）**：窗口说明、重置时间和更新时间；运行时使用系统次级标签色。
- **发丝分隔（Separator Hairline）**：摘要、状态行和页脚之间的系统级轻分隔。
- **容量轨道（Capacity Track）**：与有效弧共享系统模板前景，只通过较低 alpha 表示未使用部分。

**The No Green Rule.** 容量状态永远不使用系统电池绿、成功绿或绿色线性填充；当前运行版本只使用系统模板前景色。

**The Color Restraint Rule.** 除官方 Codex 图标自身色彩外，App 内容层保持系统语义单色。

**The Host Glass Rule.** 禁止为面板写固定玻璃 RGB、透明度、模糊、折射、高光或渐变；这些全部属于 macOS 宿主。

## Typography

**Display Font:** SF Pro Display（系统回退）
**Body Font:** SF Pro Text（系统回退）

**Character:** 单一系统字体家族，数字清晰、标签安静、层级紧凑。百分比是唯一允许显著放大的数据；其余文字保持 macOS 工具密度，不引入展示字体或品牌字体。

### Hierarchy

- **Summary**（semibold，42px，1.0）：只用于面板顶部最低剩余百分比。
- **Title**（medium，15px，1.25）：用于“Codex 额度”面板标题。
- **Body**（regular，15px，1.25）：用于 Codex、Spark、重置券及右侧值。
- **Secondary**（regular，13px，1.25）：用于“本周剩余”、重置时间和数据新鲜度。
- **Menu Value**（semibold，12px，1.0）：仅用于菜单栏圆环右侧的百分比；保持正常菜单栏字号和等宽数字，不因位数变化缩小。

所有百分比使用等宽数字。系统字体缩放或本地化导致拥挤时，优先扩大内容宽度或缩短辅助文案，禁止压扁字体、减小主要数字或改变层级。

**The One Large Number Rule.** 一个面板只能出现一个大号百分比；行内值保持正文尺寸，禁止把每行都做成指标卡。

## Layout

布局使用 4pt 微间距与 8–24pt 主间距刻度。菜单栏状态项是 16pt 圆环、4pt 间距和环外百分比；面板内容宽 360pt，四周 20pt 内边距。摘要、额度行和页脚沿同一左右边线排列，不使用网格、侧栏或嵌套容器。

额度行固定为 54pt 高。内容不足时保留已确认的行高和对齐，缺失值显示系统短横线；不通过压缩字号、增加卡片或改变总宽度解决拥挤。

## Elevation & Depth

系统外壳采用 macOS 26 的宿主级 Liquid Glass；App 自有内容完全扁平。内容层不添加阴影、背景模糊、渐变、内发光或第二层半透明容器。层级通过系统材质、留白、字重和发丝分隔表达。

菜单栏选中反馈与面板的锚定关系由 `MenuBarExtra(.window)` 提供。在“降低透明度”模式下接受系统自动切换为更实的表面，不用自绘效果补偿。

**The One Surface Rule.** 只有系统面板是一层表面；摘要、状态行和页脚都直接落在同一内容平面上。

**The No App Shadow Rule.** App 代码禁止为面板或行项目添加自定义阴影。若运行效果看起来像漂浮网页卡片，视为失败。

## Shapes

App 自有内容不使用圆角容器，`rounded.none` 只表达内容层为零圆角；系统面板的圆角、锚点和轮廓不进入 App token。菜单栏容量环是 16pt 正圆，当前实现线宽为 1.5pt，有效弧使用圆头端点。刷新、更多、Spark 与重置券的形状全部来自原生 SF Symbols。

## Lifecycle and Refresh

- 用户级后台监听器随登录静默运行，不显示菜单栏或 Dock 图标；它只观察 `com.openai.codex` 的进程状态。
- Codex 启动时后台打开“Codex 额度”且不抢焦点；Codex 真正退出后关闭额度工具。仅关闭 Codex 窗口不算退出。
- 用户从菜单中手动退出额度工具后，本次 Codex 会话内不得强行拉起；下次 Codex 启动时恢复自动显示。
- 额度工具启动后立即读取一次。`~/.codex/sessions` 连续发生变化时只记录文件活动信号，停止变化约 3 秒后读取一次；不得打开或解析会话正文。
- 自动兜底周期固定为 5 分钟。显示器或 Mac 进入休眠时，取消待执行的活动防抖、兜底与重置点任务；首次唤醒通知恢复调度并立即读取，连续到达的第二类唤醒通知不得增加读取。页脚手动刷新保持可用。
- 当前 Codex、Spark 的最早重置点若早于下一次兜底，在重置后 30 秒补读一次；最短等待 5 秒。已经跨过该重置点成功读取或已经尝试过的边界不得重复。
- 百分比与重置信息始终来自 `account/rateLimits/read`。本地活动只决定何时读取，不参与额度估算。
- 每次读取只启动一个短生命周期 app-server，严格执行 `initialize → initialized → account/rateLimits/read`。初始化与额度请求分别限时 8 秒、3 秒，单行响应与未完成缓冲上限为 1 MiB；成功或失败都必须回收子进程。
- 3 秒是会话停止变化后发起读取的防抖等待，不包含 app-server 启动、协议交互、落盘与界面更新。本机端到端通常约 6 秒，按 8 秒窗口验收；不表述为服务端毫秒级实时。读取失败时继续显示最后成功数据及过期提示。

## Components

### Menu Bar Status

- 左侧使用一个 16pt 细线容量圆环，右侧以 12pt semibold 等宽数字显示当前最低百分比，两者间距 4pt。
- 圆环内部保持留白，不放数字、Logo 或其他符号；百分比必须以正常菜单栏字号完整显示。
- 有效弧从 12 点方向开始，顺时针绘制；弧长严格等于 `clamp(percent, 0, 100) × 3.6°`。
- 数字与弧长必须来自同一个百分比值，禁止分别计算或动画到不同状态。
- 0% 显示完整轨道和 `0%`；100% 显示闭合有效环和 `100%`。
- 状态项不显示 Codex Logo、第二组重复百分比、彩色胶囊或自定义选中背景。
- 选中态、悬停态、按下态和背景材质完全交给系统。

### Menu Panel

- 使用 `MenuBarExtra(.window)`，App 自有内容宽度为 360pt、四周内边距为 20pt。
- 内容从上到下固定为：摘要、Codex 行、Spark 行、重置券行、页脚。
- 只允许一层系统面板，不允许额外卡片、分组背景、Sidebar、Tab 或标题栏。
- 自然内容高度，不为视觉稿硬编码系统面板圆角、箭头、阴影或总高度。

### Summary

- 顶部先显示“Codex 额度”，下方显示当前最低剩余百分比。
- 百分比下方同一行：左侧显示额度窗口（如“本周剩余”），右侧显示下一次重置日期和时间（如“下次重置 8月4日 11:39”）。
- 摘要与第一行之间使用一条系统发丝分隔。
- 不在摘要中重复 Codex 图标、圆环、进度条或第二个百分比。

### Quota Rows

- 固定三行：Codex、Spark、重置券；每行高度 54pt。
- Codex 行左侧使用本地构建包内的官方 Codex 图标，Spark 与重置券使用原生 SF Symbols。
- Codex 与 Spark 的右侧只显示普通尺寸百分比；重置券右侧只显示整数张数。
- 在正常内容状态中，只要 Codex 或 Spark 至少有一项可用，另一项缺失时仍保留对应 54pt 行，右侧显示系统短横线，不借用其他产品的数据或图标；两项都缺失时进入下述 Empty 状态，由状态文案替代额度数据行。
- 行内禁止圆环、线性 Gauge、进度条、第二行重置时间、到期时间、状态徽章或额外说明。
- 行与行之间只使用系统发丝分隔，不使用独立卡片背景。

### Footer

- 左侧单行显示“上次更新 1 分钟前”或等价的系统相对时间。
- 右侧只有“刷新”和“更多”两个原生符号动作，尺寸一致、无文字胶囊。
- 刷新中保持原位置和面板尺寸，只把刷新动作替换为系统不确定进度反馈。
- 更多菜单只包含“在窗口中打开”“关于 Codex 额度”“退出 Codex 额度”，使用系统菜单外壳和分组。“在窗口中打开”是默认隐藏的诊断和恢复入口，不属于当前菜单栏视觉验收。

### Loading, Empty, and Unavailable States

- 菜单栏状态项保持“16pt 空环 + 环外短横线”的固定结构，未知数值不改变菜单栏布局。
- 面板复用同一系统表面；Loading、Unavailable 和无任何可展示数据的 Empty 状态用状态文案替代摘要与数据行，不创建新的卡片或模态框。
- 当 Codex 与 Spark 都缺失但仍有可用重置券时，Empty 文案下允许保留一条重置券行；它是仍然有效的数据，不得被空额度状态吞掉。
- 缓存失败时保留最后成功数据，页脚显示“无法更新”与上次成功时间。
- 错误、空状态和加载状态必须具备完整 VoiceOver 语义。

## Do's and Don'ts

### Do:

- **Do** 使用本文件约束面板层级、留白和动作密度；菜单栏圆环与数字位置以“圆环在左、数字在环外右侧”为准。
- **Do** 使用系统 `MenuBarExtra(.window)`、系统字体、系统分隔线、系统菜单与 SF Symbols。
- **Do** 让菜单栏圆环弧长与环外数字共享同一个 0–100% 数据源。
- **Do** 保持一个大号摘要、三行状态、两个底部动作的固定层级。
- **Do** 在本地构建产物中使用从用户已安装 ChatGPT/Codex Desktop 复制的官方 Codex 图标，禁止通过 ImageGen 或代码重新绘制，也禁止把官方 PNG 提交到公开源码仓库。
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
