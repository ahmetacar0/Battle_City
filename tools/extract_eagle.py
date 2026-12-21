"""Crop eagle tile from Battle City sprite sheet into PNG."""
import struct
import zlib
from pathlib import Path

SRC = Path(r"C:\Users\ahmet.acar\.cursor\projects\c-Users-ahmet-acar-Desktop-yeni-battle-city\assets\c__Users_ahmet.acar_AppData_Roaming_Cursor_User_workspaceStorage_71f224525513fae4e6d923666c52eb54_images_BattleCity5-edc1b067-a142-4fbf-9365-295785e34555.png")
OUT = Path(__file__).resolve().parents[1] / "battle-city-client" / "assets" / "eagle.png"

# User: column 3, row 6 (1-based) on a 16px grid in 128x128 sheet.
TILE = 16
COL = 2
ROW = 5
X0 = COL * TILE
Y0 = ROW * TILE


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


def write_png(path, w, h, pixels):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    raw = b""
    for y in range(h):
        raw += b"\x00"
        raw += bytes(pixels[y])
    compressed = zlib.compress(raw, 9)
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    out = b"\x89PNG\r\n\x1a\n"
    out += chunk(b"IHDR", ihdr)
    out += chunk(b"IDAT", compressed)
    out += chunk(b"IEND", b"")
    path.write_bytes(out)


w, h, px = read_png(SRC)
crop = []
for y in range(Y0, Y0 + TILE):
    row = px[y][X0 * 4 : (X0 + TILE) * 4]
    crop.append(row)
write_png(OUT, TILE, TILE, crop)
print("wrote", OUT)
