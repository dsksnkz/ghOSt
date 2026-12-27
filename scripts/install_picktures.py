#!/usr/bin/env python3
"""Build and install picktures from the QuickApps repository for the current user.

The managed checkout lives under XDG_DATA_HOME/ghost/quickapps so ghOSt can
update it alongside the shell. Set GHOST_QUICKAPPS_SOURCE to use a local
QuickApps checkout instead, or pass --source PATH.
"""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys

QUICKAPPS_URL = "https://github.com/dsksnkz/QuickApps.git"


def data_home():
    return Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share"))


def quickapps_path():
    override = os.environ.get("GHOST_QUICKAPPS_SOURCE")
    if override:
        return Path(override).expanduser().resolve()
    return data_home() / "ghost/quickapps"


def run(command):
    return subprocess.run(command, check=False, capture_output=True, text=True)


def sync_quickapps(source, update=True):
    """Return a usable managed QuickApps checkout, updating the clone when possible."""
    git = shutil.which("git")
    if (source / ".git").exists():
        if not update or not git:
            return
        fetched = run([git, "-C", str(source), "fetch", "--quiet", "origin"])
        if fetched.returncode:
            print("Could not update QuickApps; using the existing checkout.")
            return
        branch = run([git, "-C", str(source), "symbolic-ref", "--short", "refs/remotes/origin/HEAD"])
        ref = branch.stdout.strip() if branch.returncode == 0 and branch.stdout.strip() else "origin/main"
        reset = run([git, "-C", str(source), "reset", "--hard", "--quiet", ref])
        if reset.returncode:
            raise RuntimeError("Could not update QuickApps: " + (reset.stderr or reset.stdout).strip())
        return
    if not git:
        raise RuntimeError("git is required to download QuickApps")
    if source.exists():
        if (source / "picktures/install.sh").is_file():
            return
        raise RuntimeError(str(source) + " exists but is not a QuickApps checkout")
    source.parent.mkdir(parents=True, exist_ok=True)
    print("Downloading QuickApps to " + str(source))
    cloned = subprocess.run([git, "clone", "--quiet", QUICKAPPS_URL, str(source)], check=False, text=True)
    if cloned.returncode:
        raise RuntimeError("Could not download QuickApps from " + QUICKAPPS_URL)


def install(source=None, update=True, build=True):
    """Install or update picktures. Returns a process-style exit code."""
    override = source or os.environ.get("GHOST_QUICKAPPS_SOURCE")
    if override:
        location = Path(override).expanduser().resolve()
        if not (location / "picktures/install.sh").is_file():
            print("Not a QuickApps checkout: " + str(location), file=sys.stderr)
            return 1
    else:
        location = quickapps_path()
        try:
            sync_quickapps(location, update=update)
        except RuntimeError as error:
            print(str(error), file=sys.stderr)
            return 1
    script = location / "picktures/install.sh"
    if not script.is_file():
        print("QuickApps is missing picktures/install.sh: " + str(script), file=sys.stderr)
        return 1
    command = ["bash", str(script)]
    if not build:
        command.append("--no-build")
    # Let Cargo's progress reach the caller/log and keep its exit status.
    result = subprocess.run(command, check=False)
    if result.returncode:
        return result.returncode
    print("picktures is ready in " + str(Path.home() / ".local/bin/picktures"))
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, help="use an existing QuickApps checkout")
    parser.add_argument("--no-update", action="store_true", help="do not pull the managed QuickApps clone")
    parser.add_argument("--no-build", action="store_true", help="install the existing picktures release binary")
    args = parser.parse_args()
    return install(args.source, update=not args.no_update, build=not args.no_build)


if __name__ == "__main__":
    raise SystemExit(main())
