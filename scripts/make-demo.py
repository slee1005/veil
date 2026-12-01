#!/usr/bin/env python3
"""Create an English illustrated walkthrough, using exported native Veil controls.

All document content is fictional. This script never captures the user's display.
Requires Pillow and ffmpeg. Run scripts/make-demo.sh on macOS to export native UI first.
"""
from __future__ import annotations

import argparse
import math
from pathlib import Path
import subprocess
import textwrap

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
W, H, FPS, DURATION = 1920, 1080, 24, 64
MINT = (148, 239, 203)
WHITE = (241, 246, 246)
MUTED = (149, 168, 172)
CHAPTERS = [
    (0, 6, "Share only what you choose.",
     "Meet Veil: movable, always-on-top screen masks for focused meetings.", "01-place"),
    (6, 14, "01  Place and resize your mask",
     "Drag a mask over an area. Drag its edges or corners to resize it.", "01-place"),
    (14, 24, "02  Find the right amount of blur",
     "Adjust blur from 0 to 100%. At 10%, your document remains mostly readable.", "03-light"),
    (24, 32, "03  Add as many masks as you need",
     "Click Add, or press Command + N. Every mask has its own settings.", "04-multiple"),
    (32, 40, "04  Choose a rectangle or a circle",
     "Select Circle for a round mask. It stays circular when you resize it.", "05-circle"),
    (40, 48, "05  Fully hide sensitive information",
     "Choose Solid Cover for an opaque mask. It fully covers the selected area.", "06-solid"),
    (48, 56, "06  Lock your masks, then present",
     "Lock masks to click through to the app underneath. Use the shortcut to reopen controls.", "07-locked"),
    (56, 64, "Ready for your next meeting.",
     "Share the entire display, and confirm the masks appear in your meeting's sharing preview.", "07-locked"),
]


def font(size: int, bold: bool = False, mono: bool = False):
    candidates = (["/System/Library/Fonts/Menlo.ttc"] if mono else []) + [
        f"/System/Library/Fonts/Supplemental/Arial{' Bold' if bold else ''}.ttf",
        f"/usr/share/fonts/truetype/dejavu/DejaVuSans{'-Bold' if bold else ''}.ttf",
    ]
    for candidate in candidates:
        if Path(candidate).exists():
            return ImageFont.truetype(candidate, size)
    return ImageFont.load_default(size=size)


FONTS = {(size, bold): font(size, bold) for size in [14, 16, 18, 20, 22, 24, 26, 28, 30, 34, 42, 48, 54, 66, 82]
         for bold in [False, True]}


def text(draw, xy, value, size=24, color=WHITE, bold=False, anchor=None):
    draw.text(xy, value, font=FONTS.get((size, bold)) or font(size, bold), fill=color, anchor=anchor)


def rr(draw, rect, fill, radius=16, outline=None, width=1):
    draw.rounded_rectangle(rect, radius, fill=fill, outline=outline, width=width)


def ease(value):
    value = min(1, max(0, value))
    return value * value * (3 - 2 * value)


def lerp(a, b, amount):
    return a + (b - a) * amount


def cursor(image, position, click=False):
    x, y = position
    draw = ImageDraw.Draw(image)
    if click:
        draw.ellipse((x - 26, y - 26, x + 26, y + 26), outline=MINT, width=3)
    points = [(x, y), (x + 2, y + 31), (x + 11, y + 23), (x + 19, y + 39),
              (x + 26, y + 35), (x + 18, y + 20), (x + 31, y + 18)]
    draw.polygon(points, fill=(250, 250, 250), outline=(10, 20, 23), width=2)


def background():
    image = Image.new("RGB", (W, H))
    draw = ImageDraw.Draw(image)
    for y in range(H):
        fraction = y / H
        draw.line((0, y, W, y), fill=(int(13 + 4 * fraction), int(24 + 7 * fraction), int(29 + 10 * fraction)))
    return image


