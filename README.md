# LiteNetBox

A lightweight (~850 KB), native macOS (Apple Silicon) SwiftUI network utility box designed for everyday users — featuring a modern frosted-glass UI and instant **English / 简体中文** switching.

一款轻量（仅约 850 KB）、原生适配 macOS（Apple Silicon）的 SwiftUI 网络工具箱，采用现代毛玻璃风格界面，支持 **简体中文 / English** 一键切换。

![LiteNetBox Showcase](https://raw.githubusercontent.com/bearbearhj/LiteNetBox/main/docs/showcase.jpg)

---

## Features (English)

- **Batch Latency & Connectivity Test**: Plain-language UI, auto-cleaning URL list, resizable/sortable table, jitter sparklines, and CSV export.
- **Anti-Fake-IP Proxy Detection**: Flags `198.18.0.0/15` proxy-hijacked IPs and supports **Physical NIC Direct** mode to measure real local broadband speed.
- **Zero-Cache Broadband Speed Test**: Pure in-memory streaming speed test with Aliyun, Tencent, Cloudflare, and custom server URL support.
- **Local Hosts Manager**: Multi-profile toggle switching, quick-add form, live `/etc/hosts` preview, and one-click apply with automatic DNS flush.

## 核心特性 (中文)

- **批量测速列表与结果**：大白话界面，粘贴自动清洗格式，支持拖拽列宽、表头排序、波动曲线与导出 CSV。
- **防假数据与物理网卡直连**：自动识别 `198.18.0.0/15` 代理虚拟网卡网段，支持绕过代理 Fake-IP 直连测速。
- **零缓存宽带下载测速**：纯内存流式测速（零硬盘临时文件），内置阿里云、腾讯云、Cloudflare 及自定义节点。
- **本地 Host 管理**：多方案开关切换、快捷添加表单、实时预览 `/etc/hosts`、一键应用并自动刷新 DNS 缓存。

## Related Project / 姊妹项目

- **LiteMark** (LiteMark 编辑器 / Minimal Markdown & Text Editor): https://github.com/bearbearhj/LiteMark

## Build from Source / 从源码编译

```bash
swift build -c release
```

## Requirements / 系统要求

- macOS 14.0+ (Apple Silicon)

---

本软件开源，欢迎再构建或者 Fork，但请标明原版出处和作者。  
This project is open source. Rebuilds and forks are welcome—please credit the original source and author.
