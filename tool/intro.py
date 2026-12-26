#!/usr/bin/env python3
"""The Brightforth opening sequence for the launcher. Plain Python 3, nothing to install.

The logo pixels below come from web/brightforth-logo.png. Exit code 3 means this terminal cannot show it,
and the launcher draws its still banner instead. Any key skips to the last frame.
"""
import argparse
import base64
import math
import os
import random
import shutil
import sys
import time
import zlib

LOGO_W, LOGO_H = 302, 52
LOGO = zlib.decompress(base64.b64decode(
    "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"))

INK = (16, 16, 20)
CORAL = (255, 90, 54)
WHITE = (247, 247, 248)
MUTED = (154, 154, 166)
FPS = 30
LENGTH = 5.6


def clamp(v, low=0.0, high=1.0):
    return low if v < low else high if v > high else v


def ease(t):
    t = clamp(t)
    return 1 - (1 - t) ** 3


def mix(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def shrink(width):
    """Averages the logo down to the wanted width: a list of (x, y, coverage, colour, is_chevron)."""
    height = max(2, round(width * LOGO_H / LOGO_W))
    used = [any(LOGO[y * LOGO_W + x] & 127 for y in range(LOGO_H)) for x in range(LOGO_W)]
    gap = next((x for x in range(LOGO_W // 12, LOGO_W) if not used[x]), LOGO_W // 6)
    out = []
    for y in range(height):
        y0, y1 = y * LOGO_H // height, max((y + 1) * LOGO_H // height, y * LOGO_H // height + 1)
        for x in range(width):
            x0, x1 = x * LOGO_W // width, max((x + 1) * LOGO_W // width, x * LOGO_W // width + 1)
            total = coral = count = 0
            for sy in range(y0, y1):
                for sx in range(x0, x1):
                    v = LOGO[sy * LOGO_W + sx]
                    total += v & 127
                    coral += (v & 127) if v & 128 else 0
                    count += 1
            cover = total / (127 * count)
            if cover > 0.06:
                out.append((x, y, clamp(cover * 1.12), mix(WHITE, CORAL, coral / total), x0 < gap))
    return out, height


class Film:
    def __init__(self, columns, tagline, subtitle):
        self.w = columns
        logo_w = min(columns - 6, 108)
        self.logo, logo_h = shrink(logo_w)
        self.ox = (columns - logo_w) // 2
        self.oy = 4
        self.logo_w, self.logo_h = logo_w, logo_h
        rule_row = (self.oy + logo_h + 3) // 2
        self.rule_y = rule_row * 2
        self.tag_row, self.sub_row = rule_row + 2, rule_row + 3
        self.rows = rule_row + 5
        self.h = self.rows * 2
        self.tagline, self.subtitle = tagline, subtitle
        chevrons = [p for p in self.logo if p[4]]
        self.cx = self.ox + sum(p[0] for p in chevrons) / max(1, len(chevrons))
        self.cy = self.oy + logo_h / 2
        rng = random.Random(7)
        self.parts = []
        for x, y, cover, colour, chevron in self.logo:
            angle = rng.uniform(0, 2 * math.pi)
            reach = rng.uniform(0.35, 0.8) * columns
            delay = 0.25 + (0.0 if chevron else 0.35 + 0.55 * x / logo_w) + rng.uniform(0, 0.22)
            self.parts.append((x + self.ox, y + self.oy, cover, colour, chevron,
                               columns / 2 + math.cos(angle) * reach, self.h / 2 + math.sin(angle) * reach * 0.45,
                               delay, rng.uniform(-1.6, 1.6)))
        self.arrived = max(p[7] for p in self.parts) + 0.75
        self.embers = [(rng.uniform(0, columns), rng.uniform(0, self.h), rng.uniform(3, 11), rng.uniform(0, 6.3),
                        rng.uniform(0.15, 0.55)) for _ in range(columns // 2)]

    def add(self, px, x, y, colour, amount):
        xi, yi = int(round(x)), int(round(y))
        if 0 <= xi < self.w and 0 <= yi < self.h and amount > 0:
            i = yi * self.w + xi
            px[i] = mix(px[i], colour, clamp(amount))

    def frame(self, t):
        w, h = self.w, self.h
        # a warm light that breathes behind the chevrons
        warmth = clamp(t / 1.5) * (0.10 + 0.02 * math.sin(t * 3))
        px = []
        for y in range(h):
            for x in range(w):
                d = math.hypot((x - self.cx) / (w * 0.42), (y - self.cy) / (h * 0.75))
                px.append(mix(INK, CORAL, warmth * max(0.0, 1 - d) ** 2))

        fade = clamp(t / 0.5) * clamp((LENGTH - 0.3 - t) / 1.0)
        for x, y, speed, phase, strength in self.embers:
            ex = x + 2.0 * math.sin(t * 1.7 + phase)
            ey = (y - speed * t) % h
            twinkle = strength * fade * (0.65 + 0.35 * math.sin(t * 6 + phase))
            self.add(px, ex, ey, CORAL, twinkle)
            self.add(px, ex, ey + 1, CORAL, twinkle * 0.35)

        # the chevrons lunge forward once the name has landed
        since = t - self.arrived
        lunge = 4.0 * math.sin(math.pi * clamp(since / 0.5)) if 0 < since < 0.5 else 0.0
        flash = max(0.0, 1 - abs(since - 0.08) / 0.22)
        sweep = (since - 0.55) / 0.85

        for tx, ty, cover, colour, chevron, sx, sy, delay, swirl in self.parts:
            p = (t - delay) / 0.75
            if p <= 0:
                continue
            if p < 1:
                e = ease(p)
                for k, trail in ((0.0, 1.0), (0.05, 0.45), (0.10, 0.2)):
                    q = ease(p - k)
                    bend = math.sin(math.pi * q) * swirl * 5
                    x = sx + (tx - sx) * q + bend
                    y = sy + (ty - sy) * q - bend * 0.35
                    self.add(px, x, y, mix(CORAL, colour, e ** 3), (0.35 + 0.65 * cover * e) * trail)
                continue
            x = tx + (lunge if chevron else 0.0)
            c = mix(colour, (255, 255, 255), flash * 0.75)
            if 0 <= sweep <= 1:
                lean = (tx - self.ox + (ty - self.oy) * 1.4) / (self.logo_w + self.logo_h * 1.4)
                glint = max(0.0, 1 - abs(lean - sweep) / 0.07)
                c = mix(c, (255, 244, 214) if colour[1] > 180 else (255, 196, 150), glint)
            self.add(px, x, ty, c, cover)
            if chevron and lunge > 0.6:
                self.add(px, x - lunge - 1, ty, CORAL, cover * 0.3)

        if 0 < since < 0.9:
            radius = since / 0.9 * w * 0.95
            for i in range(720):
                a = i * math.pi / 360
                self.add(px, self.cx + math.cos(a) * radius, self.cy + math.sin(a) * radius * 0.5, CORAL,
                         0.55 * (1 - since / 0.9))

        grown = ease((since - 0.35) / 0.8)
        half = grown * self.logo_w / 2
        for x in range(w):
            d = abs(x - (w - 1) / 2)
            if d <= half:
                glow = 1 - d / (self.logo_w / 2 + 1)
                self.add(px, x, self.rule_y, mix(CORAL, (255, 214, 190), max(0.0, glow - 0.75) * 4), 0.15 + 0.85 * glow)

        text = {}
        typed = int(clamp((since - 0.65) / 1.15) * len(self.tagline))
        if typed:
            left = (w - len(self.tagline)) // 2
            for i, ch in enumerate(self.tagline[:typed]):
                hot = clamp((typed - i) / 8)
                text[(self.tag_row, left + i)] = (ch, mix(CORAL, MUTED, hot) if typed < len(self.tagline) else MUTED)
            if typed < len(self.tagline):
                text[(self.tag_row, left + typed)] = ("\u258c", CORAL)
        shown = clamp((since - 1.8) / 0.6)
        if shown:
            left = (w - len(self.subtitle)) // 2
            for i, ch in enumerate(self.subtitle):
                text[(self.sub_row, left + i)] = (ch, mix(INK, CORAL, shown))
        return px, text

    def paint(self, t):
        px, text = self.frame(t)
        w = self.w
        lines = []
        for row in range(self.rows):
            out, fg, bg = ["  "], None, None
            for x in range(w):
                top = tuple(int(v) for v in px[row * 2 * w + x])
                if (row, x) in text:
                    ch, ink = text[(row, x)]
                    f, b = tuple(int(v) for v in ink), top
                else:
                    low = tuple(int(v) for v in px[(row * 2 + 1) * w + x])
                    ch, f, b = (" ", fg, top) if low == top else ("\u2580", top, low)
                if b != bg:
                    out.append("\033[48;2;%d;%d;%dm" % b)
                    bg = b
                if f != fg and f is not None:
                    out.append("\033[38;2;%d;%d;%dm" % f)
                    fg = f
                out.append(ch)
            out.append("\033[0m")
            lines.append("".join(out))
        return "\n".join(lines) + "\n"


def play(film):
    out = sys.stdout
    restore = None
    try:
        import select
        import termios
        import tty
        fd = sys.stdin.fileno()
        saved = termios.tcgetattr(fd)
        tty.setcbreak(fd)
        restore = lambda: termios.tcsetattr(fd, termios.TCSAFLUSH, saved)

        def pressed():
            return bool(select.select([fd], [], [], 0)[0])
    except Exception:
        def pressed():
            return False

    drawn = False

    def show(t):
        nonlocal drawn
        picture = film.paint(t)
        out.write(("\033[%dA\r" % film.rows if drawn else "") + picture)
        out.flush()
        drawn = True

    try:
        out.write("\033[?25l")
        start = time.monotonic()
        while True:
            t = time.monotonic() - start
            if t >= LENGTH or pressed():
                break
            show(t)
            time.sleep(max(0.0, 1 / FPS - (time.monotonic() - start - t)))
        show(LENGTH)
    finally:
        out.write("\033[0m\033[?25h")
        out.flush()
        if restore:
            restore()


def main():
    args = argparse.ArgumentParser(description="Play the Brightforth opening sequence.")
    args.add_argument("--tagline", default="Your future doesn't have to look like your past.")
    args.add_argument("--subtitle", default="Flutter app")
    opts = args.parse_args()
    size = shutil.get_terminal_size((80, 24))
    columns = min(size.columns - 4, 114)
    if not sys.stdout.isatty() or os.environ.get("NO_COLOR") or columns < 64:
        return 3
    film = Film(columns, opts.tagline, opts.subtitle)
    if film.rows >= size.lines:
        return 3
    try:
        play(film)
    except KeyboardInterrupt:
        return 130
    return 0


if __name__ == "__main__":
    sys.exit(main())
