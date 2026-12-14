"""Renders a preview video of a sing-along's word highlight, for checking the timing by ear.

Not a screen recording of the app: it draws the lyrics panel with the same rules as SingAlongPanel
(the cue whose start <= t < end gets the golden background; gaps have none; the current line is
eased to ~20% from the top of the lyrics panel) over the bundled recording.

  python3 tools/render_timing_preview.py song_l1_golden_drop out.mp4 [--from 0 --to 29]
Needs pillow and ffmpeg.
"""
import argparse, json, os, subprocess, sys
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APP = os.path.join(ROOT, "PhonicsPond", "PhonicsPond")
RES = os.path.join(APP, "Resources")
W, H, FPS = 1280, 720, 30
INK, INK_SOFT, CREAM, BUTTER, BUTTER_DEEP = (28, 31, 69), (74, 79, 122), (251, 246, 234), (255, 230, 138), (242, 198, 74)
LAVENDER, BLUE = (221, 212, 248), (47, 139, 234)


def font_path(name):
    for root, _, files in os.walk(RES):
        if name in files:
            return os.path.join(root, name)
    sys.exit(f"{name} not found")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("audio"); ap.add_argument("out")
    ap.add_argument("--from", dest="t0", type=float, default=0.0)
    ap.add_argument("--to", dest="t1", type=float, default=None)
    a = ap.parse_args()

    timing = json.load(open(os.path.join(RES, "Content", "song_timing", f"{a.audio}.timing.json")))
    song = next(s for s in json.load(open(os.path.join(RES, "Content", "songbook.json")))["songs"] if s["id"] == timing["song"])
    audio = next(os.path.join(RES, "Audio", f"{a.audio}.{e}") for e in ("m4a", "wav", "mp3") if os.path.exists(os.path.join(RES, "Audio", f"{a.audio}.{e}")))
    t1 = a.t1 if a.t1 is not None else timing["audioDuration"]
    cues = timing["words"]

    bold = ImageFont.truetype(font_path("Andika-Bold.ttf"), 34)
    small = ImageFont.truetype(font_path("Andika-Bold.ttf"), 20)
    title_font = ImageFont.truetype(font_path("Andika-Bold.ttf"), 28)
    picture = None
    for root, _, files in os.walk(os.path.join(RES, "Assets.xcassets")):
        for f in files:
            if f.startswith(song["picture"]) and f.endswith((".jpg", ".png")):
                picture = Image.open(os.path.join(root, f)).convert("RGB").resize((380, 380))

    # Lay out the lyrics once (stable positions: highlighting never moves words).
    panel_x, panel_y, panel_w, panel_h = 470, 190, 770, 500
    pad_x, pad_y, gap = 5, 2, 2
    space = bold.getlength(" ") - 2 * pad_x - gap
    items, line_top, y = [], {}, 0
    for s, sec in enumerate(song["sections"]):
        items.append(("label", sec["label"], 0, y)); y += 34
        for l, line in enumerate(sec["lines"]):
            line_top[f"s{s}.l{l}"] = y
            x = 0
            for w, tok in enumerate(line.split()):
                tw = bold.getlength(tok) + 2 * pad_x
                if x > 0 and x + tw > panel_w - 20:
                    x = 0; y += 48
                items.append(("word", tok, x, y, f"s{s}.l{l}.w{w}", tw))
                x += tw + gap + max(0, space)
            y += 52
        y += 18

    def cue_at(t):
        for c in cues:
            if c["start"] <= t < c["end"]:
                return c
        return None

    def scroll_line(t):
        last = None
        for c in cues:
            if c["start"] <= t: last = c["id"].rsplit(".w", 1)[0]
            else: break
        return last

    ff = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS),
                           "-i", "-", "-ss", str(a.t0), "-t", str(t1 - a.t0), "-i", audio, "-map", "0:v", "-map", "1:a",
                           "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "23", "-c:a", "aac", "-b:a", "128k", "-shortest", a.out],
                          stdin=subprocess.PIPE)
    scroll, n = 0.0, int((t1 - a.t0) * FPS)
    for i in range(n):
        t = a.t0 + i / FPS
        active = cue_at(t)
        line = scroll_line(t)
        target = max(0.0, line_top[line] - panel_h * 0.2) if line else 0.0
        scroll += (target - scroll) * 0.12          # gentle easing, like the app's 0.6 s scroll
        img = Image.new("RGB", (W, H), (159, 211, 244))
        d = ImageDraw.Draw(img)
        d.rounded_rectangle((20, 20, W - 20, H - 20), 36, fill=CREAM)
        if picture: img.paste(picture, (45, 60))
        d.text((235, 470), song["title"], font=title_font, fill=INK, anchor="mt")
        d.text((45, 640), "Timing preview · not a screen recording", font=small, fill=INK_SOFT)
        # controls row + progress
        d.rounded_rectangle((470, 50, 640, 110), 30, fill=BLUE); d.text((555, 80), "Pause", font=small, fill="white", anchor="mm")
        d.rounded_rectangle((655, 50, 835, 110), 30, fill=LAVENDER); d.text((745, 80), "Restart", font=small, fill=INK, anchor="mm")
        d.text((1240, 80), f"{int(t)//60}:{int(t)%60:02d} / {int(timing['audioDuration'])//60}:{int(timing['audioDuration'])%60:02d}", font=small, fill=INK_SOFT, anchor="rm")
        d.rounded_rectangle((470, 130, 1240, 142), 6, fill=LAVENDER)
        d.rounded_rectangle((470, 130, 470 + 770 * t / timing["audioDuration"], 142), 6, fill=BLUE)
        # lyrics panel (clipped)
        layer = Image.new("RGB", (panel_w, panel_h), CREAM)
        ld = ImageDraw.Draw(layer)
        for it in items:
            yy = it[3] - scroll
            if yy < -60 or yy > panel_h: continue
            if it[0] == "label":
                tw = small.getlength(it[1]) + 24
                ld.rounded_rectangle((0, yy, tw, yy + 28), 14, fill=LAVENDER); ld.text((12, yy + 3), it[1], font=small, fill=INK_SOFT)
            else:
                _, tok, x, _, wid, tw = it
                if active and active["id"] == wid:
                    ld.rounded_rectangle((x, yy, x + tw, yy + 46), 10, fill=BUTTER, outline=BUTTER_DEEP, width=2)
                ld.text((x + pad_x, yy + pad_y), tok, font=bold, fill=INK)
        img.paste(layer, (panel_x, panel_y))
        ff.stdin.write(img.tobytes())
    ff.stdin.close(); ff.wait()
    print("wrote", a.out)


if __name__ == "__main__":
    main()
