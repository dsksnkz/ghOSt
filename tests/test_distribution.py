"""The safe installer must ship every runtime file, without activating it."""
import json
import os
import pty
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

REPOSITORY = Path(__file__).resolve().parents[1]
SOURCE = REPOSITORY / "config/quickshell/ghost-bar"


class DistributionTests(unittest.TestCase):
    def test_complete_isolated_install(self):
        with tempfile.TemporaryDirectory(prefix="ghost-install-test-") as directory:
            root = Path(directory)
            target = root / "stage/ghost-bar"
            environment = dict(os.environ)
            environment.update(
                XDG_CONFIG_HOME=str(root / "config"),
                XDG_DATA_HOME=str(root / "data"),
                XDG_STATE_HOME=str(root / "state"),
            )
            subprocess.run(
                ["python3", str(REPOSITORY / "scripts/install.py"), "--stage-dir", str(target)],
                env=environment,
                check=True,
                capture_output=True,
            )
            for source in SOURCE.rglob("*"):
                if source.is_file() and "__pycache__" not in source.parts:
                    installed = target / source.relative_to(SOURCE)
                    self.assertEqual(source.read_bytes(), installed.read_bytes(), str(source))
            self.assertFalse((root / "config").exists(), "Staging changed active configuration")

    def test_activation_bundles_shell_config_and_restores_it(self):
        """Everything runs in a throwaway HOME with fake sudo, pacman and quickshell."""
        with tempfile.TemporaryDirectory(prefix="ghost-activate-test-") as directory:
            root = Path(directory)
            home, bin_dir = root / "home", root / "bin"
            config = home / ".config"
            (config / "hypr/config").mkdir(parents=True)
            bin_dir.mkdir()
            calls = root / "calls"
            for name in ("sudo", "pacman", "quickshell"):
                fake = bin_dir / name
                fake.write_text('#!/bin/sh\necho "$0 $*" >> "%s"\n' % calls)
                fake.chmod(0o755)
            (config / "hypr/config/autostart.lua").write_text("-- autostart\n")
            (config / "hypr/hyprland.lua").write_text("-- hyprland\n")
            (home / ".bashrc").write_text("# mine\n")
            environment = {"HOME": str(home), "PATH": str(bin_dir), "XDG_CONFIG_HOME": str(config),
                           "XDG_DATA_HOME": str(home / ".local/share"), "XDG_STATE_HOME": str(home / ".local/state")}
            script = str(REPOSITORY / "scripts/install.py")
            subprocess.run([sys.executable, script, "--activate", "--no-start"], env=environment, check=True, capture_output=True)
            log = calls.read_text()
            self.assertIn("pacman -S --needed fastfetch cava fish", log)
            self.assertIn("ghOSt", (home / ".bashrc").read_text())
            fastfetch = (config / "fastfetch/config.jsonc").read_text()
            self.assertIn(str(home), fastfetch)
            self.assertNotIn("/home/matte", fastfetch)
            self.assertNotIn("@HOME@", fastfetch)
            self.assertTrue((config / "fish/config.fish").exists() and (config / "cava/config").exists())
            self.assertIn("fish_add_path -g $HOME/.local/bin", (config / "fish/config.fish").read_text())
            self.assertTrue((config / "fastfetch/ascii/ghost.txt").exists())
            self.assertTrue((config / "fastfetch/root.png").exists())
            self.assertIn("ghost-animations.lua", (config / "hypr/hyprland.lua").read_text())
            self.assertTrue((config / "hypr/ghost-animations.lua").exists())
            self.assertIn("ghost-switcher.lua", (config / "hypr/hyprland.lua").read_text())
            command = home / ".local/bin/ghost"
            self.assertTrue(os.access(command, os.X_OK))
            subprocess.run([sys.executable, script, "--restore"], env=environment, check=True, capture_output=True)
            self.assertEqual((home / ".bashrc").read_text(), "# mine\n")
            self.assertEqual((config / "hypr/hyprland.lua").read_text(), "-- hyprland\n")
            self.assertFalse((config / "fastfetch/config.jsonc").exists())
            self.assertFalse((config / "hypr/ghost-animations.lua").exists())
            self.assertFalse(command.exists())

    def run_package_step(self, helpers):
        with tempfile.TemporaryDirectory(prefix="ghost-packages-test-") as directory:
            root = Path(directory)
            home, bin_dir = root / "home", root / "bin"
            home.mkdir()
            bin_dir.mkdir()
            calls = root / "calls"
            for name in ("sudo", "pacman", "quickshell") + helpers:
                fake = bin_dir / name
                fake.write_text('#!/bin/sh\necho "%s $*" >> "%s"\n' % (name, calls))
                fake.chmod(0o755)
            environment = {"HOME": str(home), "PATH": str(bin_dir)}
            result = subprocess.run([sys.executable, str(REPOSITORY / "scripts/install.py"), "--activate", "--no-start"],
                                    env=environment, check=True, capture_output=True, text=True)
            return calls.read_text(), result.stdout

    def test_aur_packages_never_reach_pacman(self):
        calls, _ = self.run_package_step(("yay",))
        pacman = next(line for line in calls.splitlines() if line.startswith("sudo pacman"))
        self.assertNotIn("crunchycleaner", pacman)
        self.assertIn("yay -S --needed crunchycleaner-bin", calls)
        self.assertNotIn("clipse", calls)

    def test_aur_packages_are_listed_without_a_helper(self):
        calls, output = self.run_package_step(())
        self.assertNotIn("crunchycleaner", calls)
        self.assertIn("Install these from the AUR: crunchycleaner-bin", output)
        self.assertNotIn("clipse", output)

    def activate(self, root, home):
        bin_dir = root / "bin"
        bin_dir.mkdir()
        for name in ("sudo", "pacman", "quickshell"):
            fake = bin_dir / name
            fake.write_text("#!/bin/sh\nexit 0\n")
            fake.chmod(0o755)
        config = home / ".config"
        environment = {"HOME": str(home), "PATH": str(bin_dir), "XDG_CONFIG_HOME": str(config),
                       "XDG_DATA_HOME": str(home / ".local/share"), "XDG_STATE_HOME": str(home / ".local/state")}
        script = str(REPOSITORY / "scripts/install.py")
        subprocess.run([sys.executable, script, "--activate", "--no-start"], env=environment, check=True, capture_output=True)
        return lambda: subprocess.run([sys.executable, script, "--restore"], env=environment, check=True, capture_output=True)

    def test_activation_on_a_stock_config(self):
        with tempfile.TemporaryDirectory(prefix="ghost-stock-test-") as directory:
            root = Path(directory)
            home = root / "home"
            main = home / ".config/hypr/hyprland.lua"
            main.parent.mkdir(parents=True)
            main.write_text("-- stock\nhl.config({ autogenerated = true })\n")
            restore = self.activate(root, home)
            text = main.read_text()
            for expected in ("ghost-bar", "ghost-keys.lua", "ghost-recovery.lua", "ghost-settings"):
                self.assertIn(expected, text)
            self.assertNotIn("autogenerated = true", text)
            launcher = (home / ".local/bin/ghost-bar").read_text()
            self.assertIn("ghost", launcher)
            self.assertIn("start", launcher)
            restore()
            self.assertEqual(main.read_text(), "-- stock\nhl.config({ autogenerated = true })\n")
            self.assertFalse((home / ".config/hypr/ghost-keys.lua").exists())

    def test_reinstall_replaces_the_code_and_duplicates_nothing(self):
        with tempfile.TemporaryDirectory(prefix="ghost-again-test-") as directory:
            root = Path(directory)
            home = root / "home"
            main = home / ".config/hypr/hyprland.lua"
            main.parent.mkdir(parents=True)
            main.write_text("-- stock\n")
            self.activate(root, home)
            first = main.read_text()
            target = home / ".config/quickshell/ghost-bar"
            (target / "removed-upstream.qml").write_text("old")
            bin_dir = root / "bin"
            environment = {"HOME": str(home), "PATH": str(bin_dir), "XDG_CONFIG_HOME": str(home / ".config"),
                           "XDG_DATA_HOME": str(home / ".local/share"), "XDG_STATE_HOME": str(home / ".local/state")}
            for _ in range(2):
                subprocess.run([sys.executable, str(REPOSITORY / "scripts/install.py"), "--activate", "--no-start"],
                               env=environment, check=True, capture_output=True)
            self.assertFalse((target / "removed-upstream.qml").exists())
            self.assertEqual(main.read_text(), first)
            self.assertEqual(first.count("ghost-keys.lua"), 1)
            self.assertEqual(first.count("-- ghOSt top bar"), 1)
            self.assertLessEqual(len(list((home / ".local/state/ghost/backups").glob("intro-*"))), 2)

    def test_stock_install_sets_the_shortcuts_and_wallpaper(self):
        with tempfile.TemporaryDirectory(prefix="ghost-defaults-test-") as directory:
            root = Path(directory)
            home = root / "home"
            main = home / ".config/hypr/hyprland.lua"
            main.parent.mkdir(parents=True)
            main.write_text("-- stock\n")
            restore = self.activate(root, home)
            keys = (home / ".config/hypr/ghost-keys.lua").read_text()
            self.assertIn("ghost-settings.lua", main.read_text())
            look = (home / ".config/hypr/ghost-settings.lua").read_text()
            for setting in ("border_size = 0", "gaps_out = 6", "rounding = 12"):
                self.assertIn(setting, look)
            self.assertNotIn("ghost-clipse", look)
            self.assertNotIn("fcitx", look)
            for key in ("SUPER + W", "SUPER + Q", "SUPER + S", "SUPER + E", "SUPER + F", "SUPER + SHIFT + M"):
                self.assertIn(key, keys)
            self.assertNotIn("/home/matte", keys)
            self.assertIn("shell /usr/bin/fish", (home / ".config/kitty/kitty.conf").read_text())
            self.assertTrue((home / ".config/kitty/colors.conf").exists())
            self.assertIn("adw-gtk3-dark", (home / ".config/gtk-3.0/settings.ini").read_text())
            self.assertTrue((home / ".config/gtk-4.0/tempered-colors.css").exists())
            wallpaper = home / ".local/share/ghost/wallpaper.webp"
            self.assertTrue(wallpaper.exists())
            settings = json.loads((home / ".config/ghost/settings.json").read_text())
            self.assertEqual(settings["wallpaper"], str(wallpaper))
            restore()
            self.assertFalse(wallpaper.exists())
            self.assertFalse((home / ".config/ghost/settings.json").exists())

    def test_intro_opens_once_until_the_next_install(self):
        with tempfile.TemporaryDirectory(prefix="ghost-intro-test-") as directory:
            root = Path(directory)
            (root / "run").mkdir()
            fake = root / "quickshell"
            fake.write_text('#!/bin/bash\necho "$*" >> "%s/calls"\n' % root)
            fake.chmod(0o755)
            environment = dict(os.environ, PATH=f"{root}:/usr/bin:/bin", XDG_RUNTIME_DIR=str(root / "run"),
                               XDG_STATE_HOME=str(root / "state"))
            for _ in range(2):
                subprocess.run([str(REPOSITORY / "config/bin/ghost"), "intro"], env=environment, check=True, timeout=10)
            self.assertEqual((root / "calls").read_text().splitlines(), ["ipc -c ghost-bar call bar intro"])
            self.assertIn('" intro"', (REPOSITORY / "config/hypr/ghost-keys.lua").read_text())

    def test_a_chosen_wallpaper_survives_install(self):
        with tempfile.TemporaryDirectory(prefix="ghost-chosen-test-") as directory:
            root = Path(directory)
            home = root / "home"
            main = home / ".config/hypr/hyprland.lua"
            main.parent.mkdir(parents=True)
            main.write_text("-- stock\n")
            settings = home / ".config/ghost/settings.json"
            settings.parent.mkdir(parents=True)
            settings.write_text('{"wallpaper": "/picked.png"}')
            self.activate(root, home)
            self.assertEqual(json.loads(settings.read_text())["wallpaper"], "/picked.png")

    def test_interactive_screen_prints_a_bar_and_never_reboots_on_no(self):
        with tempfile.TemporaryDirectory(prefix="ghost-screen-test-") as directory:
            root = Path(directory)
            home, bin_dir = root / "home", root / "bin"
            (home / ".config/hypr").mkdir(parents=True)
            (home / ".config/hypr/hyprland.lua").write_text("-- stock\n")
            bin_dir.mkdir()
            for name, body in (("sudo", 'echo "sudo $*" >> "%s/calls"; case "$*" in *pacman*) echo "(1/2) installing a"; echo "(2/2) installing b";; esac' % root),
                               ("yay", 'echo "yay $*" >> "%s/calls"' % root), ("quickshell", "true"), ("clear", "true"),
                               ("systemctl", 'echo "systemctl $*" >> "%s/calls"' % root)):
                fake = bin_dir / name
                fake.write_text("#!/bin/bash\n" + body + "\n")
                fake.chmod(0o755)
            # Only these commands exist, so every package counts as missing.
            for name in ("bash", "python3", "dirname", "cat"):
                (bin_dir / name).symlink_to(shutil.which(name))
            (bin_dir / "pacman").symlink_to(bin_dir / "quickshell")
            quickapps = root / "QuickApps/picktures"
            quickapps.mkdir(parents=True)
            picktures_install = quickapps / "install.sh"
            picktures_install.write_text("#!/bin/sh\nprintf 'binary\\n' > \"$HOME/.local/bin/picktures\"\n")
            picktures_install.chmod(0o755)
            environment = {"HOME": str(home), "PATH": str(bin_dir), "TERM": "xterm",
                           "XDG_CONFIG_HOME": str(home / ".config"), "XDG_DATA_HOME": str(home / ".local/share"),
                           "XDG_STATE_HOME": str(home / ".local/state"), "GHOST_QUICKAPPS_SOURCE": str(root / "QuickApps")}
            def screen(answers):
                leader, follower = pty.openpty()
                process = subprocess.Popen([str(REPOSITORY / "install.sh")], env=environment, stdin=follower,
                                           stdout=follower, stderr=follower, close_fds=True)
                os.close(follower)
                output = b""
                for answer in answers:
                    while not output.endswith(b"[Y/n] "):
                        output += os.read(leader, 4096)
                    os.write(leader, answer.encode() + b"\n")
                    output += os.read(leader, 4096)
                try:
                    while True:
                        output += os.read(leader, 4096)
                except OSError:
                    pass
                process.wait(timeout=30)
                os.close(leader)
                return output.decode(errors="replace")
            declined = screen(["n"])
            self.assertIn("/___/", declined)
            self.assertIn("Nothing was changed", declined)
            self.assertFalse((home / ".config/quickshell/ghost-bar").exists())
            # Enter accepts every default: install, picktures, and the final prompt.
            defaults = screen(["", "", "n"])
            self.assertIn("100%", defaults)
            self.assertIn("ghOSt installed", defaults)
            self.assertIn("Installing picktures", defaults)
            self.assertNotIn("systemctl reboot", (root / "calls").read_text())
            installed = screen(["y", "n", "n"])
            self.assertIn("100%", installed)
            self.assertIn("ghOSt installed", installed)
            self.assertIn("picktures", installed)
            self.assertNotIn("Downloads", installed)
            calls = (root / "calls").read_text()
            self.assertIn("--noconfirm", calls)
            self.assertNotIn("systemctl reboot", calls)
            screen(["", "n", ""])
            self.assertIn("systemctl reboot", (root / "calls").read_text())

    def test_optional_picktures_install_and_restore(self):
        with tempfile.TemporaryDirectory(prefix="ghost-picktures-test-") as directory:
            root = Path(directory)
            home, bin_dir = root / "home", root / "bin"
            bin_dir.mkdir()
            for name in ("sudo", "pacman", "quickshell"):
                fake = bin_dir / name
                fake.write_text("#!/bin/sh\nexit 0\n")
                fake.chmod(0o755)
            quickapps = root / "QuickApps/picktures"
            quickapps.mkdir(parents=True)
            script = quickapps / "install.sh"
            script.write_text("""#!/bin/sh
set -e
prefix="$HOME/.local"
data="${XDG_DATA_HOME:-$HOME/.local/share}"
mkdir -p "$prefix/bin" "$data/applications" "$data/icons/hicolor/256x256/apps" "$data/icons/hicolor/scalable/apps"
printf 'binary\\n' > "$prefix/bin/picktures"; chmod +x "$prefix/bin/picktures"
printf 'desktop\\n' > "$data/applications/picktures.desktop"
printf 'icon\\n' > "$data/icons/hicolor/256x256/apps/picktures.png"
printf 'svg\\n' > "$data/icons/hicolor/scalable/apps/picktures.svg"
""")
            script.chmod(0o755)
            env = {"HOME": str(home), "PATH": str(bin_dir) + ":/usr/bin:/bin",
                   "XDG_CONFIG_HOME": str(home / ".config"), "XDG_DATA_HOME": str(home / ".local/share"),
                   "XDG_STATE_HOME": str(home / ".local/state"), "GHOST_QUICKAPPS_SOURCE": str(root / "QuickApps")}
            install = str(REPOSITORY / "scripts/install.py")
            subprocess.run([sys.executable, install, "--activate", "--no-start", "--no-packages", "--picktures"],
                           env=env, check=True, capture_output=True)
            self.assertEqual((home / ".local/bin/picktures").read_text(), "binary\n")
            self.assertTrue((home / ".local/share/applications/picktures.desktop").is_file())
            record = json.loads((home / ".local/state/ghost/install.json").read_text())
            self.assertTrue(record["picktures"])
            # Updating picktures afterwards must not block restoring the shell.
            (home / ".local/bin/picktures").write_text("newer binary\n")
            subprocess.run([sys.executable, install, "--restore"], env=env, check=True, capture_output=True)
            self.assertFalse((home / ".local/bin/picktures").exists())
            self.assertFalse((home / ".local/share/applications/picktures.desktop").exists())

    def test_activation_without_any_config_and_restore_removes_it(self):
        with tempfile.TemporaryDirectory(prefix="ghost-empty-test-") as directory:
            root = Path(directory)
            home = root / "home"
            home.mkdir()
            restore = self.activate(root, home)
            main = home / ".config/hypr/hyprland.lua"
            self.assertIn("ghost-bar", main.read_text())
            restore()
            self.assertFalse(main.exists())

    def test_activation_keeps_existing_ghost_shortcuts(self):
        with tempfile.TemporaryDirectory(prefix="ghost-keys-test-") as directory:
            root = Path(directory)
            home = root / "home"
            hypr = home / ".config/hypr"
            (hypr / "config").mkdir(parents=True)
            (hypr / "hyprland.lua").write_text("-- main\n")
            (hypr / "config/autostart.lua").write_text("-- autostart\n")
            keys = 'hl.bind("SUPER + Space", hl.dsp.exec_cmd("quickshell ipc -c ghost-bar call bar toggle launcher"))\n'
            (hypr / "config/keybinds.lua").write_text(keys)
            self.activate(root, home)
            self.assertNotIn("ghost-keys.lua", (hypr / "hyprland.lua").read_text())
            self.assertNotIn("ghost-settings.lua", (hypr / "hyprland.lua").read_text())
            self.assertFalse((home / ".config/gtk-4.0/settings.ini").exists())
            self.assertEqual((hypr / "config/keybinds.lua").read_text(), keys)
            self.assertNotIn("awww-daemon", (hypr / "config/autostart.lua").read_text())

    def supervise_with(self, root, script):
        """Runs `ghost supervise` against a fake quickshell and a live fake Hyprland."""
        (root / "run").mkdir()
        for name, body in (("quickshell", script), ("sleep", "#!/bin/sh\nexit 0\n"),
                           ("hyprctl", '#!/bin/sh\n[ "$1" = monitors ] && echo "Monitor HDMI-A-1 (ID 0):"\nexit 0\n')):
            fake = root / name
            fake.write_text(body)
            fake.chmod(0o755)
        environment = dict(os.environ, PATH=f"{root}:/usr/bin:/bin", XDG_RUNTIME_DIR=str(root / "run"),
                           XDG_STATE_HOME=str(root / "state"))
        subprocess.run([str(REPOSITORY / "config/bin/ghost"), "supervise"], env=environment, check=True, timeout=20)
        return (root / "runs").read_text().splitlines()

    def test_supervisor_restarts_after_any_unrequested_exit(self):
        with tempfile.TemporaryDirectory(prefix="ghost-supervise-test-") as directory:
            root = Path(directory)
            # Crash, clean exit nobody asked for, then a requested stop.
            runs = self.supervise_with(root, """#!/bin/bash
echo run >> "%s/runs"
case "$(wc -l < "%s/runs")" in
    1) exit 139 ;;
    2) exit 0 ;;
    *) echo "INFO: Exiting due to IPC request."; exit 0 ;;
esac
""" % (root, root))
            self.assertEqual(len(runs), 3)
            log = (root / "state/ghost/shell-restarts.log").read_text()
            self.assertIn("exit 139", log)
            self.assertIn("exit 0", log)

    @unittest.skipUnless(Path("/etc/pam.d/hyprlock").exists(), "needs the hyprlock PAM service")
    def test_lock_client_returns_after_a_crash(self):
        with tempfile.TemporaryDirectory(prefix="ghost-lock-test-") as directory:
            root = Path(directory)
            (root / "run").mkdir()
            for name, body in (("quickshell", """#!/bin/bash
echo "$*" >> "%s/runs"
[ "$(wc -l < "%s/runs")" -ge 3 ] && exit 0
exit 139
""" % (root, root)), ("sleep", "#!/bin/sh\nexit 0\n"), ("hyprctl", "#!/bin/sh\nexit 0\n")):
                fake = root / name
                fake.write_text(body)
                fake.chmod(0o755)
            environment = dict(os.environ, PATH=f"{root}:/usr/bin:/bin", XDG_RUNTIME_DIR=str(root / "run"))
            result = subprocess.run([str(REPOSITORY / "config/bin/ghost"), "lock"], env=environment, timeout=20)
            self.assertEqual(result.returncode, 0)
            self.assertEqual(len((root / "runs").read_text().splitlines()), 3)

    def test_ghost_shell_waits_for_exit_then_restarts(self):
        """Uses a fake quickshell: the old instance takes two checks to exit."""
        with tempfile.TemporaryDirectory(prefix="ghost-command-test-") as directory:
            root = Path(directory)
            fake = root / "quickshell"
            fake.write_text("""#!/bin/bash
echo "$*" >> "%s/calls"
count="%s/checks"
if [ "$1" = list ]; then
    echo x >> "$count"
    [ "$(wc -l < "$count")" -ge 3 ] && echo "No running instances." || echo "Instance abc"
fi
exit 0
""" % (root, root))
            fake.chmod(0o755)
            environment = dict(os.environ, PATH=f"{root}:/usr/bin:/bin")
            result = subprocess.run([str(REPOSITORY / "config/bin/ghost"), "shell"], env=environment,
                                    capture_output=True, text=True, timeout=10)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("restarted", result.stdout)
            calls = (root / "calls").read_text().splitlines()
            self.assertEqual(calls[:2], ["kill -c MacShell", "kill -c ghost-bar"])
            self.assertIn("ipc -c ghost-bar call bar status", calls[1:])
            usage = subprocess.run([str(REPOSITORY / "config/bin/ghost"), "other"], env=environment,
                                   capture_output=True, text=True, timeout=10)
            self.assertEqual(usage.returncode, 2)
            self.assertIn("ghost shell", usage.stderr)


