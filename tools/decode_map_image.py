"""Sample the reference map screenshot into a 26x26 ASCII grid."""
import struct
import zlib
import sys
from collections import Counter

path = sys.argv[1] if len(sys.argv) > 1 else r"C:\Users\ahmet.acar\.cursor\projects\c-Users-ahmet-acar-Desktop-yeni-battle-city\assets\c__Users_ahmet.acar_AppData_Roaming_Cursor_User_workspaceStorage_71f224525513fae4e6d923666c52eb54_images_Oyun_Sahnesi-bfa2270b-0288-4989-bcaa-f2913a09443a.png"


def read_png(path):
    with open(path, "rb") as f:
        sig = f.read(8)
        if sig != b"\x89PNG\r\n\x1a\n":
            raise ValueError("not png")
        width = height = None
        data = b""
        while True:
            chunk = f.read(4)
            if not chunk:
                break
            length = struct.unpack(">I", chunk)[0]
            ctype = f.read(4)
            body = f.read(length)
            f.read(4)
            if ctype == b"IHDR":
                width, height = struct.unpack(">II", body[:8])
            elif ctype == b"IDAT":
                data += body
            elif ctype == b"IEND":
                break
    raw = zlib.decompress(data)
    pixels = []
    i = 0
    bpp = 4
    stride = width * bpp
    prev = [0] * stride
    for y in range(height):
        filt = raw[i]
        i += 1
        cur = list(raw[i : i + stride])
        i += stride
        if filt == 1:
            for x in range(bpp, stride):
                cur[x] = (cur[x] + cur[x - bpp]) & 255
        elif filt == 2:
            for x in range(stride):
                cur[x] = (cur[x] + prev[x]) & 255
        elif filt == 3:
            for x in range(stride):
                left = cur[x - bpp] if x >= bpp else 0
                up = prev[x]
                cur[x] = (cur[x] + ((left + up) // 2)) & 255
        elif filt == 4:
            for x in range(stride):
                left = cur[x - bpp] if x >= bpp else 0
                up = prev[x]
                up_left = prev[x - bpp] if x >= bpp else 0
                p = left + up - up_left
                pa = abs(p - left)
                pb = abs(p - up)
                pc = abs(p - up_left)
                pr = left if pa <= pb and pa <= pc else (up if pb <= pc else up_left)
                cur[x] = (cur[x] + pr) & 255
        pixels.append(cur)
        prev = cur
    return width, height, pixels


def px_at(pixels, w, x, y):
    row = pixels[y]
    return row[x * 4], row[x * 4 + 1], row[x * 4 + 2]


def classify(r, g, b):
    if r > 150 and g < 110 and b < 110:
        return "B"
    if r > 100 and g > 100 and b > 100 and (r + g + b) > 320:
        return "S"
    if r < 55 and g < 55 and b < 55:
        return "."
    if g > 140 and b > 140 and r < 180:
        return "E"
    return "?"


def sample_grid(pixels, w, h, left, top, tile):
    grid = []
    score = 0
    for y in range(26):
        line = ""
        for x in range(26):
            sx = left + x * tile + tile // 2
            sy = top + y * tile + tile // 2
            if sx >= w or sy >= h:
                line += "?"
                continue
            r, g, b = px_at(pixels, w, sx, sy)
            ch = classify(r, g, b)
            line += ch
            if (x in (0, 25) or y in (0, 25)) and ch == "S":
                score += 2
            elif ch in "BS":
                score += 1
        grid.append(line)
    return grid, score


w, h, px = read_png(path)
print("size", w, h)

best = None
for tile in range(24, 37):
    for top in range(20, 120):
        for left in range(120, 520):
            grid, score = sample_grid(px, w, h, left, top, tile)
            corners = (
                grid[0][0], grid[0][25], grid[25][0], grid[25][25],
                grid[0][11], grid[0][14], grid[25][11], grid[25][14],
            )
            if not all(c == "S" for c in corners):
                continue
            if best is None or score > best[0]:
                best = (score, left, top, tile, grid)

if best is None:
    raise SystemExit("arena not found")

score, left, top, tile, grid = best
print("arena", left, top, tile, "score", score)
for line in grid:
    print(line)
print("counts", Counter(ch for row in grid for ch in row))

