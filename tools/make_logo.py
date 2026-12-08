"""Eagle Eye Range logo (400x400 PNG, framed) and in-game icon (64x64 TGA, frameless). Original artwork:
an eagle's eye inside the red range ring the addon draws on the world map, on Beast Trainer's forest green.
    python make_vr.py <pylibs> <out dir>"""
import math, os, sys
sys.path.insert(0, sys.argv[1])
from PIL import Image, ImageDraw, ImageFilter, ImageChops

OUT = sys.argv[2]


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def radial(size, inner, outer, cx=0.5, cy=0.45, power=1.4):
    small = 160
    img = Image.new("RGB", (small, small))
    px = img.load()
    for y in range(small):
        for x in range(small):
            d = math.hypot(x / small - cx, y / small - cy) / 0.75
            px[x, y] = lerp(inner, outer, min(1, d) ** power)
    return img.resize((size, size), Image.BICUBIC)


def gradient(W, top, bottom, horizontal=False):
    g = Image.new("RGB", (1, 256))
    for y in range(256):
        g.putpixel((0, y), lerp(top, bottom, y / 255))
    g = g.resize((W, W))
    return g.rotate(90) if horizontal else g


def shaded(W, S, mask, top, bottom, outline, width, shadow=True, highlight=0.45):
    layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    if shadow:
        sh = ImageChops.offset(mask.filter(ImageFilter.GaussianBlur(8 * S)), 0, max(1, int(6 * S))).point(lambda v: v * 0.7)
        layer.paste((0, 0, 0, 255), (0, 0), sh)
    if width:
        layer.paste(outline + (255,), (0, 0), mask.filter(ImageFilter.MaxFilter(int(width) * 2 + 1)))
    layer.paste(gradient(W, top, bottom), (0, 0), mask)
    if highlight:
        hi = ImageChops.subtract(mask, ImageChops.offset(mask, 0, max(1, int(5 * S)))).filter(ImageFilter.GaussianBlur(1.5 * S))
        layer.paste((255, 250, 225, 255), (0, 0), hi.point(lambda v: v * highlight))
    return layer


def emblem(size, framed):
    """Draws in a 400-unit space scaled to size*4, then downsamples."""
    S = size * 4 / 400
    W = int(400 * S)
    u = lambda v: int(v * S)
    canvas = radial(W, (44, 92, 60), (7, 20, 13)).convert("RGBA")

    if framed:
        tex = Image.new("L", (W, W), 0)
        td = ImageDraw.Draw(tex)
        for i in range(-W, W, u(22)):
            td.line([(i, 0), (i + W, W)], fill=14, width=max(1, u(3)))
        canvas = Image.composite(Image.new("RGBA", (W, W), (255, 255, 255, 255)), canvas, tex.filter(ImageFilter.GaussianBlur(S)))
        frame = Image.new("L", (W, W), 0)
        fd = ImageDraw.Draw(frame)
        fd.rounded_rectangle([u(10), u(10), W - u(10), W - u(10)], radius=u(56), fill=255)
        fd.rounded_rectangle([u(25), u(25), W - u(25), W - u(25)], radius=u(44), fill=0)
        canvas.alpha_composite(shaded(W, S, frame, (250, 214, 120), (150, 96, 30), (58, 34, 8), u(3), shadow=False))
        inner = Image.new("L", (W, W), 0)
        ImageDraw.Draw(inner).rounded_rectangle([u(34), u(34), W - u(34), W - u(34)], radius=u(38), outline=255, width=max(1, u(2)))
        canvas.paste((214, 170, 80, 255), (0, 0), inner.point(lambda v: v * 0.6))
        k = 1.0       # scroll scale inside the frame
        ox, oy = 0, 0
    else:
        k = 1.1       # fill the icon
        ox, oy = 0, -5
    P = lambda x, y: (u(200 + (x - 200) * k + ox), u(200 + (y - 200) * k + oy))

    # --- red range ring (the add-on's map ring), drawn as dashes ----------------------------------
    ring = Image.new("L", (W, W), 0)
    rd = ImageDraw.Draw(ring)
    R = 150 * k
    c0, d0 = P(200 - R, 205 - R); c1, d1 = P(200 + R, 205 + R)
    for i in range(36):
        a0 = i * 10
        rd.arc([c0, d0, c1, d1], a0, a0 + 6.5, fill=255, width=max(2, u(9 * k)))
    canvas.alpha_composite(shaded(W, S, ring, (255, 96, 80), (200, 40, 32), (60, 10, 8), u(2.5 * k), shadow=True, highlight=0))

    # --- the eye: an almond (two circles' overlap), amber iris, dark pupil ------------------------
    def circle(cx, cy, r):
        m = Image.new("L", (W, W), 0)
        a0, b0 = P(cx - r, cy - r); a1, b1 = P(cx + r, cy + r)
        ImageDraw.Draw(m).ellipse([a0, b0, a1, b1], fill=255)
        return m
    almond = ImageChops.multiply(circle(200, 300, 150), circle(200, 110, 150))
    canvas.alpha_composite(shaded(W, S, almond, (255, 246, 224), (222, 206, 170), (40, 26, 10), u(6 * k), highlight=0))
    iris = ImageChops.multiply(circle(200, 205, 58), almond)
    canvas.alpha_composite(shaded(W, S, iris, (255, 212, 80), (196, 118, 20), (90, 50, 8), u(2 * k), shadow=False, highlight=0))
    pupil = Image.new("L", (W, W), 0)
    a0, b0 = P(176, 181); a1, b1 = P(224, 229)  # round pupil (an eagle's)
    ImageDraw.Draw(pupil).ellipse([a0, b0, a1, b1], fill=255)
    canvas.paste((18, 12, 6, 255), (0, 0), pupil)
    glint = circle(222, 184, 11)
    canvas.paste((255, 255, 255, 255), (0, 0), glint.filter(ImageFilter.GaussianBlur(0.6 * S)))
    # eagle's brow: a gold wedge over the eye
    brow = Image.new("L", (W, W), 0)
    ImageDraw.Draw(brow).polygon([P(88, 150), P(208, 122), P(320, 156), P(300, 168), P(200, 146), P(98, 168)], fill=255)
    canvas.alpha_composite(shaded(W, S, brow, (250, 214, 120), (166, 108, 34), (58, 34, 8), u(3 * k), highlight=0.4))

    if framed:
        corner = Image.new("L", (W, W), 0)
        ImageDraw.Draw(corner).rounded_rectangle([0, 0, W, W], radius=u(64), fill=255)
        final = Image.new("RGBA", (W, W), (12, 26, 17, 255))
        final.paste(canvas, (0, 0), corner)
        canvas = final
    return canvas.resize((size, size), Image.LANCZOS)


logo = emblem(400, True).convert("RGB")
logo.save(os.path.join(OUT, "eer-logo.png"), "PNG", optimize=True)
logo.resize((64, 64), Image.LANCZOS).save(os.path.join(OUT, "eer-logo-64.png"))
icon = emblem(64, False)
icon.save(os.path.join(OUT, "eer-icon.tga"), "TGA", compression=None)
icon.save(os.path.join(OUT, "eer-icon-preview.png"))
icon.resize((18, 18), Image.LANCZOS).resize((72, 72), Image.NEAREST).save(os.path.join(OUT, "eer-icon-18px.png"))
print("saved")