class LoginScreenTests(unittest.TestCase):
    """The installer sets up the ghOSt SDDM theme; system paths go to a temporary root."""

    def test_install_sets_the_theme_and_restore_removes_it(self):
        with tempfile.TemporaryDirectory(prefix="ghost-sddm-test-") as directory:
            root = Path(directory)
            home, system, bin_dir = root / "home", root / "system", root / "bin"
            (home / ".config/hypr").mkdir(parents=True)
            bin_dir.mkdir()
            for name in ("sudo", "pacman", "quickshell", "sddm"):
                (bin_dir / name).write_text("#!/bin/sh\nexit 0\n")
                (bin_dir / name).chmod(0o755)
            environment = {"HOME": str(home), "PATH": str(bin_dir) + ":/usr/bin", "XDG_CONFIG_HOME": str(home / ".config"),
                           "XDG_DATA_HOME": str(home / ".local/share"), "XDG_STATE_HOME": str(home / ".local/state"),
                           "GHOST_SDDM_ROOT": str(system)}
            script = str(REPOSITORY / "scripts/install.py")
            subprocess.run([sys.executable, script, "--activate", "--no-start", "--no-packages"], env=environment,
                           check=True, capture_output=True)
            self.assertTrue((system / "usr/share/sddm/themes/ghost/Main.qml").is_file())
            self.assertIn("Current=ghost", (system / "etc/sddm.conf.d/99-ghost.conf").read_text())
            subprocess.run([sys.executable, script, "--restore"], env=environment, check=True, capture_output=True)
            self.assertFalse((system / "etc/sddm.conf.d/99-ghost.conf").exists())
            self.assertFalse((system / "usr/share/sddm/themes/ghost").exists())

    def test_no_sddm_leaves_the_login_screen(self):
        with tempfile.TemporaryDirectory(prefix="ghost-sddm-test-") as directory:
            root = Path(directory)
            home, system, bin_dir = root / "home", root / "system", root / "bin"
            (home / ".config/hypr").mkdir(parents=True)
            bin_dir.mkdir()
            for name in ("sudo", "pacman", "quickshell", "sddm"):
                (bin_dir / name).write_text("#!/bin/sh\nexit 0\n")
                (bin_dir / name).chmod(0o755)
            environment = {"HOME": str(home), "PATH": str(bin_dir) + ":/usr/bin", "XDG_CONFIG_HOME": str(home / ".config"),
                           "XDG_DATA_HOME": str(home / ".local/share"), "XDG_STATE_HOME": str(home / ".local/state"),
                           "GHOST_SDDM_ROOT": str(system)}
            subprocess.run([sys.executable, str(REPOSITORY / "scripts/install.py"), "--activate", "--no-start",
                            "--no-packages", "--no-sddm"], env=environment, check=True, capture_output=True)
            self.assertFalse(system.exists())


