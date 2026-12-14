# Authors and source attribution

- Haren Chen (@haren724): original Open Wallpaper Engine macOS application.
- MrWindDog: upstream application development.
- 1ris_W (@Erica-Iris): Chinese translation.
- Klaus Zhu (@klauszhu1105): app logo.
- Chen Chia Yang (@Unayung): Workshop browser, SteamCMD integration and SpriteKit Scene implementation used in this port.
- J1mmyGu0: Open-Wallpaper-Engine-by-JG project direction and repository.

Workshop and Scene sources were adapted from
[Unayung/wallpaper-engine-mac](https://github.com/Unayung/wallpaper-engine-mac)
at commit `aa29a89e627b2fb173bacbac3099cfa6ba411c04`.
The original source headers are retained where present. This repository remains
licensed under [GPL-3.0](LICENSE).

The imported modules are WorkshopView, WorkshopAPIService, WorkshopViewModel,
SteamCmdService, WallpaperDirectory, SceneWallpaperViewModel, SceneWallpaperView,
PKGParser, TEXParser and SceneModels. Local adaptations include single-display
integration, download verification and serialization, credential input handling,
retry/pagination behavior, library compatibility, and build/test automation.

The Linux projects listed in docs/scene-backends.md were investigated only;
their code and binaries are not bundled or linked into this application.