def sample_document():
    image = background()
    draw = ImageDraw.Draw(image)
    # A fictional document, not a recording of an existing app or account.
    rr(draw, (56, 150, 1368, 950), (237, 242, 242), 18, (83, 103, 109))
    rr(draw, (56, 150, 1368, 201), (37, 51, 58), 18)
    draw.rectangle((56, 180, 1368, 201), fill=(37, 51, 58))
    for x, color in [(80, (242, 106, 99)), (103, (245, 195, 81)), (126, (104, 204, 131))]:
        draw.ellipse((x, 170, x + 12, 182), fill=color)
    text(draw, (712, 176), "Example Workspace  /  Meeting brief", 18, WHITE, anchor="mm")
    draw.rectangle((57, 202, 267, 931), fill=(221, 230, 231))
    text(draw, (82, 240), "WORKSPACE", 16, (82, 107, 111), True)
    for y, title in [(295, "Overview"), (352, "Project brief"), (409, "Documents"), (466, "Team notes")]:
        if title == "Project brief":
            rr(draw, (71, y - 14, 252, y + 27), (196, 216, 213), 8)
        text(draw, (90, y), title, 20, (38, 67, 72), title == "Project brief")
    text(draw, (82, 881), "SAMPLE DATA", 14, (82, 107, 111), True)
    text(draw, (317, 242), "MEETING BRIEF", 16, (81, 113, 114), True)
    text(draw, (317, 278), "A clearer conversation.", 42, (22, 49, 55), True)
    text(draw, (317, 342), "A fictional document for this illustrated walkthrough.", 22, (91, 113, 118))
    rr(draw, (316, 391, 996, 563), (255, 255, 255), 12, (211, 222, 222))
    text(draw, (338, 414), "ACCOUNT DETAILS", 16, (101, 123, 125), True)
    text(draw, (338, 454), "alex@example.com", 30, (30, 58, 62), True)
    text(draw, (338, 505), "Example ID: DEMO-0042", 24, (81, 105, 109))
    rr(draw, (1033, 245, 1328, 563), (223, 234, 232), 12)
    draw.ellipse((1114, 277, 1248, 411), fill=(156, 195, 183))
    text(draw, (1181, 344), "AL", 42, (35, 84, 73), True, "mm")
    text(draw, (1181, 448), "Alex Lane", 24, (32, 67, 68), True, "mm")
    text(draw, (1181, 487), "Demo profile", 18, (89, 116, 115), anchor="mm")
    text(draw, (317, 600), "Project snapshot", 26, (33, 68, 73), True)
    rr(draw, (316, 649, 996, 755), (255, 255, 255), 12, (211, 222, 222))
    text(draw, (338, 670), "PAYMENT REFERENCE — FICTIONAL", 16, (101, 123, 125), True)
    text(draw, (338, 710), "SAMPLE-REF-1234-5678", 28, (30, 58, 62), True)
    text(draw, (317, 803), "Agenda", 24, (33, 68, 73), True)
    for index, label in enumerate(["Review progress", "Discuss next steps", "Assign follow-ups"]):
        x = 320 + index * 300
        draw.ellipse((x, 855, x + 9, 864), fill=(68, 147, 122))
        text(draw, (x + 20, 847), label, 20, (79, 104, 109))
    return image


DOCUMENT = sample_document()
BLURRED = DOCUMENT.filter(ImageFilter.GaussianBlur(18))


def apply_mask(image, rect, label, strength=0.1, solid=False, circle=False, editing=True):
    box = tuple(int(v) for v in rect)
    size = (max(1, box[2] - box[0]), max(1, box[3] - box[1]))
    if solid:
        patch = Image.new("RGB", size, (12, 17, 20))
    else:
        patch = Image.blend(image.crop(box), BLURRED.crop(box), min(1, max(0, strength)))
    alpha = Image.new("L", size, 0)
    shape = ImageDraw.Draw(alpha)
    if circle:
        shape.ellipse((0, 0, size[0] - 1, size[1] - 1), fill=255)
    else:
        shape.rectangle((0, 0, size[0] - 1, size[1] - 1), fill=255)
    image.paste(patch, box[:2], alpha)
    if editing:
        draw = ImageDraw.Draw(image)
        if circle:
            draw.ellipse(box, outline=(81, 191, 155), width=3)
        else:
            draw.rectangle(box, outline=(81, 191, 155), width=3)
            if size[0] > 240:
                rr(draw, (box[0] + 10, box[1] + 9, box[0] + 210, box[1] + 39), (24, 43, 44), 5)
                text(draw, (box[0] + 20, box[1] + 15), label + " · Drag to move", 14)
        for x in (box[0], box[2]):
            for y in (box[1], box[3]):
                draw.rectangle((x - 4, y - 4, x + 4, y + 4), fill=MINT, outline=(28, 82, 68))


