"""Where each frame of a generated sheet lies, written down beside the sheet.

The exporters put the frames of a sheet in the order of its file <sheet>_order.txt, one
name for each place. A frame that is new goes to the end; the others stay where they are,
so one more animation never moves a frame of another. The file only ever gets longer.

Taking a frame out is a step of its own: write "- " before its name. Its place stays empty,
and no frame behind it moves. A name that the source no longer draws, without that mark,
stops the export.
"""
from pathlib import Path

TAKEN_OUT = "- "


def read(path):
    """The places in order: a name, or None where a frame was taken out."""
    path = Path(path)
    if not path.exists():
        return []
    return _parse(path, path.read_text())


def _parse(path, text):
    written = []
    seen = set()
    for number, line in enumerate(text.splitlines(), 1):
        name = line.strip()
        if not name or name.startswith("#"):
            continue
        if name.startswith(TAKEN_OUT):
            written.append(None)
            continue
        if name in seen:
            raise SystemExit(f"{path}:{number}: duplicate frame '{name}'")
        seen.add(name)
        written.append(name)
    return written


def places(path, drawn, sheet):
    """Keep existing places and append new frames in the order drawn.

    Only a new sheet can start without an order file beside it."""
    path, drawn = Path(path), list(drawn)
    if path.exists():
        text = path.read_text()
    elif (path.parent / sheet).exists():
        raise SystemExit(f"{path} is missing for existing sheet {sheet}. Please restore it from version control.")
    else:
        text = ""
    written = _parse(path, text)
    gone = [name for name in written if name is not None and name not in drawn]
    if gone:
        raise SystemExit(
            f"{path.name} has a place for {', '.join(gone)}, which {sheet} no longer draws. Taking a frame out is a "
            f"step of its own: write '{TAKEN_OUT}{gone[0]}' on its line. Its place then stays empty and no other frame moves.")
    new = [name for name in drawn if name not in written]
    if new:
        if text and not text.endswith("\n"):
            text += "\n"
        if not text:
            text = (f"# The frames of {sheet}, one place each, from the first to the last. The exporter adds a\n"
                    f"# new frame at the end and moves none. '{TAKEN_OUT}name' is a frame taken out; its place stays empty.\n")
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text + "".join(f"{name}\n" for name in new))
    return written + new
