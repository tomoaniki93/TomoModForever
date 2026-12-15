"""Usage: python3 Tools/gen_grimoire_textures.py Assets/Textures/Grimoire [logs]  (needs numpy, pillow, cairocffi)"""
"""Generates the TMF 2.1.0 Grimoire / Campfire textures (RLE TGA)."""
import sys, math, os, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, cairocffi as cairo
from PIL import Image
import tga_rle as tga

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(2110)

GOLD = (0.902, 0.776, 0.475)
GOLD_D = (0.788, 0.635, 0.322)
BRONZE = (0.545, 0.420, 0.247)
DARK = (0.09, 0.07, 0.05)


def surf(w, h):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h)
    return s, cairo.Context(s)


def to_img(s):
    w, h = s.get_width(), s.get_height()
    a = np.frombuffer(s.get_data(), np.uint8).reshape(h, s.get_stride() // 4, 4)[:, :w]
    b, g, r, al = [a[:, :, i].astype(np.float32) for i in range(4)]
    with np.errstate(divide='ignore', invalid='ignore'):
        f = np.where(al > 0, 255.0 / al, 0)
    rgb = np.stack([r * f, g * f, b * f], -1).clip(0, 255)
    out = np.dstack([rgb, al]).astype(np.uint8)
    return Image.fromarray(out, 'RGBA')


def save(img, name):
    tga.save_rle(img, os.path.join(OUT, name))


def tile_noise(n, scale, seed):
    r = np.random.default_rng(seed).standard_normal((n, n))
    F = np.fft.fft2(r)
    fx = np.fft.fftfreq(n)[:, None]; fy = np.fft.fftfreq(n)[None, :]
    k = np.exp(-((fx ** 2 + fy ** 2) * (n / scale) ** 2))
    v = np.real(np.fft.ifft2(F * k))
    v = (v - v.mean()) / (v.std() + 1e-6)
    return v


# 1. leather: dark warm grain, tileable (spine / rail)
def leather():
    n = 256
    v = 0.55 * tile_noise(n, 40, 1) + 0.35 * tile_noise(n, 9, 2) + 0.25 * tile_noise(n, 3, 3)
    cr = np.abs(tile_noise(n, 14, 4))  # crease network
    v = v - 0.6 * np.exp(-cr * 3.0)
    v = (v - v.min()) / (v.max() - v.min())
    base = np.array([0.105, 0.078, 0.055]); hi = np.array([0.185, 0.140, 0.095])
    rgb = base[None, None] + (hi - base)[None, None] * v[..., None]
    img = (rgb * 255).clip(0, 255).astype(np.uint8)
    save(Image.fromarray(img, 'RGB'), 'leather.tga')


# 2. page: very dark warm parchment, faint fibres, tileable
def page():
    n = 256
    v = 0.6 * tile_noise(n, 60, 11) + 0.3 * tile_noise(n, 12, 12) + 0.12 * tile_noise(n, 2, 13)
    v = (v - v.min()) / (v.max() - v.min())
    base = np.array([0.060, 0.052, 0.044]); hi = np.array([0.098, 0.084, 0.066])
    rgb = base[None, None] + (hi - base)[None, None] * v[..., None]
    img = (rgb * 255).clip(0, 255).astype(np.uint8)
    save(Image.fromarray(img, 'RGB'), 'page.tga')


def gold_stroke(c, width, col=GOLD_D, alpha=1.0):
    c.set_source_rgba(*col, alpha); c.set_line_width(width); c.stroke()


# 3. corner filigree 64x64 (top-left; flipped by texcoords in game)
def corner():
    s, c = surf(64, 64)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    # outer L
    c.move_to(3, 62); c.line_to(3, 3); c.line_to(62, 3); gold_stroke(c, 2.0)
    c.move_to(8, 62); c.line_to(8, 8); c.line_to(62, 8); gold_stroke(c, 1.0, BRONZE)
    # scroll curls
    for (cx, cy, r, a0, a1) in [(20, 20, 9, math.pi, 2.6 * math.pi), (34, 14, 5, math.pi, 2.4 * math.pi), (14, 34, 5, 0.5 * math.pi, 1.9 * math.pi)]:
        c.arc(cx, cy, r, a0, a1); gold_stroke(c, 1.6)
    c.move_to(20, 11); c.curve_to(30, 11, 40, 6, 52, 8); gold_stroke(c, 1.2, GOLD)
    c.move_to(11, 20); c.curve_to(11, 30, 6, 40, 8, 52); gold_stroke(c, 1.2, GOLD)
    # gem
    c.move_to(20, 15); c.line_to(25, 20); c.line_to(20, 25); c.line_to(15, 20); c.close_path()
    c.set_source_rgba(*GOLD, 1); c.fill()
    save(to_img(s), 'corner.tga')


# 4. ribbon bookmark 32x128 (white, vertex-tinted)
def ribbon():
    s, c = surf(32, 128)
    c.move_to(2, 0); c.line_to(30, 0); c.line_to(30, 126); c.line_to(16, 112); c.line_to(2, 126); c.close_path()
    g = cairo.LinearGradient(2, 0, 30, 0)
    g.add_color_stop_rgba(0, 0.62, 0.62, 0.62, 1); g.add_color_stop_rgba(0.35, 1, 1, 1, 1)
    g.add_color_stop_rgba(0.7, 0.86, 0.86, 0.86, 1); g.add_color_stop_rgba(1, 0.55, 0.55, 0.55, 1)
    c.set_source(g); c.fill_preserve()
    c.set_source_rgba(0, 0, 0, 0.35); c.set_line_width(1); c.stroke()
    # stitches
    c.set_dash([3, 3]); c.move_to(6, 2); c.line_to(6, 118); c.move_to(26, 2); c.line_to(26, 118)
    c.set_source_rgba(0, 0, 0, 0.22); c.set_line_width(1); c.stroke()
    save(to_img(s), 'ribbon.tga')


def radial(name, size, inner=0.0, power=2.0):
    y, x = np.mgrid[0:size, 0:size]
    r = np.hypot(x - (size - 1) / 2, y - (size - 1) / 2) / (size / 2)
    a = np.clip(1 - (np.clip(r - inner, 0, None) / (1 - inner)), 0, 1) ** power
    img = np.dstack([np.full((size, size, 3), 255), (a * 255)]).astype(np.uint8)
    save(Image.fromarray(img, 'RGBA'), name)


# 5. seal: socket ring + lit rune
def seal_ring():
    s, c = surf(64, 64)
    c.arc(32, 32, 27, 0, 2 * math.pi)
    g = cairo.RadialGradient(32, 26, 4, 32, 32, 28)
    g.add_color_stop_rgba(0, 0.16, 0.13, 0.10, 1); g.add_color_stop_rgba(1, 0.06, 0.05, 0.04, 1)
    c.set_source(g); c.fill()
    c.arc(32, 32, 27, 0, 2 * math.pi); gold_stroke(c, 2.5, BRONZE)
    c.arc(32, 32, 23, 0, 2 * math.pi); gold_stroke(c, 1.0, (0.30, 0.24, 0.16))
    for i in range(8):
        a = i * math.pi / 4
        c.move_to(32 + 24.5 * math.cos(a), 32 + 24.5 * math.sin(a)); c.line_to(32 + 29 * math.cos(a), 32 + 29 * math.sin(a))
        gold_stroke(c, 1.3, BRONZE)
    save(to_img(s), 'seal_ring.tga')


def rune(c, cx, cy, r, col, lw):
    # TMF rune: a diamond inside, a vertical stave crossing, two arms
    c.move_to(cx, cy - r); c.line_to(cx + r * 0.62, cy); c.line_to(cx, cy + r); c.line_to(cx - r * 0.62, cy); c.close_path()
    gold_stroke(c, lw, col)
    c.move_to(cx, cy - r * 1.25); c.line_to(cx, cy + r * 1.25); gold_stroke(c, lw, col)
    c.move_to(cx - r * 0.95, cy - r * 0.45); c.line_to(cx + r * 0.95, cy - r * 0.45); gold_stroke(c, lw * 0.8, col)


def seal_rune():
    s, c = surf(64, 64)
    c.set_line_cap(cairo.LINE_CAP_ROUND); c.set_line_join(cairo.LINE_JOIN_ROUND)
    rune(c, 32, 32, 13, (1, 1, 1), 3.2)
    save(to_img(s), 'seal_rune.tga')


# 6. icon socket ring (round frame around circular icons)
def socket():
    s, c = surf(64, 64)
    c.set_fill_rule(cairo.FILL_RULE_EVEN_ODD)
    c.arc(32, 32, 31, 0, 2 * math.pi); c.arc(32, 32, 25, 0, 2 * math.pi)
    g = cairo.LinearGradient(0, 0, 0, 64)
    g.add_color_stop_rgba(0, *GOLD, 1); g.add_color_stop_rgba(0.5, *GOLD_D, 1); g.add_color_stop_rgba(1, *BRONZE, 1)
    c.set_source(g); c.fill()
    c.set_fill_rule(cairo.FILL_RULE_WINDING)
    c.arc(32, 32, 25, 0, 2 * math.pi); c.set_source_rgba(0, 0, 0, 0.9); c.set_line_width(1.2); c.stroke()
    c.arc(32, 32, 31, 0, 2 * math.pi); c.set_source_rgba(0.15, 0.10, 0.05, 1); c.set_line_width(1); c.stroke()
    # inner shadow
    g2 = cairo.RadialGradient(32, 32, 18, 32, 32, 25)
    g2.add_color_stop_rgba(0, 0, 0, 0, 0); g2.add_color_stop_rgba(1, 0, 0, 0, 0.55)
    c.arc(32, 32, 25, 0, 2 * math.pi); c.set_source(g2); c.fill()
    save(to_img(s), 'socket.tga')


# 7. divider 256x16 with centre diamond
def divider():
    s, c = surf(256, 16)
    g = cairo.LinearGradient(0, 0, 256, 0)
    g.add_color_stop_rgba(0, *GOLD_D, 0); g.add_color_stop_rgba(0.42, *GOLD_D, 1)
    g.add_color_stop_rgba(0.58, *GOLD_D, 1); g.add_color_stop_rgba(1, *GOLD_D, 0)
    c.set_source(g); c.rectangle(0, 7.5, 256, 1); c.fill()
    c.move_to(128, 2); c.line_to(134, 8); c.line_to(128, 14); c.line_to(122, 8); c.close_path()
    c.set_source_rgba(*GOLD, 1); c.fill()
    for dx in (-14, 14):
        c.arc(128 + dx, 8, 1.8, 0, 2 * math.pi); c.set_source_rgba(*GOLD_D, 1); c.fill()
    save(to_img(s), 'divider.tga')


# 8. bracket for on-screen highlight 32x32 (top-left L)
def bracket():
    s, c = surf(32, 32)
    c.set_line_cap(cairo.LINE_CAP_SQUARE)
    c.move_to(2, 28); c.line_to(2, 2); c.line_to(28, 2); gold_stroke(c, 3, (1, 1, 1))
    c.move_to(7, 16); c.line_to(7, 7); c.line_to(16, 7); gold_stroke(c, 1.2, (1, 1, 1), 0.7)
    save(to_img(s), 'bracket.tga')


# 9. edge strips (tileable)
def edges():
    s, c = surf(64, 8)
    c.set_source_rgba(*GOLD_D, 1); c.rectangle(0, 1, 64, 1.5); c.fill()
    c.set_source_rgba(*BRONZE, 1); c.rectangle(0, 5, 64, 1); c.fill()
    im = to_img(s); save(im, 'edge_h.tga'); save(im.rotate(90, expand=True), 'edge_v.tga')


# 10. emblems 128x128 for the three paths (white line art, tinted)
def emblem_book():
    s, c = surf(128, 128); c.set_line_join(cairo.LINE_JOIN_ROUND); c.set_line_cap(cairo.LINE_CAP_ROUND)
    W = (1, 1, 1)
    # open book
    c.move_to(64, 40); c.curve_to(48, 30, 28, 30, 16, 36); c.line_to(16, 96); c.curve_to(28, 90, 48, 90, 64, 100); c.close_path()
    gold_stroke(c, 4, W)
    c.move_to(64, 40); c.curve_to(80, 30, 100, 30, 112, 36); c.line_to(112, 96); c.curve_to(100, 90, 80, 90, 64, 100); c.close_path()
    gold_stroke(c, 4, W)
    for i in range(4):
        y = 48 + i * 10
        c.move_to(24, y - 2); c.curve_to(36, y - 6, 48, y - 6, 56, y); gold_stroke(c, 2, W, 0.6)
        c.move_to(104, y - 2); c.curve_to(92, y - 6, 80, y - 6, 72, y); gold_stroke(c, 2, W, 0.6)
    # crown of rays
    for i in range(5):
        a = math.pi * (1.15 + 0.175 * i)
        c.move_to(64 + 20 * math.cos(a), 30 + 20 * math.sin(a)); c.line_to(64 + 30 * math.cos(a), 30 + 30 * math.sin(a))
        gold_stroke(c, 3, W)
    save(to_img(s), 'emblem_full.tga')


def emblem_compass():
    s, c = surf(128, 128); c.set_line_join(cairo.LINE_JOIN_ROUND); c.set_line_cap(cairo.LINE_CAP_ROUND)
    W = (1, 1, 1)
    c.arc(64, 64, 44, 0, 2 * math.pi); gold_stroke(c, 4, W)
    c.arc(64, 64, 36, 0, 2 * math.pi); gold_stroke(c, 1.5, W, 0.6)
    for i in range(16):
        a = i * math.pi / 8; L = 8 if i % 4 == 0 else 4
        c.move_to(64 + 44 * math.cos(a), 64 + 44 * math.sin(a)); c.line_to(64 + (44 - L) * math.cos(a), 64 + (44 - L) * math.sin(a))
        gold_stroke(c, 2, W)
    c.move_to(64, 26); c.line_to(73, 64); c.line_to(64, 102); c.line_to(55, 64); c.close_path(); gold_stroke(c, 3, W)
    c.move_to(64, 26); c.line_to(73, 64); c.line_to(55, 64); c.close_path(); c.set_source_rgba(1, 1, 1, 1); c.fill()
    c.arc(64, 64, 4, 0, 2 * math.pi); c.set_source_rgba(1, 1, 1, 1); c.fill()
    save(to_img(s), 'emblem_discover.tga')


def emblem_scroll():
    s, c = surf(128, 128); c.set_line_join(cairo.LINE_JOIN_ROUND); c.set_line_cap(cairo.LINE_CAP_ROUND)
    W = (1, 1, 1)
    c.move_to(34, 22); c.line_to(94, 22); c.curve_to(102, 22, 102, 34, 94, 34); c.line_to(94, 100)
    c.curve_to(94, 108, 86, 108, 86, 100); c.line_to(86, 98); c.line_to(30, 98); c.curve_to(22, 98, 22, 110, 30, 110)
    c.line_to(86, 110)
    gold_stroke(c, 4, W)
    c.move_to(34, 22); c.curve_to(26, 22, 26, 34, 34, 34); c.line_to(34, 98); gold_stroke(c, 4, W)
    for i in range(4):
        y = 46 + i * 14
        c.move_to(42, y); c.line_to(48, y + 5); c.line_to(56, y - 5); gold_stroke(c, 3, W)
        c.move_to(62, y); c.line_to(82, y); gold_stroke(c, 2.5, W, 0.65)
    save(to_img(s), 'emblem_custom.tga')


# 11. campfire night scene 512x256 (opaque)
def camp_scene():
    W_, H_ = 512, 256
    s, c = surf(W_, H_)
    g = cairo.LinearGradient(0, 0, 0, H_)
    g.add_color_stop_rgb(0, 0.035, 0.040, 0.075); g.add_color_stop_rgb(0.55, 0.075, 0.062, 0.085)
    g.add_color_stop_rgb(0.85, 0.16, 0.085, 0.045); g.add_color_stop_rgb(1, 0.10, 0.055, 0.03)
    c.set_source(g); c.paint()
    r = random.Random(7)
    for _ in range(140):
        x, y = r.uniform(0, W_), r.uniform(0, H_ * 0.55); rad = r.choice([0.6, 0.6, 0.8, 1.1])
        c.arc(x, y, rad, 0, 2 * math.pi); c.set_source_rgba(1, 0.96, 0.86, r.uniform(0.25, 0.9)); c.fill()
    # moon
    c.arc(410, 46, 16, 0, 2 * math.pi); c.set_source_rgba(0.95, 0.90, 0.78, 0.9); c.fill()
    c.arc(416, 42, 15, 0, 2 * math.pi); c.set_source_rgb(0.04, 0.045, 0.08); c.fill()

    def hills(base, amp, col, seed, step=16):
        rr = random.Random(seed)
        c.move_to(0, H_)
        pts = [(x, base - rr.uniform(0, amp)) for x in range(0, W_ + step, step)]
        c.line_to(*pts[0])
        for i in range(1, len(pts)):
            x0, y0 = pts[i - 1]; x1, y1 = pts[i]
            c.curve_to(x0 + step / 2, y0, x1 - step / 2, y1, x1, y1)
        c.line_to(W_, H_); c.close_path(); c.set_source_rgb(*col); c.fill()

    hills(170, 40, (0.055, 0.05, 0.07), 3, 48)
    # pines
    rr = random.Random(9)
    for i in range(26):
        x = rr.uniform(0, W_); h = rr.uniform(30, 70); b = rr.uniform(185, 205)
        c.move_to(x, b - h)
        for k in range(4):
            yy = b - h + (k + 1) * h / 4; ww = (k + 1) * h / 9
            c.line_to(x + ww, yy); c.line_to(x + ww * 0.4, yy)
        for k in reversed(range(4)):
            yy = b - h + (k + 1) * h / 4; ww = (k + 1) * h / 9
            c.line_to(x - ww * 0.4, yy); c.line_to(x - ww, yy)
        c.close_path(); c.set_source_rgb(0.03, 0.03, 0.04); c.fill()
    hills(222, 14, (0.03, 0.025, 0.025), 5, 32)
    # warm glow at the bottom centre (where the fire sits)
    rg = cairo.RadialGradient(256, 250, 10, 256, 250, 190)
    rg.add_color_stop_rgba(0, 1.0, 0.55, 0.18, 0.55); rg.add_color_stop_rgba(1, 1.0, 0.45, 0.1, 0)
    c.set_source(rg); c.paint()
    im = to_img(s).convert('RGB')
    save(im, 'camp_scene.tga')


# 12. logs under the fire 128x64: two crossed logs with bark, cut ends
# and a bed of glowing embers (no stones: they read as grey blobs in game)
def logs():
    s, c = surf(128, 64)
    # ember bed
    eg = cairo.RadialGradient(64, 50, 2, 64, 50, 40)
    eg.add_color_stop_rgba(0, 1.0, 0.55, 0.15, 0.95); eg.add_color_stop_rgba(0.5, 0.75, 0.22, 0.05, 0.6)
    eg.add_color_stop_rgba(1, 0.3, 0.08, 0.02, 0)
    c.save(); c.scale(1, 0.35); c.arc(64, 50 / 0.35, 40, 0, 2 * math.pi); c.restore()
    c.set_source(eg); c.fill()
    c.set_line_cap(cairo.LINE_CAP_BUTT)
    for (x0, y0, x1, y1) in [(12, 52, 110, 36), (18, 36, 116, 52)]:
        c.move_to(x0, y0); c.line_to(x1, y1)
        c.set_source_rgb(0.16, 0.09, 0.05); c.set_line_width(12); c.stroke()
        c.move_to(x0, y0 - 2); c.line_to(x1, y1 - 2)
        c.set_source_rgba(0.42, 0.27, 0.15, 1); c.set_line_width(5); c.stroke()
        # glowing underside
        c.move_to(x0 + 20, y0 + 3 + (y1 - y0) * 0.2); c.line_to(x1 - 20, y1 + 3 - (y1 - y0) * 0.2)
        c.set_source_rgba(1, 0.45, 0.1, 0.55); c.set_line_width(2); c.stroke()
        for (x, y) in [(x0, y0), (x1, y1)]:
            c.arc(x, y, 6, 0, 2 * math.pi); c.set_source_rgb(0.55, 0.38, 0.22); c.fill()
            c.arc(x, y, 3.2, 0, 2 * math.pi); c.set_source_rgba(0.35, 0.22, 0.12, 1); c.set_line_width(1); c.stroke()
    save(to_img(s), 'logs.tga')


import sys as _s
if len(_s.argv) > 2 and _s.argv[2] == 'logs':
    logs()
else:
    leather(); page(); corner(); ribbon(); seal_ring(); seal_rune(); socket(); divider(); bracket(); edges()
    radial('glow.tga', 128, 0.0, 2.2)
    emblem_book(); emblem_compass(); emblem_scroll(); camp_scene(); logs()
print('ok', sorted(os.listdir(OUT)))