class UpdateTests(unittest.TestCase):
    """ghost update against a local stand-in for GitHub; the installer is a stub."""

    def setUp(self):
        self.directory = tempfile.TemporaryDirectory(prefix="ghost-update-test-")
        root = Path(self.directory.name)
        self.home = root / "home"
        self.origin = root / "origin.git"
        self.source = root / "source"
        git = {"GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@t", "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@t"}
        self.env = {**os.environ, **git, "HOME": str(self.home), "XDG_STATE_HOME": str(self.home / ".local/state"),
                    "XDG_DATA_HOME": str(self.home / ".local/share"), "XDG_RUNTIME_DIR": str(root)}
        subprocess.run(["git", "init", "-q", "--bare", "-b", "main", str(self.origin)], check=True)
        subprocess.run(["git", "clone", "-q", str(self.origin), str(self.source)], check=True, env=self.env, capture_output=True)
        (self.source / "scripts").mkdir()
        # Records how it was called instead of installing anything.
        (self.source / "scripts/install.py").write_text(
            "import sys, pathlib\n"
            "if '--list-missing' in sys.argv: raise SystemExit(0)\n"
            "pathlib.Path(sys.argv[0]).with_name('ran').write_text(' '.join(sys.argv[1:]))\n")
        self.commit("Ship one")
        self.installed = self.head()
        state = self.home / ".local/state/ghost"
        state.mkdir(parents=True)
        (state / "install.json").write_text(json.dumps({"source": str(self.source), "commit": self.installed}))

    def tearDown(self):
        self.directory.cleanup()

    def commit(self, message):
        (self.source / "change").write_text(message)
        subprocess.run(["git", "-C", str(self.source), "add", "-A"], check=True)
        subprocess.run(["git", "-C", str(self.source), "commit", "-qm", message], check=True, env=self.env)
        subprocess.run(["git", "-C", str(self.source), "push", "-q", "origin", "HEAD:main"], check=True, env=self.env)

    def head(self):
        return subprocess.run(["git", "-C", str(self.source), "rev-parse", "HEAD"], check=True, capture_output=True, text=True).stdout.strip()

    def update(self, answer):
        return subprocess.run([str(REPOSITORY / "config/bin/ghost"), "update"], input=answer, env=self.env,
                              capture_output=True, text=True)

    def test_up_to_date_changes_nothing(self):
        result = self.update("")
        self.assertEqual(result.returncode, 0)
        self.assertIn("ghOSt is up to date", result.stdout)
        self.assertFalse((self.source / "scripts/ran").exists())

    def advance_remote(self, message):
        subprocess.run(["git", "-C", str(self.source), "reset", "-q", "--hard", self.installed], check=True)
        other = Path(self.directory.name) / "other"
        subprocess.run(["git", "clone", "-q", str(self.origin), str(other)], check=True, env=self.env)
        (other / "new").write_text("x")
        subprocess.run(["git", "-C", str(other), "add", "-A"], check=True)
        subprocess.run(["git", "-C", str(other), "commit", "-qm", message], check=True, env=self.env)
        subprocess.run(["git", "-C", str(other), "push", "-q"], check=True, env=self.env)

    def test_lists_new_changes_and_declining_changes_nothing(self):
        self.advance_remote("Add a feature")
        result = self.update("n\n")
        self.assertIn("1 new changes:", result.stdout)
        self.assertIn("Add a feature", result.stdout)
        self.assertIn("Nothing was changed.", result.stdout)
        self.assertEqual(self.head(), self.installed)
        self.assertFalse((self.source / "scripts/ran").exists())
        result = self.update("y\nn\n")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertNotEqual(self.head(), self.installed)
        self.assertEqual((self.source / "scripts/ran").read_text(), "--activate --update --progress")

    def test_default_enter_updates_ghost_and_picktures(self):
        self.advance_remote("Add a feature")
        result = self.update("\n\n")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertNotEqual(self.head(), self.installed)
        self.assertEqual((self.source / "scripts/ran").read_text(), "--activate --update --progress --picktures")

    def test_update_can_install_picktures(self):
        self.advance_remote("Add picktures support")
        result = self.update("y\ny\n")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.source / "scripts/ran").read_text(), "--activate --update --progress --picktures")

    def test_up_to_date_update_refreshes_installed_picktures(self):
        (self.source / "scripts/install_picktures.py").write_text(
            "from pathlib import Path\nPath(__file__).with_name('picktures-ran').write_text('yes')\n")
        manifest = self.home / ".local/state/ghost/install.json"
        value = json.loads(manifest.read_text())
        value["picktures"] = True
        manifest.write_text(json.dumps(value))
        result = self.update("")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Updating picktures", result.stdout)
        self.assertTrue((self.source / "scripts/picktures-ran").exists())

    def test_local_edits_block_the_update(self):
        subprocess.run(["git", "-C", str(self.source), "reset", "-q", "--hard", self.installed], check=True)
        self.commit("Remote change")
        subprocess.run(["git", "-C", str(self.source), "reset", "-q", "--hard", self.installed], check=True)
        (self.source / "change").write_text("edited")
        result = self.update("y\n")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("has local changes", result.stderr)
        self.assertEqual((self.source / "change").read_text(), "edited")


if __name__ == "__main__":
    unittest.main()
