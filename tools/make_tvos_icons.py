"""The Apple TV icon and Top Shelf images, in epubunum's icon design.

The design is Epubunum's tools/make_icons.py (EpubReader's icon): a navy
ground, an open book in cream with lines of text, one word highlighted
amber, and an amber badge with a play sign, cut out by a navy ring. Here
it is split into tvOS's three parallax layers, which tvOS moves apart as
the icon takes the focus:
  Back    the navy ground (opaque, the whole rectangle - tvOS rounds it)
  Middle  the open book
  Front   the badge
The Top Shelf images (shown above the Home screen's top row when the app
is there) are the navy ground, the book and badge on the left, and the
name: "epubunum" in cream, "reader" in amber under it. The launch logo
(LaunchLogo, shown by LaunchScreen.storyboard on the navy while the app
starts) is the same without the ground.

Run from the repository root (Pillow):
  python3 tools/make_tvos_icons.py
It writes the PNGs into
ReaderTVOS/ReaderTVOS/Assets.xcassets/App Icon & Top Shelf Image.brandassets
and ReaderTVOS/ReaderTVOS/Assets.xcassets/LaunchLogo.imageset, and the
Contents.json of each image set that names them.

Drawn 4x larger and scaled down.
"""
import json
import os
from PIL import Image, ImageDraw, ImageFont

NAVY = (28, 52, 84, 255)
NAVY_TOP = (40, 70, 110, 255)
DARK = (12, 42, 87, 255)
CREAM = (251, 247, 239, 255)
CREAM2 = (236, 230, 218, 255)
GREY = (151, 151, 151, 255)
AMBER = (255, 190, 40, 255)
CLEAR = (0, 0, 0, 0)

SS = 4  # supersampling

ASSETS = os.path.join('ReaderTVOS', 'ReaderTVOS', 'Assets.xcassets')
BRAND = os.path.join(ASSETS, 'App Icon & Top Shelf Image.brandassets')

FONTS = ['/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
         '/System/Library/Fonts/Supplemental/Arial Bold.ttf',
         '/Library/Fonts/Arial Bold.ttf']

# where the art sits on the icon: a square this share of the height, centred
ART = 0.80


class Pen:
    """Draws in fractions of a square placed on a larger picture."""

    def __init__(self, im, left, top, side):
        self.d = ImageDraw.Draw(im)
        self.left = left
        self.top = top
        self.side = side

    def x(self, v):
        return round(self.left + v * self.side)

    def y(self, v):
        return round(self.top + v * self.side)

    def f(self, v):
        return round(v * self.side)

    def box(self, x0, y0, x1, y1):
        return [self.x(x0), self.y(y0), self.x(x1), self.y(y1)]

    def pts(self, pts):
        return [(self.x(a), self.y(b)) for a, b in pts]


def book(p):
    """The open book of EpubReader's icon: the left page's lines, the
    right page's with one word amber."""
    top, bottom = 0.16, 0.70
    p.d.polygon(p.pts([(0.12, top), (0.48, top + 0.03), (0.48, bottom + 0.03), (0.12, bottom)]), fill=CREAM)
    p.d.polygon(p.pts([(0.52, top + 0.03), (0.88, top), (0.88, bottom), (0.52, bottom + 0.03)]), fill=CREAM)
    p.d.polygon(p.pts([(0.48, top + 0.03), (0.52, top + 0.03), (0.52, bottom + 0.03), (0.48, bottom + 0.03)]),
                fill=CREAM2)
    for i in range(4):
        y = top + 0.08 + i * 0.10
        p.d.rectangle(p.box(0.18, y, 0.42, y + 0.035), fill=GREY)
    x0, x1 = 0.58, 0.82
    for i in range(3):
        y = top + 0.03 + 0.06 + i * 0.10
        if i == 1:
            p.d.rectangle(p.box(x0, y, x0 + 0.06, y + 0.035), fill=GREY)
            p.d.rounded_rectangle(p.box(x0 + 0.08, y - 0.01, x1, y + 0.045), radius=p.f(0.015), fill=AMBER)
        else:
            p.d.rectangle(p.box(x0, y, x1, y + 0.035), fill=GREY)


def badge(p):
    """The amber disc, its navy ring and the play sign."""
    cx, cy, r, ring = 0.72, 0.70, 0.20, 0.03
    p.d.ellipse(p.box(cx - r - ring, cy - r - ring, cx + r + ring, cy + r + ring), fill=NAVY)
    p.d.ellipse(p.box(cx - r, cy - r, cx + r, cy + r), fill=AMBER)
    t = r * 0.55
    p.d.polygon(p.pts([(cx - t * 0.55, cy - t), (cx - t * 0.55, cy + t), (cx + t * 0.95, cy)]), fill=DARK)


