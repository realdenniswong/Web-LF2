"""Generate the antialiased circle masks used by gamepad.lua."""

from math import hypot
from pathlib import Path
from struct import pack
from zlib import compress, crc32


ATLAS_WIDTH = 1536
MAX_RADIUS = 128


def circle_regions():
    x = y = row_height = 0
    for radius in range(1, MAX_RADIUS + 1):
        size = 2 * radius + 2
        if x + size > ATLAS_WIDTH:
            x, y, row_height = 0, y + row_height, 0
        yield radius, x, y, size
        x += size
        row_height = size


def chunk(kind, data):
    return pack('>I', len(data)) + kind + data + pack('>I', crc32(kind + data))


def generate():
    regions = list(circle_regions())
    height = max(y + size for _, _, y, size in regions)
    stride = ATLAS_WIDTH * 4 + 1
    pixels = bytearray(stride * height)
    for radius, x, y, size in regions:
        center = radius + 1
        for row in range(size):
            position = (y + row) * stride + 1 + x * 4
            for col in range(size):
                distance = hypot(col + 0.5 - center, row + 0.5 - center)
                alpha = round(255 * max(0, min(1, radius + 0.5 - distance)))
                pixels[position:position + 4] = bytes((255, 255, 255, alpha))
                position += 4
    header = pack('>IIBBBBB', ATLAS_WIDTH, height, 8, 6, 0, 0, 0)
    png = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', header) + chunk(b'IDAT', compress(pixels, 9)) + chunk(b'IEND', b'')
    Path(__file__).with_name('control-mask.png').write_bytes(png)


if __name__ == '__main__':
    generate()
