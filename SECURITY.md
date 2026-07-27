# Security Policy / 安全政策

## English

This project is a local personal utility. It should never collect credentials or account secrets.

Please report security or privacy issues privately first if they involve:

- Access tokens, refresh tokens, cookies, Keychain items, or `auth.json`.
- Reading Codex session file contents instead of file activity signals.
- Sending quota data to a third-party service.
- A build or install path that could replace unrelated files outside the documented app and LaunchAgent locations.

Expected privacy boundary:

- The only quota source is Codex app-server over stdio.
- The app watches the sessions directory for activity but does not open or parse session bodies.
- Cached state stays under `~/Library/Application Support/CodexQuota/`.

## 中文

这是一个本地个人工具，不应该收集凭据或账户密钥。

如果问题涉及以下内容，请先私下报告：

- access token、refresh token、Cookie、Keychain 项或 `auth.json`。
- 读取 Codex 会话正文，而不只是监听文件活动信号。
- 把额度数据发送到第三方服务。
- 构建或安装流程可能覆盖文档范围外的文件。

预期隐私边界：

- 额度只通过 Codex app-server 的 stdio 接口读取。
- App 只监听 sessions 目录活动，不打开或解析会话正文。
- 本地缓存只保存在 `~/Library/Application Support/CodexQuota/`。