def caption(draw, value):
    lines = textwrap.wrap(value, 102)
    height = len(lines) * 35 + 24
    top = 1053 - height
    rr(draw, (70, top, 1850, 1055), (10, 21, 26), 12, (49, 75, 78))
    for index, line in enumerate(lines):
        text(draw, (960, top + 13 + index * 35), line, 28, WHITE, anchor="mt")


def centered_card(image, title, subtitle, footer, introduction=False):
    layer = Image.new("RGBA", image.size)
    draw = ImageDraw.Draw(layer)
    rr(draw, (150, 285, 1274, 770), (12, 30, 35, 244), 26, (70, 125, 112), 2)
    text(draw, (210, 338), "VEIL", 82, MINT, True)
    text(draw, (210, 464), title, 48, WHITE, True)
    text(draw, (210, 548), subtitle, 26, MUTED)
    rr(draw, (210, 642, 1120, 710), (27, 64, 59), 12)
    text(draw, (240, 662), footer, 24, MINT, True)
    if introduction:
        text(draw, (210, 732), "Illustrated walkthrough · Native UI renders · Fictional data", 16, MUTED)
    return Image.alpha_composite(image.convert("RGBA"), layer).convert("RGB")


def make_frame(time, panels):
    chapter = next(c for c in CHAPTERS if c[0] <= time < c[1])
    start, end, title, subtitle, panel_name = chapter
    image = DOCUMENT.copy()
    editing = time < 50
    account = (328, 404, 982, 547)
    if 6 <= time < 10:
        amount = ease((time - 6) / 3)
        account = tuple(lerp(a, b, amount) for a, b in zip((710, 515, 1140, 625), account))
    strength = 0.1
    if 14 <= time < 19.5:
        strength = 0.1 + 0.7 * ease((time - 14) / 1.5)
        panel_name = "02-strong"
    apply_mask(image, account, "Account", strength=strength, editing=editing)
    if time >= 25:
        progress = ease((time - 25) / 1.3)
        reference = (328, lerp(779, 662, progress), 982, lerp(874, 750, progress))
        apply_mask(image, reference, "Reference", strength=0.1, solid=time >= 41, editing=editing)
    if time >= 28:
        circle = time >= 33
        diameter = 152 + 38 * ease((time - 35) / 2) if circle else 154
        center = (1181, 344)
        rect = (center[0] - diameter / 2, center[1] - diameter / 2,
                center[0] + diameter / 2, center[1] + diameter / 2)
        apply_mask(image, rect, "Profile", strength=0.1, circle=circle, editing=editing)
    draw = ImageDraw.Draw(image)
    text(draw, (56, 27), "VEIL  /  ENGLISH QUICKSTART", 18, MINT, True)
    text(draw, (56, 66), title, 42, WHITE, True)
    text(draw, (1864, 38), f"{min(8, CHAPTERS.index(chapter) + 1):02d} / 08", 20, MUTED, anchor="rt")
    # These panels are rendered from the app's own SwiftUI views, not recreated controls.
    panel = panels[panel_name]
    panel_x = 1424
    if time >= 52:
        panel_x += round(520 * ease((time - 52) / 1.3))
    image.paste(panel, (panel_x, 150), panel)
    draw = ImageDraw.Draw(image)
    if panel_x < W:
        for offset, color in [(16, (241, 102, 98)), (34, (244, 191, 80)), (52, (101, 198, 128))]:
            draw.ellipse((panel_x + offset, 164, panel_x + offset + 10, 174), fill=color)
    if 6 <= time < 10:
        cursor(image, (account[0] + 240, account[1] + 75))
    elif 10 <= time < 14:
        cursor(image, (account[2] - 2, account[3] - 2), time % 2 < 0.5)
    elif 14 <= time < 24:
        rr(draw, (1033, 602, 1328, 703), (22, 50, 52), 14)
        text(draw, (1181, 627), f"{round(strength * 100)}% BLUR", 28, MINT, True, "mt")
        text(draw, (1181, 669), "Mostly readable" if strength < 0.3 else "Stronger effect", 18, WHITE, anchor="mt")
    elif 24 <= time < 27:
        cursor(image, (1835, 330), True)
    elif 32 <= time < 35:
        cursor(image, (1254, 408), True)
    elif 40 <= time < 43:
        cursor(image, (1780, 670), True)
    elif 48 <= time < 51:
        cursor(image, (1632, 864), True)
    elif 52 <= time < 56:
        rr(draw, (404, 785, 1194, 889), (22, 50, 52), 14)
        text(draw, (434, 805), "REOPEN CONTROLS", 18, MINT, True)
        text(draw, (434, 842), "CONTROL + OPTION + COMMAND + P", 28, WHITE, True)
        cursor(image, (539, 846), True)
    if time < 6:
        image = centered_card(image, "Share only what you choose.", "Screen masks for focused meetings on macOS.",
                              "Light blur. Solid covers. Any number of masks.", True)
    elif time >= 56:
        image = centered_card(image, "Share your entire screen.", "Always check the meeting's sharing preview.",
                              "github.com/slee1005/veil   ·   Korean + English")
    draw = ImageDraw.Draw(image)
    caption(draw, subtitle)
    # Thin timeline and disclosure remain visible in every scene.
    draw.rectangle((0, H - 5, round(W * time / DURATION), H), fill=MINT)
    text(draw, (1864, 955), "Illustrated demo · Sample data", 14, MUTED, anchor="rt")
    return image