def ground(w, h):
    """The navy ground, a little lighter at the top."""
    im = Image.new('RGBA', (w, h), NAVY)
    d = ImageDraw.Draw(im)
    for row in range(h):
        k = row / max(h - 1, 1)
        c = tuple(round(NAVY_TOP[i] + (NAVY[i] - NAVY_TOP[i]) * k) for i in range(3)) + (255,)
        d.line([(0, row), (w, row)], fill=c)
    return im


def icon_layers(w, h):
    """The three layers of a w x h icon: back, middle, front."""
    W, H = w * SS, h * SS
    side = H * ART
    left = (W - side) / 2
    top = (H - side) / 2
    back = ground(W, H)
    middle = Image.new('RGBA', (W, H), CLEAR)
    book(Pen(middle, left, top, side))
    front = Image.new('RGBA', (W, H), CLEAR)
    badge(Pen(front, left, top, side))
    return [im.resize((w, h), Image.LANCZOS) for im in (back, middle, front)]


def top_shelf(w, h, clear=False):
    """A Top Shelf image: the ground, the art on the left, the name (with
    clear: no ground - the launch logo)."""
    W, H = w * SS, h * SS
    im = Image.new('RGBA', (W, H), CLEAR) if clear else ground(W, H)
    side = H * 0.78
    left = H * 0.20
    top = (H - side) / 2
    p = Pen(im, left, top, side)
    book(p)
    badge(p)
    font = next((f for f in FONTS if os.path.exists(f)), None)
    if font:
        d = ImageDraw.Draw(im)
        big = ImageFont.truetype(font, round(H * 0.22))
        small = ImageFont.truetype(font, round(H * 0.14))
        x = left + side + H * 0.16
        d.text((x, H * 0.28), 'epubunum', font=big, fill=CREAM, anchor='la')
        d.text((x + H * 0.01, H * 0.56), 'reader', font=small, fill=AMBER, anchor='la')
    return im.resize((w, h), Image.LANCZOS)


def write_set(folder, images):
    """Writes the PNGs of one image set and its Contents.json.
    images: (scale or None, file name, picture) each."""
    os.makedirs(folder, exist_ok=True)
    entries = []
    for scale, name, im in images:
        im.save(os.path.join(folder, name))
        entry = {'filename': name, 'idiom': 'tv'}
        if scale:
            entry['scale'] = scale
        entries.append(entry)
        print('wrote', os.path.join(folder, name), im.size)
    with open(os.path.join(folder, 'Contents.json'), 'w') as f:
        json.dump({'images': entries, 'info': {'author': 'xcode', 'version': 1}}, f, indent=2)
        f.write('\n')


def main():
    # the Home screen's icon: 400 x 240 at 1x and 2x
    one = icon_layers(400, 240)
    two = icon_layers(800, 480)
    for i, layer in enumerate(('Back', 'Middle', 'Front')):
        folder = os.path.join(BRAND, 'App Icon.imagestack', layer + '.imagestacklayer', 'Content.imageset')
        write_set(folder, [('1x', layer.lower() + '.png', one[i]), ('2x', layer.lower() + '@2x.png', two[i])])
    # the App Store's: 1280 x 768, one scale
    store = icon_layers(1280, 768)
    for i, layer in enumerate(('Back', 'Middle', 'Front')):
        folder = os.path.join(BRAND, 'App Icon - App Store.imagestack', layer + '.imagestacklayer',
                              'Content.imageset')
        write_set(folder, [(None, layer.lower() + '.png', store[i])])
    # the Top Shelf images
    write_set(os.path.join(BRAND, 'Top Shelf Image.imageset'),
              [('1x', 'top-shelf.png', top_shelf(1920, 720)), ('2x', 'top-shelf@2x.png', top_shelf(3840, 1440))])
    write_set(os.path.join(BRAND, 'Top Shelf Image Wide.imageset'),
              [('1x', 'top-shelf-wide.png', top_shelf(2320, 720)),
               ('2x', 'top-shelf-wide@2x.png', top_shelf(4640, 1440))])
    # the launch logo: the Top Shelf's art and name on nothing, 1200 x 450 points
    write_set(os.path.join(ASSETS, 'LaunchLogo.imageset'),
              [('1x', 'launch-logo.png', top_shelf(1200, 450, clear=True)),
               ('2x', 'launch-logo@2x.png', top_shelf(2400, 900, clear=True))])


if __name__ == '__main__':
    main()
