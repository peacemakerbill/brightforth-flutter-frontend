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

LOGO_W, LOGO_H = 604, 104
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
    args = argparse.ArgumentParser(description="Play the Brightforth opening sequence.")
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
