"""Sample reference screenshot at tuned coordinates."""
import struct
import zlib
from collections import Counter

path = r"C:\Users\ahmet.acar\.cursor\projects\c-Users-ahmet-acar-Desktop-yeni-battle-city\assets\c__Users_ahmet.acar_AppData_Roaming_Cursor_User_workspaceStorage_71f224525513fae4e6d923666c52eb54_images_Oyun_Sahnesi-bfa2270b-0288-4989-bcaa-f2913a09443a.png"


def read_png(path):
    with open(path, "rb") as f:
        f.read(8)
        w = h = None
        data = b""
        while True:
            chunk = f.read(4)
            if not chunk:
                break
            ln = struct.unpack(">I", chunk)[0]
            ct = f.read(4)
            body = f.read(ln)
            f.read(4)
            if ct == b"IHDR":
                w, h = struct.unpack(">II", body[:8])
            elif ct == b"IDAT":
                data += body
            elif ct == b"IEND":
                break
    raw = zlib.decompress(data)
    px = []
    i = 0
    stride = w * 4
    prev = [0] * stride
    for _ in range(h):
        filt = raw[i]
        i += 1
        cur = list(raw[i : i + stride])
        i += stride
        if filt == 1:
            for x in range(4, stride):
                cur[x] = (cur[x] + cur[x - 4]) & 255
        elif filt == 2:
            for x in range(stride):
                cur[x] = (cur[x] + prev[x]) & 255
        px.append(cur)
        prev = cur
    return w, h, px


def classify(r, g, b):
    if r > 150 and g < 110 and b < 110:
        return "B"
    if r > 95 and g > 95 and b > 95 and (r + g + b) > 310:
        return "S"
    if r < 55 and g < 55 and b < 55:
        return "."
    if g > 130 and b > 130:
        return "E"
    return "?"


def sample(px, w, h, left, top, tile):
    grid = []
    for y in range(26):
        line = ""
        for x in range(26):
            sx = int(left + x * tile + tile / 2)
            sy = int(top + y * tile + tile / 2)
            if sx < 0 or sy < 0 or sx >= w or sy >= h:
                line += "?"
                continue
            r, g, b = px[sy][sx * 4 : sx * 4 + 3]
            line += classify(r, g, b)
        grid.append(line)
    return grid


w, h, px = read_png(path)
print("png", w, h)

best = None
for left in range(150, 360, 1):
    for top in range(20, 90, 1):
        for tile_milli in range(180, 240, 2):
            tile = tile_milli / 10.0
            grid = sample(px, w, h, left, top, tile)
            if grid[0][0] != "S" or grid[0][25] != "S" or grid[25][0] != "S" or grid[25][25] != "S":
                continue
            if grid[0][11:15] != "....":
                continue
            if grid[25][11:15] != "....":
                continue
            c = Counter(ch for row in grid for ch in row)
            score = c["B"] * 3 + c["S"] * 2 + c["."] - c["?"] * 5
            if best is None or score > best[0]:
                best = (score, left, top, tile, grid, c)

if best is None:
    raise SystemExit("not found")

score, left, top, tile, grid, c = best
print("best", left, top, tile, score, c)
for line in grid:
    print(line)
