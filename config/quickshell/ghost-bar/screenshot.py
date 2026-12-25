#!/usr/bin/env python3
"""Save a hyprshot capture and announce it to the ghOSt rail preview."""
import os
from datetime import datetime
from pathlib import Path
import subprocess
import sys
import time
import uuid


def wait_for_file(path, timeout=3):
    # hyprshot runs grim in the background; wait until its saved file settles.
    deadline = time.monotonic() + timeout
    previous = -1
    while time.monotonic() < deadline:
        if path.exists():
            size = path.stat().st_size
            if size > 0 and size == previous:
                return True
            previous = size
        time.sleep(.03)
    return False


def pictures_directory():
    root = os.environ.get("XDG_PICTURES_DIR") or Path.home() / "Pictures"
    return Path(root) / "Screenshots"


def main(argv):
    modes = argv[1:] or ["region"]
    allowed = {"region", "window", "output", "active"}
    if any(mode not in allowed for mode in modes) or "output" not in modes and "active" in modes:
        print("usage: screenshot.py [region | window | output active]", file=sys.stderr)
        return 2

    directory = pictures_directory()
    filename = "ghOSt-" + datetime.now().strftime("%Y%m%d-%H%M%S") + "-" + uuid.uuid4().hex[:8] + ".png"
    path = directory / filename
    command = ["hyprshot", "--silent", "--output-folder", str(directory), "--filename", filename]
    for mode in modes:
        command.extend(["-m", mode])

    try:
        subprocess.run(command)
    except OSError as error:
        print(f"Screenshot failed: {error}", file=sys.stderr)
        return 1
    # hyprshot's checkRunning loop can exit non-zero after a successful save
    # (pkill hyprpicker returns 1), so wait for the capture file itself.
    if not wait_for_file(path):
        return 1

    try:
        subprocess.run(["quickshell", "ipc", "-c", "ghost-bar", "call", "bar", "screenshot", str(path)],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
    except OSError:
        pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
