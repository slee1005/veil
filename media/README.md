# English usage walkthrough

- **Video:** [veil-demo-en.mp4](veil-demo-en.mp4)
- **Subtitles:** [veil-demo-en.srt](veil-demo-en.srt)
- **Poster:** [veil-demo-poster.jpg](veil-demo-poster.jpg)
- **Format:** 1920 × 1080, 24 fps, H.264 MP4, 64 seconds.
- **Language:** English UI and burned-in English captions; silent by design.

The video is an **illustrated walkthrough**, not a live screen recording. The settings panels are rendered from Veil's SwiftUI components. For static export, platform-native controls use equivalent SwiftUI representations. The sample document, pointer movements, and composited masks are animated illustrations; they are not measurements of a particular macOS version's blur. Every name, address, and reference in the document is fictional. No personal desktop content is captured.

## Chapters

| Time | Topic |
| --- | --- |
| 00:00 | Meet Veil |
| 00:06 | Place and resize a mask |
| 00:14 | Tune blur; compare 10% and 80% |
| 00:24 | Add multiple masks without an application limit |
| 00:32 | Choose rectangle or circle |
| 00:40 | Use Solid Cover for opaque coverage |
| 00:48 | Lock masks and reopen controls |
| 00:56 | Share the entire display and check the meeting preview |

## Recreate the video

Requires macOS, Swift 6 or later, Python 3 with Pillow, and ffmpeg with libx264. Veil itself has no Python or ffmpeg runtime dependency.

```sh
python3 -m venv .build/demo-venv
.build/demo-venv/bin/python -m pip install -r scripts/requirements-demo.txt
VEIL_DEMO_PYTHON="$PWD/.build/demo-venv/bin/python" bash scripts/make-demo.sh
```

If Pillow is already available to `python3`, run `bash scripts/make-demo.sh` directly. To render only a contact sheet, add `--preview`.

The native fixture exporter runs through the test harness. It uses a temporary settings suite and explicit sample state. It never reads the user's Veil settings or records the screen. Intermediate assets are written to `media/.work/`, which is excluded from Git. The MP4, JPEG poster, and SRT subtitles are the published outputs.
