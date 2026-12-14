# Scene renderer investigation

Source review: 2026-12-13. These are runtime renderers, rather than standalone
compilers that turn every Scene wallpaper into a portable playable file.

| Project | Renderer/platform | Fit for this macOS app |
| --- | --- | --- |
| [catsout/wallpaper-scene-renderer](https://github.com/catsout/wallpaper-scene-renderer) | Archived; moved to Waywallen OWE | Follow its successor for current work |
| [waywallen/open-wallpaper-engine](https://github.com/waywallen/open-wallpaper-engine) | C++20, Vulkan 1.1; Linux window backends | Useful reference, requires a separate macOS port and embedding layer |
| [Almamu/linux-wallpaperengine](https://github.com/Almamu/linux-wallpaperengine) | C++, OpenGL 3.3; X11/Wayland, MPV, PulseAudio | Runtime rendering exists; desktop/audio dependencies need replacement on macOS |
| [Unayung/wallpaper-engine-mac](https://github.com/Unayung/wallpaper-engine-mac) | Swift, SpriteKit, macOS 13+ | Selected for a directly compatible, limited first implementation |

## What the Linux implementation provides

The Waywallen standalone viewer accepts the original `scene.pkg` and Wallpaper
Engine `assets/` directory:

```sh
./bin/owe-scene /path/to/wallpaper_engine/assets /path/to/item/scene.pkg
```

Its current [BUILD.md](https://github.com/waywallen/open-wallpaper-engine/blob/main/BUILD.md)
requires Clang 22+, lito, Vulkan, LZ4, and Linux window-system libraries. Its CLI
has a headless/screenshot mode, which is useful for future fixture comparisons.
Successful Linux rendering does not establish successful macOS rendering.

## What is integrated now

The SpriteKit implementation reads PKGV archives, scene/model/material JSON and
some embedded PNG/JPEG textures. It draws static image layers. When image layers
cannot be decoded, it may show the preview image instead. A Scene loaded in the
library therefore does not establish full animation support.

Unsupported: DXT-compressed textures, custom shader effects, SceneScript execution,
audio response, particle rendering, camera parallax and timeline/sprite animation.
The upstream particle-building helpers remain unused. No Linux renderer code or
binary has been integrated.

## Work required for a fuller backend

1. Pin a specific renderer revision and review its component licenses before reuse.
2. Separate scene/package/shader logic from Linux window and audio backends.
3. Implement a macOS surface and audio/input bridge; evaluate Vulkan through
   MoltenVK versus a native Metal implementation using real wallpapers.
4. Connect pause, frame rate, resize and wallpaper switching to the existing app.
5. Validate on a real Mac. Headless CI checks cannot prove desktop placement,
   interaction, visual fidelity or power consumption.

Do not mark full Scene compatibility complete before those checks pass.
