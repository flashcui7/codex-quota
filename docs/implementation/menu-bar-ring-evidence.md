# 菜单栏动态圆环实现边界

菜单栏标签的圆环是当前产品唯一的容量环。目标 macOS 26.3 的原生样机中，`MenuBarExtra` 标签会压缩或移除 `.accessoryCircularCapacity` 的有效圆环表达，因此状态项使用模板 `NSImage` 作为窄范围回退；菜单面板不重复显示 Gauge，桌面 Widget 不在当前构建范围内。

这项回退遵守以下边界：

- 圆环和右侧数字读取同一个 `remainingPercent`；`QuotaRingGeometry` 将 0–100 映射为 0–360°，并覆盖 0%、25%、84%、100% 边界检查。
- 图像设置为 template，前景色、选中态、深浅外观和高对比度由 macOS 决定；不绘制背景、阴影、玻璃或品牌色。
- 当前实现使用 16pt 边长和 1.5pt 线宽，与 `DESIGN.md` 的菜单栏规格一致。
- 无额度时显示空环与“—”；加载、失败、成功空状态和缓存过期依靠完整 `PresentationState` 提供不同的 VoiceOver 语义。
- 该回退只解决菜单栏状态项的紧凑标签；不得复用于菜单面板、窗口或其他内容表面。

每次安装或更新后，须重新核验 SwiftPM 构建、真实 App 签名与运行状态，不能沿用历史通过记录；这条构建路线不要求完整 Xcode。浅色、深色、杂色壁纸、Increase Contrast、Reduce Transparency 和 VoiceOver 仍需在真实运行版本中逐项复核；若以后恢复 WidgetKit 或二进制分发，再重新评估完整 Xcode、签名和公证要求。
