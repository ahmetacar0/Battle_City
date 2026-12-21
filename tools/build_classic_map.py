"""Build classic 26x26 map to match the reference screenshot."""
from collections import Counter
from pathlib import Path

GRID = 26
g = [["." for _ in range(GRID)] for _ in range(GRID)]


def rect(x, y, w, h, ch):
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            if 0 <= xx < GRID and 0 <= yy < GRID:
                g[yy][xx] = ch


# Steel border with eagle openings top/bottom.
for x in range(GRID):
    g[0][x] = "S" if not (11 <= x <= 14) else "."
    g[25][x] = "S" if not (11 <= x <= 14) else "."
for y in range(1, 25):
    g[y][0] = "S"
    g[y][25] = "S"

# Eagle side steel.
g[1][11] = "S"
g[1][14] = "S"
g[24][11] = "S"
g[24][14] = "S"

# Top eagle brick U (4 wide, 3 deep).
rect(11, 2, 4, 1, "B")
g[3][11] = "B"
g[3][14] = "B"
g[4][11] = "B"
g[4][14] = "B"

# Bottom eagle brick U.
rect(11, 22, 4, 1, "B")
g[23][11] = "B"
g[23][14] = "B"
g[24][11] = "."
g[24][12] = "."
g[24][13] = "."
g[24][14] = "."

# Top quadrant pillars (2 wide x 8 tall).
rect(3, 4, 2, 8, "B")
rect(6, 4, 2, 8, "B")
rect(18, 4, 2, 8, "B")
rect(21, 4, 2, 8, "B")

# Small center blocks below top eagle.
rect(11, 6, 2, 2, "B")
rect(13, 6, 2, 2, "B")

# Mid horizontal arms from side walls.
rect(1, 11, 4, 1, "B")
rect(21, 11, 4, 1, "B")

# Central vertical fortress (4 wide) with a passage gap.
for y in range(9, 20):
    if 14 <= y <= 15:
        continue
    for x in range(11, 15):
        g[y][x] = "B"

# Bottom side pillars (2 wide x 9 tall, three per side).
for ox in (3, 6, 9):
    rect(ox, 16, 2, 9, "B")
    rect(GRID - ox - 2, 16, 2, 9, "B")

# Bottom-center brick mass connecting to the lower eagle shield.
rect(10, 18, 6, 4, "B")

lines = ["".join(row) for row in g]
out = Path(__file__).resolve().parents[1] / "battle-city-server" / "src" / "game" / "maps" / "classic.txt"
out.write_text("\n".join(lines) + "\n", encoding="utf-8")
print("wrote", out)
for line in lines:
    print(line)
print(Counter(ch for row in g for ch in row))
