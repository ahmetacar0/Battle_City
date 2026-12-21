"""Sample reference map image into 26x26 grid."""
import struct
import zlib
from collections import Counter
from pathlib import Path

IMG = Path(__file__).resolve().parents[1] / "assets" / "ref_map.png"
# fallback to cursor asset copy
FALLBACK = Path(r"C:\Users\ahmet.acar\.cursor\projects\c-Users-ahmet-acar-Desktop-yeni-battle-city\assets\c__Users_ahmet.acar_AppData_Roaming_Cursor_User_workspaceStorage_71f224525513fae4e6d923666c52eb54_images_Oyun_Sahnesi-3ba0b5cc-4eb7-4fa0-a5cd-22a1f191c399.png")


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


def cls(r, g, b):
    if r > 150 and g < 120 and b < 120:
        return "B"
    if r > 95 and g > 95 and b > 95 and r + g + b > 300:
        return "S"
    if r < 60 and g < 60 and b < 60:
        return "."
    return "?"


def score_grid(px, w, h, left, top, tile):
    grid = []
    s = 0
    for y in range(26):
        row = ""
        for x in range(26):
            sx = int(left + x * tile + tile / 2)
            sy = int(top + y * tile + tile / 2)
            if sx >= w or sy >= h:
                row += "?"
                continue
            ch = cls(*px[sy][sx * 4 : sx * 4 + 3])
            row += ch
            if (x in (0, 25) or y in (0, 25)) and ch == "S":
                s += 3
            elif ch in "BS":
                s += 1
        grid.append(row)
    return s, grid


path = IMG if IMG.exists() else FALLBACK
w, h, px = read_png(path)
print("image", path.name, w, h)

best = None
# arena roughly center-right in screenshot
for tile in [8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32]:
    for left in range(100, 520, 2):
        for top in range(20, 120, 2):
            s, grid = score_grid(px, w, h, left, top, tile)
            if grid[0][0] != "S" or grid[0][25] != "S" or grid[25][0] != "S" or grid[25][25] != "S":
                continue
            if grid[0][11:15] != "...." or grid[25][11:15] != "....":
                continue
            if best is None or s > best[0]:
                best = (s, left, top, tile, grid)

if best:
    s, left, top, tile, grid = best
    print("match", left, top, tile, s)
    for line in grid:
        print(line)
    print(Counter(c for row in grid for c in row))
    out = Path(__file__).resolve().parents[1] / "battle-city-server" / "src" / "game" / "maps" / "classic.txt"
    out.write_text("\n".join(grid) + "\n", encoding="utf-8")
    print("wrote", out)
else:
    print("no match")
