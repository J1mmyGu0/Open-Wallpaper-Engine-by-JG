# 安装 Open Wallpaper Engine

系统要求：macOS 13 或更新版本，支持 Intel 与 Apple Silicon。

1. 下载名称以 `macOS-universal.zip` 结尾的文件。
2. 双击解压，把里面的 `Open Wallpaper Engine.app` 拖进“应用程序”文件夹。
3. 从“应用程序”打开应用。

当前预览版采用 ad-hoc 本地签名，没有 Apple Developer ID 签名及 Apple 公证。
macOS 可能阻止首次打开。确认文件来自本仓库后，可以按照
[Apple 的说明](https://support.apple.com/102445)，在“系统设置 → 隐私与安全”中
选择“仍要打开”，再按系统提示确认。不要关闭整个系统的安全保护。

创意工坊搜索需要自己的 Steam Web API key；下载需要单独安装 SteamCMD，
并登录拥有 Wallpaper Engine 的 Steam 账号。SteamCMD 不包含在此应用中。

Scene 当前仅支持基础静态图层，复杂动画、特效及部分纹理尚不支持，
有些壁纸会显示预览图。真实 Mac 桌面播放及真实账号下载尚待实机验证。

`SHA256SUMS.txt` 可用于核对下载文件的 SHA-256；终端中进入下载目录后运行：

```sh
shasum -a 256 -c SHA256SUMS.txt
```

请把 ZIP、INSTALL-macOS.md 和 SHA256SUMS.txt 放在同一目录后核对。
