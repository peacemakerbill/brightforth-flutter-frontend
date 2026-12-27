#!/usr/bin/env python3
"""The BrightSist opening sequence for the launcher. Plain Python 3, nothing to install.

The logo pixels below come from web/brightsist-logo.png. Exit code 3 means this terminal cannot show it,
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

LOGO_W, LOGO_H = 538, 104
LOGO = zlib.decompress(base64.b64decode(
    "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"
    "UPnBIB0LuAoxVq9E6X/g+ArQ"))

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


def shapes():
    """Every block shape a cell can be drawn with, on an 8 by 8 grid: (character, covered squares)."""
    def box(x0, x1, y0, y1):
        return [y * 8 + x for y in range(y0, y1) for x in range(x0, x1)]

    out = [("\u2588", box(0, 8, 0, 8))]
    for n in range(1, 8):
        out.append((chr(0x2580 + n), box(0, 8, 8 - n, 8)))
        out.append((chr(0x2590 - n), box(0, n, 0, 8)))
    quarters = [box(0, 4, 0, 4), box(4, 8, 0, 4), box(0, 4, 4, 8), box(4, 8, 4, 8)]
    for ch, bits in zip("\u2598\u259d\u2596\u2597\u2580\u258c\u2590\u259e\u259a\u259b\u259c\u2599\u259f",
                        (1, 2, 4, 8, 3, 5, 10, 6, 9, 7, 11, 13, 14)):
        out.append((ch, [i for k in range(4) if bits >> k & 1 for i in quarters[k]]))
    return out


def crisp(logo_w, ox, oy):
    """The settled logo cell by cell, each with the block shape that follows its edge most closely."""
    scale = LOGO_W / logo_w

    def sample(x, y):
        x0, y0 = int(math.floor(x)), int(math.floor(y))
        fx, fy = x - x0, y - y0
        total = coral = 0.0
        for dx, dy, k in ((0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)):
            if 0 <= x0 + dx < LOGO_W and 0 <= y0 + dy < LOGO_H:
                v = LOGO[(y0 + dy) * LOGO_W + x0 + dx]
                total += k * (v & 127)
                coral += k * (v & 127) if v & 128 else 0
        return total / 127, coral / 127

    every = shapes()
    cells = []
    for row in range(oy // 2, oy // 2 + int(math.ceil(LOGO_H / scale / 2)) + 1):
        for col in range(ox, ox + logo_w):
            cover, coral = [], 0.0
            for j in range(8):
                y = (row * 2 - oy + (j + 0.5) / 4) * scale - 0.5
                for i in range(8):
                    a, c = sample((col - ox + (i + 0.5) / 8) * scale - 0.5, y)
                    cover.append(a)
                    coral += c
            total = sum(cover)
            if total < 2.5:
                continue
            get = cover.__getitem__
            best = max(every, key=lambda s: sum(map(get, s[1])) ** 2 / len(s[1]))
            level = clamp(sum(map(get, best[1])) / len(best[1]) * 1.08)
            cells.append((row, col, best[0], level, mix(WHITE, CORAL, coral / total)))
    return cells


class Film:
    def __init__(self, columns, tagline, subtitle):
        self.w = columns
        logo_w = min(columns - 6, 108)
        self.logo, logo_h = shrink(logo_w)
        self.ox = (columns - logo_w) // 2
        self.oy = 4
        self.sharp = crisp(logo_w, self.ox, self.oy)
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

        settled = since >= 0.5
        for tx, ty, cover, colour, chevron, sx, sy, delay, swirl in () if settled else self.parts:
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
        if settled:
            for row, col, ch, level, colour in self.sharp:
                ink = colour
                if 0 <= sweep <= 1:
                    lean = (col - self.ox + (row * 2 - self.oy) * 1.4) / (self.logo_w + self.logo_h * 1.4)
                    glint = max(0.0, 1 - abs(lean - sweep) / 0.07)
                    ink = mix(ink, (255, 244, 214) if colour[1] > 180 else (255, 196, 150), glint)
                text[(row, col)] = (ch, mix(px[row * 2 * w + col], ink, level))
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
    args = argparse.ArgumentParser(description="Play the BrightSist opening sequence.")
    args.add_argument("--tagline", default="Your future doesn't have to look like your past.")
    args.add_argument("--subtitle", default="Flutter app")
    args.add_argument("--still", action="store_true", help="draw the last frame only")
    opts = args.parse_args()
    size = shutil.get_terminal_size((80, 24))
    columns = min(size.columns - 4, 114)
    if not sys.stdout.isatty() or os.environ.get("NO_COLOR") or columns < 64:
        return 3
    film = Film(columns, opts.tagline, opts.subtitle)
    if film.rows >= size.lines:
        return 3
    try:
        if opts.still:
            sys.stdout.write(film.paint(LENGTH))
        else:
            play(film)
    except KeyboardInterrupt:
        return 130
    return 0


if __name__ == "__main__":
    sys.exit(main())
