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
    lines = [line.strip() for line in path.read_text().splitlines()]
    return [None if line.startswith(TAKEN_OUT) else line for line in lines if line and not line.startswith("#")]


def places(path, drawn, sheet):
    """The frames of the sheet in their places, the new ones of `drawn` at the end, in its order.

    Writes the file when something is new. `sheet` names the sheet in what is said."""
    path, drawn = Path(path), list(drawn)
    text = path.read_text() if path.exists() else ""
    written = read(path)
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
