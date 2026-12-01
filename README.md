<div align="center">
  <img src="assets/icon/app-icon.png" alt="Quinco Logo" width="80"/>
  <h1>Quinco</h1>
  <p>基于 Flutter 与 Rust 的本地双链笔记应用</p>
</div>

## ✨ 项目简介

Quinco 是一款本地双链笔记软件。前端使用 [Flutter](https://flutter.dev) 构建，数据存储与核心逻辑由 [Rust](https://www.rust-lang.org/) 编写，并通过 [flutter_rust_bridge](https://cjycode.com/flutter_rust_bridge) 自动桥接；底层采用内嵌 SQLite，所有数据只保存在本地，无需服务端。

## 🧩 功能特性

- **双链笔记**：文档之间通过链接互相引用，自动生成反向链接面板
- **关系图谱**：可视化展示当前工作空间内文档之间的引用网络
- **工作空间**：支持创建多个工作空间，可设置 emoji 与主题色并随时切换
- **历史版本**：后台自动归档内容变更，可查看、固定并恢复到任意历史版本
- **备份与恢复**：一键导出 `.quinco` 备份包（数据库一致性快照 + 设置 + 图片），可随时导入恢复

<div align="center">
  <img src="assets/screenshots/zh/home.png" alt="主页" width="92%">
</div>

## 🛠 技术栈

| 层级 | 选型                                                                  |
| ---- | --------------------------------------------------------------------- |
| 前端 | Flutter 3.50 / Dart，shadcn_flutter UI、appflowy_editor 编辑器        |
| 桥接 | flutter_rust_bridge 2.13（Dart ↔ Rust 自动生成绑定）                  |
| 后端 | Rust（edition 2021），rusqlite（bundled SQLite）、serde、uuid、chrono |

## 🚀 开发指南

环境要求由 [mise](https://mise.jdx.dev) 统一管理（见 `mise.toml`）：Flutter 3.50.0 与 Rust stable。首次使用前请先安装 mise 并执行 `mise install`，然后在项目根目录运行 `flutter pub get`。

```bash
# 重新生成应用图标并启动 macOS 调试
mise run dev

# 生成 flutter_rust_bridge 绑定，然后启动
mise run dev-g

# 完整重建：flutter clean + 重新生成 FRB 绑定，然后启动
mise run dev-c

```

修改 `rust/` 下的代码后，需要重新生成 FRB 绑定（`flutter_rust_bridge_codegen generate`）再编译运行，`dev-g` / `dev-c` 已将该步骤包含在内。

## 📄 开源协议

本项目基于 [MIT License](https://github.com/shichen437/Quinco/blob/main/LICENSE) 开源。
