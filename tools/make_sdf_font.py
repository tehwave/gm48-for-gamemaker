#!/usr/bin/env python3
"""Build a GameMaker SDF font asset (.yy + .png) from a TTF, without the IDE.

usage: tools/make_sdf_font.py <font.ttf> <asset name> [--size 32] [--spread 8]

The package's screens draw text at any size from one SDF texture, so it must ship a
font asset with its texture already made (the build does not make it). This writes
fonts/<name>/<name>.yy and fonts/<name>/<name>.png in GameMaker LTS 2026's format:
white glyphs whose alpha is the signed distance, 128 on the edge and 16 per pixel
across an 8-pixel spread, each glyph cell padded by the spread on every side.

Characters: printable ASCII, Latin-1 and Latin Extended-A, so names from gm48.net
with accents show. Only Pillow is needed.
"""
import argparse
import json
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
RANGES = [(32, 126), (160, 383)]
OVERSAMPLE = 4
INF = 1e20


def edt_1d(f):
    """Felzenszwalb and Huttenlocher's exact 1D squared distance transform."""
    n = len(f)
    d = [0.0] * n
    v = [0] * n
    z = [0.0] * (n + 1)
    k = 0
    z[0], z[1] = -INF, INF
    for q in range(1, n):
        s = ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2 * q - 2 * v[k])
        while s <= z[k]:
            k -= 1
            s = ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2 * q - 2 * v[k])
        k += 1
        v[k] = q
        z[k], z[k + 1] = s, INF
    k = 0
    for q in range(n):
        while z[k + 1] < q:
            k += 1
        d[q] = (q - v[k]) ** 2 + f[v[k]]
    return d


def edt(mask, w, h, target):
    """Squared distance from every pixel to the nearest pixel where mask == target."""
    grid = [[0.0 if mask[y * w + x] == target else INF for x in range(w)] for y in range(h)]
    for x in range(w):
        col = edt_1d([grid[y][x] for y in range(h)])
        for y in range(h):
            grid[y][x] = col[y]
    for y in range(h):
        grid[y] = edt_1d(grid[y])
    return grid


def glyph_sdf(font, char, spread, ascent, descent):
    """The padded SDF cell for one character, and its metrics."""
    advance = font.getlength(char) / OVERSAMPLE
    left, top, right, bottom = font.getbbox(char)
    ink_w = max(0, math.ceil(right / OVERSAMPLE) - math.floor(left / OVERSAMPLE))
    offset = math.floor(left / OVERSAMPLE)
    cell_w = ink_w + 2 * spread
    cell_h = ascent + descent + 2 * spread
    if ink_w == 0:
        return Image.new('RGBA', (cell_w, cell_h), (255, 255, 255, 0)), offset, advance
    hw, hh = cell_w * OVERSAMPLE, cell_h * OVERSAMPLE
    hi = Image.new('L', (hw, hh), 0)
    ImageDraw.Draw(hi).text(((spread - offset) * OVERSAMPLE, spread * OVERSAMPLE), char, font=font, fill=255)
    mask = [1 if p >= 128 else 0 for p in hi.get_flattened_data()]
    outside = edt(mask, hw, hh, 1)  # distance to ink, for pixels outside
    inside = edt(mask, hw, hh, 0)   # distance to background, for pixels inside
    out = Image.new('RGBA', (cell_w, cell_h), (255, 255, 255, 0))
    px = out.load()
    for y in range(cell_h):
        for x in range(cell_w):
            sx, sy = x * OVERSAMPLE + OVERSAMPLE // 2, y * OVERSAMPLE + OVERSAMPLE // 2
            if mask[sy * hw + sx]:
                dist = math.sqrt(inside[sy][sx]) / OVERSAMPLE
            else:
                dist = -math.sqrt(outside[sy][sx]) / OVERSAMPLE
            alpha = max(0, min(255, round(128 + dist * (128 / spread))))
            px[x, y] = (255, 255, 255, alpha)
    return out, offset, advance


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('ttf')
    parser.add_argument('name')
    parser.add_argument('--size', type=int, default=32, help='pixel size of the source glyphs')
    parser.add_argument('--spread', type=int, default=8)
    args = parser.parse_args()

    font = ImageFont.truetype(args.ttf, args.size * OVERSAMPLE)
    ascent_hi, descent_hi = font.getmetrics()
    ascent, descent = math.ceil(ascent_hi / OVERSAMPLE), math.ceil(descent_hi / OVERSAMPLE)

    cells = []
    for lower, upper in RANGES:
        for code in range(lower, upper + 1):
            image, offset, advance = glyph_sdf(font, chr(code), args.spread, ascent, descent)
            cells.append((code, image, offset, advance))

    # Shelf-pack the cells into a power-of-two atlas with a 2-pixel gap.
    width, gap = 1024, 2
    x = y = gap
    row_h = 0
    placed = []
    for code, image, offset, advance in cells:
        w, h = image.size
        if x + w + gap > width:
            x, y = gap, y + row_h + gap
            row_h = 0
        placed.append((code, image, offset, advance, x, y))
        x += w + gap
        row_h = max(row_h, h)
    height = 1 << math.ceil(math.log2(y + row_h + gap))
    atlas = Image.new('RGBA', (width, height), (255, 255, 255, 0))
    glyphs = {}
    for code, image, offset, advance, gx, gy in placed:
        atlas.paste(image, (gx, gy))
        w, h = image.size
        glyphs[str(code)] = {'character': code, 'h': h, 'offset': offset, 'shift': round(advance), 'w': w, 'x': gx, 'y': gy}

    folder = ROOT / 'fonts' / args.name
    folder.mkdir(parents=True, exist_ok=True)
    atlas.save(folder / f'{args.name}.png')
    family, style = font.getname()
    asset = {
        '$GMFont': '', '%Name': args.name, 'AntiAlias': 1, 'applyKerning': 0,
        'ascender': ascent, 'ascenderOffset': 0, 'bold': False, 'canGenerateBitmap': False,
        'charset': 0, 'first': 0, 'fontName': family, 'glyphOperations': 0, 'glyphs': glyphs,
        'hinting': 0, 'includeTTF': False, 'interpreter': 0, 'italic': False, 'kerningPairs': [],
        'last': 0, 'lineHeight': ascent + descent, 'maintainGms1Font': False, 'name': args.name,
        'parent': {'name': 'gm48', 'path': 'folders/gm48.yy'}, 'pointRounding': 0,
        'ranges': [{'lower': lower, 'upper': upper} for lower, upper in RANGES],
        'regenerateBitmap': False, 'resourceType': 'GMFont', 'resourceVersion': '2.0',
        'sampleText': 'Sign in to keep your scores 0123', 'sdfSpread': args.spread, 'size': float(args.size),
        'styleName': style, 'textureGroupId': {'name': 'Default', 'path': 'texturegroups/Default'},
        'TTFName': '', 'usesSDF': True,
    }
    (folder / f'{args.name}.yy').write_text(json.dumps(asset, indent=2) + '\n')
    print(f'{args.name}: {len(glyphs)} glyphs, atlas {width}x{height}, ascender {ascent}, line {ascent + descent}')


if __name__ == '__main__':
    main()
