# PingBoxRev

A lightweight, native macOS (Apple Silicon) SwiftUI batch network latency & connectivity testing tool designed for everyday users — simple, clean, and bilingual (简体中文 / English).

一款轻量、原生适配 macOS（Apple Silicon）的 SwiftUI 批量网络测速工具，专为普通用户设计，界面通俗易懂，支持中英文一键切换。

![PingBoxRev Screenshot](https://raw.githubusercontent.com/bearbearhj/PingBoxRev/main/docs/screenshot.png)

---

## Features (English)

- **Beginner-Friendly & Bilingual UI**: Plain-language labels without confusing jargon, built-in **Quick Tips** troubleshooting guide, and instant **English / 简体中文** switching.
- **Smart URL Cleaner & Auto-Save**: Automatically strips `http://`, `https://`, trailing slashes, extra spaces, and duplicate lines on paste. Supports `# notes` and `host:port`, with preset groups and automatic persistence.
- **Interactive Results Table**: Resizable columns, sortable by average latency or packet loss, color-coded status (Green/Yellow/Red), live jitter sparklines, and right-click actions (retest row, copy row, export CSV).
- **Proxy / TUN Detection & Dual-Mode Testing**:
  - Defaults to **Web Connection (TCP 443/80)** to bypass ICMP Ping blocks, with optional **Standard Ping (ICMP)**.
  - Automatically detects `198.18.0.0/15` virtual proxy IPs (`Proxy Hijacked`) and lets you switch to **Physical NIC Direct** (bypassing proxy Fake-IP DNS) to measure real local broadband speed.

## 核心特性 (中文)

- **通俗易懂的大白话界面**：无生硬网络术语，提供内置“使用小贴士”排查指南，支持 **简体中文 / English** 一键切换。
- **智能网址清洗与自动记忆**：粘贴时自动去除 `http://`、`https://`、末尾斜杠、多余空格与重复行；支持 `# 备注` 与 `域名:端口`；内置分组且自动记忆上次输入。
- **直观测速结果表格**：支持拖拽列宽、表头排序、红黄绿状态指示、波动迷你曲线，以及右键单独重测、复制与导出 CSV。
- **防假数据与双模式测速**：
  - 默认 **模拟网页连接（TCP 443/80）**，解决国内网站禁 Ping 问题；可选 **常规测速（ICMP）**。
  - 自动识别 `198.18.0.0/15` 代理虚拟网卡网段，支持切换 **物理网卡直连（绕过代理 Fake-IP）**。

## Build from Source / 从源码编译

```bash
swift build -c release
```

## Requirements / 系统要求

- macOS 14.0+ (Apple Silicon)
