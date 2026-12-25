"""As much of RFC 6455 as a game and the workshop need, for both ends."""
import base64
import hashlib
import os
import struct
import threading

LARGEST = 64 * 1024 * 1024
TEXT, BYTES, CLOSE, PING, PONG = 1, 2, 8, 9, 10


def answer_to(key):
    return base64.b64encode(hashlib.sha1(key.encode() + b"258EAFA5-E914-47DA-95CA-C5AB0DC85B11").digest()).decode()


class Socket:
    def __init__(self, connection, reader, masks=False):
        self.connection, self.reader, self.masks = connection, reader, masks
        self.closed_with = None
        self._line = threading.Lock()

    def _send(self, kind, body):
        head = bytes([0x80 | kind])
        mark = 0x80 if self.masks else 0
        if len(body) < 126:
            head += bytes([mark | len(body)])
        elif len(body) < 1 << 16:
            head += struct.pack(">BH", mark | 126, len(body))
        else:
            head += struct.pack(">BQ", mark | 127, len(body))
        if self.masks:
            mask = os.urandom(4)
            head, body = head + mask, masked(body, mask)
        with self._line:
            self.connection.sendall(head + body)

    def send(self, text):
        self._send(TEXT, text.encode())

    def ping(self):
        self._send(PING, b"")

    def close(self, code=1000, why=""):
        try:
            self._send(CLOSE, struct.pack(">H", code) + why.encode()[:120])
        except OSError:
            pass

    def _exactly(self, count):
        data = self.reader.read(count)
        if data is None or len(data) < count:
            raise ConnectionError("the other side is gone")
        return data

    def receive(self):
        """The next message as text, or None when the other side has closed."""
        parts = []
        size_so_far = 0
        while True:
            first, second = self._exactly(2)
            kind, size = first & 15, second & 127
            if size == 126:
                size, = struct.unpack(">H", self._exactly(2))
            elif size == 127:
                size, = struct.unpack(">Q", self._exactly(8))
            size_so_far += size
            if size_so_far > LARGEST:
                self.close(1009, "too large")
                raise ConnectionError("a message that is too large")
            mask = self._exactly(4) if second & 0x80 else None
            body = self._exactly(size)
            if mask:
                body = masked(body, mask)
            if kind == CLOSE:
                self.closed_with = (struct.unpack(">H", body[:2])[0], body[2:].decode(errors="replace")) if len(body) > 1 else (1005, "")
                self.close()
                return None
            if kind == PING:
                self._send(PONG, body)
            elif kind != PONG:
                parts.append(body)
                if first & 0x80:
                    return b"".join(parts).decode(errors="replace")


def masked(body, mask):
    if not body:
        return body
    long = (mask * (len(body) // 4 + 1))[:len(body)]
    return (int.from_bytes(body, "big") ^ int.from_bytes(long, "big")).to_bytes(len(body), "big")