def srt_time(seconds):
    milliseconds = round(seconds * 1000)
    return f"{milliseconds // 3600000:02d}:{milliseconds // 60000 % 60:02d}:{milliseconds // 1000 % 60:02d},{milliseconds % 1000:03d}"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--preview", action="store_true", help="Export a contact sheet without encoding the video")
    args = parser.parse_args()
    media = ROOT / "media"
    work = media / ".work"
    work.mkdir(parents=True, exist_ok=True)
    panels = {}
    for path in (work / "native-ui").glob("*.png"):
        panel = Image.open(path).convert("RGBA").resize((440, 800), Image.Resampling.LANCZOS)
        alpha = Image.new("L", panel.size)
        ImageDraw.Draw(alpha).rounded_rectangle((0, 0, 439, 799), 14, fill=255)
        panel.putalpha(alpha)
        panels[path.stem] = panel
    if len(panels) != 7:
        raise SystemExit("Native UI assets are missing. Run bash scripts/make-demo.sh first.")
    poster = make_frame(36, panels)
    poster.save(media / "veil-demo-poster.jpg", quality=92)
    sheet = Image.new("RGB", (1280, 1440), (12, 25, 30))
    for index, seconds in enumerate([2, 9, 16, 21, 28, 36, 44, 54]):
        still = make_frame(seconds, panels).resize((640, 360), Image.Resampling.LANCZOS)
        sheet.paste(still, ((index % 2) * 640, (index // 2) * 360))
    sheet.save(work / "contact-sheet.jpg", quality=90)
    subtitles = "\n\n".join(f"{index}\n{srt_time(start)} --> {srt_time(end)}\n" + "\n".join(textwrap.wrap(caption_text, 80))
                              for index, (start, end, _, caption_text, _) in enumerate(CHAPTERS, 1)) + "\n"
    (media / "veil-demo-en.srt").write_text(subtitles)
    if args.preview:
        print(work / "contact-sheet.jpg")
        return
    output = media / "veil-demo-en.mp4"
    command = ["ffmpeg", "-hide_banner", "-loglevel", "warning", "-y",
               "-f", "rawvideo", "-vcodec", "rawvideo", "-pix_fmt", "rgb24",
               "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-",
               "-an", "-c:v", "libx264", "-preset", "medium", "-crf", "25",
               "-pix_fmt", "yuv420p", "-movflags", "+faststart",
               "-metadata", "title=Veil — English Quickstart",
               "-metadata", "comment=Illustrated walkthrough with native UI renders and fictional sample data. English captions. No live screen recording.",
               str(output)]
    process = subprocess.Popen(command, stdin=subprocess.PIPE)
    try:
        for frame_index in range(FPS * DURATION):
            frame = make_frame(frame_index / FPS, panels)
            process.stdin.write(frame.tobytes())
            if frame_index % (FPS * 8) == 0:
                print(f"Rendered {frame_index // FPS:02d}/{DURATION}s", flush=True)
    finally:
        process.stdin.close()
    if process.wait() != 0:
        raise SystemExit("ffmpeg encoding failed")
    print(f"Created {output} ({output.stat().st_size:,} bytes)")


if __name__ == "__main__":
    main()
