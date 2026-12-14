# Open-Wallpaper-Engine-by-JG
a branch from project open-wallpaper-engine, willing to develop, including Steam Workshop and supporting Scene
# 梦想遥遥无几，但是行动证明一切

Dream:
目标与进度：
1. Steam Workshop search and SteamCMD download: implementation integrated; build and account/download verification are tracked separately below.
2. Scene wallpapers: basic static-layer implementation integrated; full animation/effect compatibility is still a goal.

## 当前进度

这是一个面向 **macOS 13+** 的开源动态壁纸应用，使用 SwiftUI、AVKit、WebKit 和 SpriteKit。
Windows 可以编辑源码；运行应用仍需要 Mac。

## 下载应用

前往 [Releases](https://github.com/J1mmyGu0/Open-Wallpaper-Engine-by-JG/releases)
下载 `macOS-universal.zip`，解压后把 `Open Wallpaper Engine.app` 拖进“应用程序”。
安装与首次打开说明见 [INSTALL-macOS.md](INSTALL-macOS.md)。
当前预览版采用 ad-hoc 本地签名，尚未经过 Apple 公证。

| 功能 | 当前实现与限制 |
| --- | --- |
| 视频、网页壁纸 | 保留原有播放功能；具体格式和网页兼容性需要实机验证 |
| 创意工坊搜索 | 已接入 Steam Web API，支持关键词、排序、标签和分页；需要用户自己的 Web API key |
| SteamCMD 下载 | 检测可执行文件、登录/缓存登录、Steam Guard 输入、下载状态、重试和导入；真实账号流程待验证 |
| Scene 壁纸 | PKG/JSON/部分 PNG、JPEG 纹理和静态图层；不支持完整动态场景 |
| 复杂 Scene 效果 | DXT、粒子、音频响应、脚本、鼠标视差、自定义着色器和动画尚不支持；可能退回预览图 |

“已接入”表示源码已实现并接入工程，不表示所有功能已通过实机测试。

## 创意工坊使用

1. 打开 Workshop 标签，在 API key 设置中填写自己的
   [Steam Web API key](https://steamcommunity.com/dev/apikey)，然后搜索壁纸。
2. 展开 Steam download setup，定位已经安装的 `steamcmd` / `steamcmd.sh`。
3. 使用拥有 Wallpaper Engine 的 Steam 账号登录；按提示输入 Steam Guard 代码或在 Steam 应用中确认后重试。
4. 点击 Download；导入成功后壁纸会出现在本地列表。失败可重试。

搜索使用 Web API key，下载使用 SteamCMD 登录，两者分开处理。
应用不保存 Steam 密码；只记住用户名，登录缓存由 SteamCMD 管理。
Web API key 当前保存在本机应用偏好设置中。请勿把凭据提交到仓库。

新壁纸存储在 `~/Documents/Open Wallpaper Engine/`；原先直接放在 Documents
下的壁纸和手动选定的目录仍可读取，不会自动搬移或删除。
此版本使用普通桌面应用权限运行，以便调用外部 SteamCMD，未启用 App Sandbox。

## 没有 Mac 时如何检查

[macOS build and core checks](../../actions/workflows/macos-build.yml) 会在 GitHub
托管的 Mac 上运行核心检查、编译 Intel/Apple Silicon 通用应用，签名并验证最终 ZIP。
触发条件为 push、pull request，也可以从 Actions 手动运行。
需要以对应提交的绿色运行结果为准；仅添加工作流不代表已经编译通过。

主分支 push 构建成功后，会根据 `release.json` 发布尚不存在的版本，包含 `.app` ZIP、
安装说明及 SHA-256；已存在的 Release 不会自动覆盖。

在 Windows 本地可以运行：

```powershell
python scripts/check_project.py
```

该检查验证工程引用和资源格式，不能代替 Swift 编译。
GitHub 的 Mac 编译也不能代替桌面播放、视觉效果、耗电和 Steam 登录下载的实机验证。

## Scene 方案与来源

Linux 已有可工作的 Scene 渲染器，包括
[waywallen/open-wallpaper-engine](https://github.com/waywallen/open-wallpaper-engine)
和 [Almamu/linux-wallpaperengine](https://github.com/Almamu/linux-wallpaperengine)。
其图形、窗口和音频依赖需要适配后才能接入本应用；本次未集成 Linux 后端。
详见 [Scene 后端调查](docs/scene-backends.md)。

本次工坊和基础 Scene 功能改编自
[Unayung/wallpaper-engine-mac](https://github.com/Unayung/wallpaper-engine-mac)，
保留 GPL-3.0 许可证及原作者署名，详见 [AUTHORS.md](AUTHORS.md)。
本项目与 Steam 上的商业 Wallpaper Engine 没有官方关联。
