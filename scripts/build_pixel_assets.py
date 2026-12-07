"""Build Pixelsrc assets and stabilize atlas metadata key order for git."""
import json
from pathlib import Path
import subprocess
import sys

subprocess.run(["pxl", "build", *sys.argv[1:]], check=True)
for path in Path("assets/gen").glob("*.json"):
    path.write_text(json.dumps(json.loads(path.read_text()), indent=2, sort_keys=True) + "\n")
