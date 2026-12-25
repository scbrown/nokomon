"""Small PNG work without any package: read a sprite, and lay before and after side by side."""
import struct
import zlib

SIGNATURE = b"\x89PNG\r\n\x1a\n"
# What lies behind transparent pixels, and between the pictures.
GROUND, LINE = b"\x7c\x85\x8c", b"\x2a\x2e\x33"
LARGEST = 1400  # The longest side of an answer, in pixels.
HIGHEST_ROW = 420  # of one pair
GAP = 8


def chunks(data):
    if not data.startswith(SIGNATURE):
        raise ValueError("this is no PNG")
    place = len(SIGNATURE)
    while place < len(data):
        size, = struct.unpack(">I", data[place:place + 4])
        yield data[place + 4:place + 8], data[place + 8:place + 8 + size]
        place += 12 + size


def size_of(data):
    return struct.unpack(">II", next(chunks(data))[1][:8])


def read(data):
    """Width, height and the rows of an RGBA or RGB picture with 8 bits, as RGBA."""
    parts = list(chunks(data))
    width, height, bits, color, _, _, laced = struct.unpack(">IIBBBBB", parts[0][1])
    if bits != 8 or color not in (2, 6) or laced:
        raise ValueError("only RGB and RGBA pictures with 8 bits")
    step = 4 if color == 6 else 3
    raw = zlib.decompress(b"".join(body for kind, body in parts if kind == b"IDAT"))
    stride, rows, above = width * step, [], bytearray(width * step)
    for y in range(height):
        start = y * (stride + 1)
        kind, line = raw[start], bytearray(raw[start + 1:start + 1 + stride])
        if kind == 2:
            line = bytearray((a + b) & 255 for a, b in zip(line, above))
        elif kind:
            for x in range(stride):
                left, up = line[x - step] if x >= step else 0, above[x]
                if kind == 1:
                    guess = left
                elif kind == 3:
                    guess = (left + up) // 2
                else:
                    corner = above[x - step] if x >= step else 0
                    middle = left + up - corner
                    guess = min((left, up, corner), key=lambda near: abs(middle - near))
                line[x] = (line[x] + guess) & 255
        above = line
        if step == 3:
            line = b"".join(bytes(line[x:x + 3]) + b"\xff" for x in range(0, stride, 3))
        rows.append(bytes(line))
    return width, height, rows


def write(width, height, rows, color=6):
    """A PNG of these rows: RGBA with `color` 6, RGB with 2."""
    parts = (
        (b"IHDR", struct.pack(">IIBBBBB", width, height, 8, color, 0, 0, 0)),
        (b"IDAT", zlib.compress(b"".join(b"\0" + row for row in rows), 6)), (b"IEND", b""),
    )
    return SIGNATURE + b"".join(
        struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body)) for kind, body in parts
    )


def enlarged(picture, times):
    """Rows of RGB on the ground, each pixel a square of `times`."""
    _, _, rows = picture
    known, result = {}, []
    for row in rows:
        line = []
        for x in range(0, len(row), 4):
            pixel = row[x:x + 4]
            if pixel not in known:
                share = pixel[3]
                known[pixel] = bytes((c * share + g * (255 - share)) // 255 for c, g in zip(pixel, GROUND)) * times
            line.append(known[pixel])
        result += [b"".join(line)] * times
    return result


def side_by_side(pairs):
    """One PNG: a line for each pair, before on the left and after on the right. None as one of
    a pair is a picture that was not there, or is no more."""
    lines = []
    highest = min(HIGHEST_ROW, LARGEST // len(pairs) - GAP)
    for pair in pairs:
        pictures = [read(data) if data else None for data in pair]
        width = max(p[0] for p in pictures if p)
        height = max(p[1] for p in pictures if p)
        times = max(1, min((LARGEST - 3 * GAP) // 2 // width, highest // height))
        lines.append((pictures, width * times, height * times, times))
    whole = max(line[1] for line in lines) * 2 + 3 * GAP
    rows = [LINE * whole] * GAP
    for pictures, width, height, times in lines:
        halves = []
        for picture in pictures:
            shown = enlarged(picture, times) if picture else []
            shown = [row + GROUND * (width - len(row) // 3) for row in shown]
            halves.append(shown + [GROUND * width] * (height - len(shown)))
        rest = whole - 2 * width - 2 * GAP
        rows += [LINE * GAP + left + LINE * GAP + right + LINE * rest for left, right in zip(*halves)]
        rows += [LINE * whole] * GAP
    return write(whole, len(rows), rows, 2)


# Three by five, a row in each digit of the number: enough to say which column is which.
DIGITS = ("75557", "26227", "71747", "71717", "55711", "74717", "74757", "71111", "75757", "75717")
DIGIT = 3  # times as large


def in_columns(lines, numbers=None):
    """One PNG: a line for each thing, a column for each version of it, with its number above, from 0 unless told otherwise.
    None is a picture that this version does not have."""
    count = len(lines[0])
    read_lines = [[read(data) if data else None for data in line] for line in lines]
    widest = max(8, (LARGEST - GAP) // count - GAP)
    highest = min(HIGHEST_ROW, (LARGEST - 5 * DIGIT - GAP) // len(lines) - GAP)
    sizes = []
    for line in read_lines:
        there = [picture for picture in line if picture] or [(1, 1, [])]
        width, height = max(one[0] for one in there), max(one[1] for one in there)
        # What is too large for its column makes the whole picture wider: it is never made smaller.
        times = max(1, min(widest // width, highest // height))
        sizes.append((width * times, height * times, times))
    column = max(width for width, _, _ in sizes)
    whole = (column + GAP) * count + GAP
    rows = [LINE * whole] * GAP
    for y in range(5):
        row = LINE * GAP
        for index in numbers or range(count):
            dots = "0".join(f"{int(DIGITS[int(digit)][y], 16):03b}" for digit in str(index))
            word = b"".join((b"\xff\xff\xff" if dot == "1" else LINE) * DIGIT for dot in dots)
            row += word + LINE * (column + GAP - len(word) // 3)
        rows += [row] * DIGIT
    rows += [LINE * whole] * GAP
    for line, (_, height, times) in zip(read_lines, sizes):
        columns = []
        for picture in line:
            shown = [row + GROUND * (column - len(row) // 3) for row in (enlarged(picture, times) if picture else [])]
            columns.append(shown + [GROUND * column] * (height - len(shown)))
        rows += [LINE * GAP + b"".join(part + LINE * GAP for part in parts) for parts in zip(*columns)]
        rows += [LINE * whole] * GAP
    return write(whole, len(rows), rows, 2)
