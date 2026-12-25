#!/usr/bin/env python3
"""Verify the rail screenshot thumbnail and the hyprshot notification wrapper."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from PIL import Image

root = Path(__file__).resolve().parents[1]
runtime_source = root / "config/quickshell/ghost-bar"

with tempfile.TemporaryDirectory(prefix="ghost-screenshot-") as directory:
    work = Path(directory)
    image = work / "shot.png"
    picture = Image.new("RGB", (320, 200), "#30b050")
    picture.save(image)

    runtime = work / "runtime"
    shutil.copytree(runtime_source, runtime)
    entry = runtime / "screenshot-test.qml"
    shutil.copyfile(root / "tests/screenshot-preview.qml", entry)
    captures = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else work / "captures"
    captures.mkdir(parents=True, exist_ok=True)
    environment = dict(os.environ, QT_QPA_PLATFORM="offscreen",
                       GHOST_CALENDAR_FIXTURE="1", GHOST_SETTINGS_FIXTURE="1",
                       GHOST_SCREENSHOT_TEST_IMAGE=str(image), GHOST_SCREENSHOT_DIR=str(captures),
                       DBUS_SESSION_BUS_ADDRESS="unix:path=/nonexistent-ghost-test-bus")
    environment.pop("WAYLAND_DISPLAY", None)
    environment.pop("HYPRLAND_INSTANCE_SIGNATURE", None)
    result = subprocess.run(["quickshell", "-p", str(entry)], env=environment,
                            capture_output=True, text=True, timeout=30)
    output = result.stdout + result.stderr
    assert result.returncode == 0, output
    assert "PASS: screenshot preview appears for its screen, animates and expires" in output, output
    assert not any(error in output for error in ("FAIL!", "ReferenceError", "TypeError", "Binding loop")), output

    # The thumbnail actually paints the screenshot, not just an empty frame.
    with Image.open(captures / "screenshot-preview-rest.png") as shot:
        pixels = shot.convert("RGB")
        assert pixels.getpixel((1655, 17))[1] > 100, pixels.getpixel((1655, 17))
        assert pixels.getpixel((1655, 17))[0] < 140, pixels.getpixel((1655, 17))

    # Wrapper: hyprshot saves to Pictures/Screenshots and the shell is notified.
    bin_dir = work / "bin"
    bin_dir.mkdir()
    calls = work / "calls.jsonl"
    fake_hyprshot = bin_dir / "hyprshot"
    fake_hyprshot.write_text("""#!/usr/bin/env python3
import json, os, subprocess, sys
from pathlib import Path
args = sys.argv[1:]
record = {"tool": "hyprshot", "args": args}
with open(os.environ["GHOST_TEST_CALLS"], "a") as log:
    log.write(json.dumps(record) + "\\n")
folder = Path(args[args.index("--output-folder") + 1])
name = args[args.index("--filename") + 1]
# hyprshot runs grim in the background; the file appears after it returns.
subprocess.Popen([sys.executable, "-c",
    "import sys, time; from pathlib import Path; time.sleep(.12); "
    "p=Path(sys.argv[1]); p.parent.mkdir(parents=True, exist_ok=True); p.write_bytes(b'png')",
    str(folder / name)], start_new_session=True)
sys.exit(1)
""")
    fake_hyprshot.chmod(0o755)
    fake_shell = bin_dir / "quickshell"
    fake_shell.write_text("""#!/usr/bin/env python3
import json, os, sys
with open(os.environ["GHOST_TEST_CALLS"], "a") as log:
    log.write(json.dumps({"tool": "quickshell", "args": sys.argv[1:]}) + "\\n")
""")
    fake_shell.chmod(0o755)
    pictures = work / "pictures"
    wrapper_environment = dict(os.environ, PATH=str(bin_dir) + ":" + os.environ["PATH"],
                               XDG_PICTURES_DIR=str(pictures), GHOST_TEST_CALLS=str(calls))
    for modes in (["region"], ["output", "active"]):
        result = subprocess.run([sys.executable, str(runtime / "screenshot.py"), *modes],
                                env=wrapper_environment, capture_output=True, text=True, timeout=10)
        assert result.returncode == 0, result.stdout + result.stderr
    records = [json.loads(line) for line in calls.read_text().splitlines()]
    hypr = [record for record in records if record["tool"] == "hyprshot"]
    shell = [record for record in records if record["tool"] == "quickshell"]
    assert len(hypr) == 2 and len(shell) == 2, records
    assert "--silent" in hypr[0]["args"]
    assert hypr[0]["args"].count("-m") == 1 and hypr[0]["args"][hypr[0]["args"].index("-m") + 1] == "region"
    assert hypr[1]["args"][hypr[1]["args"].index("-m") + 1] == "output"
    assert hypr[1]["args"].count("-m") == 2 and hypr[1]["args"][-1] == "active"
    for record in shell:
        path = Path(record["args"][-1])
        assert path.exists() and path.parent == pictures / "Screenshots", record
        assert record["args"][:-1] == ["ipc", "-c", "ghost-bar", "call", "bar", "screenshot"], record

print("PASS: screenshot preview animates, paints and announces saved captures")
