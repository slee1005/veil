# Veil

A native macOS menu bar app for selectively covering parts of your screen during meetings. Requires macOS 13 or later. Built with Swift, AppKit, and SwiftUI; no external dependencies or server.

[한국어 안내](README.ko.md)

[![Watch the English quickstart](media/veil-demo-poster.jpg)](media/veil-demo-en.mp4)

**[Watch / download the English walkthrough](media/veil-demo-en.mp4)** — 64 seconds, 1080p, with English captions. This is an illustrated walkthrough using app UI renders and fictional document content, not a live screen recording. [Video details and reproduction instructions](media/README.md).

## Build and run

```sh
bash scripts/build-app.sh
open "dist/Veil English.app"
```

The script creates **Veil.app** (Korean) and **Veil English.app** (English). Run one at a time: both use the same global shortcuts. Each version stores its own settings. Builds target the current Mac's architecture and use an ad-hoc signature for local use. Distribution to other Macs requires separate Developer ID signing and notarization.

## Use

1. Drag a mask into position. Drag its edges or corners to resize.
2. Choose **Blur** or **Solid Cover**, and **Rectangle** or **Circle**. Circular masks stay circular while resizing.
3. Set **Blur strength** between 0 and 100%. The default is **10%**, where the original document remains mostly visible. At 0% there is no blur; at 100% the native system blur is fully applied. Strength controls the blur window's compositing opacity, rather than its system-defined radius. Editing handles remain clearly visible. Solid Cover stays fully opaque at every strength.
4. Click **Add** or press **Command + N** to create more masks. There is no application limit; available memory and graphics performance determine the practical limit. Scroll the list to manage each mask independently. Use its menu to duplicate or delete it.
5. Click **Done · Lock & Hide Controls**. Locked masks pass clicks through to the app underneath.
6. Share your **entire display** in your meeting app, then check the sharing preview to confirm the masks appear.
7. Open controls again from the menu bar icon or its shortcut. Closing the controls keeps masks running. Choose **Quit Veil** in the menu bar to exit.

| Global shortcut | Action |
| --- | --- |
| Control + Option + Command + H | Show/hide all masks |
| Control + Option + Command + L | Lock/unlock all masks |
| Control + Option + Command + N | Create a mask and open controls |
| Control + Option + Command + P | Open controls |

If a shortcut is unavailable, the controls show a notice. All actions remain accessible from the menu bar. You can also right-click an unlocked mask to add another mask, change its mode, lock it, duplicate it, or delete it.

Settings, including geometry, shape, strength, and lock state, are saved locally. If a monitor is disconnected, off-screen masks move onto a remaining display. Masks are shown again at the next launch, even if hidden in the previous session.

## Screen sharing behavior

- Sharing a single app window or browser tab may omit Veil. Some meeting apps also exclude overlay apps from display captures. Always check the sharing preview before relying on a cover. Apple's [capture filters](https://developer.apple.com/documentation/screencapturekit/capturing-screen-content-in-macos) distinguish display capture from individual window capture.
- Blur reduces readability. Use **Solid Cover** to hide sensitive information. Veil doesn't alter the underlying document.
- Masks stay at fixed screen coordinates. They don't follow document contents when you move or scroll the underlying app.
- Masks use a high window level and [full-screen/Spaces behaviors](https://developer.apple.com/documentation/appkit/nswindow/collectionbehavior-swift.struct). They aren't guaranteed to cover macOS security screens or every system overlay. Verify your full-screen, multi-monitor, and Stage Manager setup.
- The app uses the native [behind-window effect](https://developer.apple.com/documentation/appkit/nsvisualeffectview/blendingmode-swift.enum/behindwindow). System transparency settings can change its appearance. Veil does not capture, record, or upload your screen and doesn't request Screen Recording or Accessibility access.

## Tests

```sh
bash scripts/test.sh
```

Tests cover resizing, circular geometry and rendering, 150-mask creation and persistence, old-settings migration, display recovery, corrupted settings, selection after duplication/deletion, window levels, click-through locks, and blur visibility.

## Repository

- `Sources/Veil/`: native app, overlays, controls, hotkeys, persistence, and localization.
- `Tests/VeilTests/`: behavior tests and opt-in UI fixtures for the demo.
- `scripts/build-app.sh`: builds both language variants with local ad-hoc signing.
- `media/`: English walkthrough, poster, and subtitle file.
- `scripts/make-demo.sh`: regenerates the illustrated video from app UI fixtures.
