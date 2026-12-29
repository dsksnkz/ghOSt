<h1 align="center">ghOSt</h1>

<p align="center">
  A monochrome desktop shell for Arch Linux and Hyprland, built with Quickshell.<br>
  <b>G</b>raphical <b>H</b>yprland <b>O</b>perating <b>S</b>ystem <b>T</b>oolkit
</p>

<p align="center">
  <a href="https://dsksnkz.github.io/ghOSt/">Website</a>
</p>

![The ghOSt desktop with the calendar open](site/assets/product/desktop.webp)

## The shell

**Top bar.** Desktops on the left, the clock in the middle, and Wi-Fi, Bluetooth, volume, battery and power on the right. The current track and a small spectrum show while music plays. The desktop counter turns like a drum of numbers, or becomes one dot per desktop where a two-lobed liquid bridge morphs between the old and new desktop; pick either under Settings → Shell → Desktop switcher. New screenshots leave a thumbnail in the rail for ten seconds, with a right-click menu to open, crop or delete the saved file. Right-hand icons answer the pointer with a flat macOS-style plate that settles in, presses down and stays lit while its menu is open.

![The ghOSt top bar](site/assets/product/rail.webp)

**Calendar.** Click the clock for the date, the weather, memory, storage and CPU meters, Wi-Fi, Bluetooth and battery summaries, and a sound panel with output and microphone levels, device switching and EasyEffects bypass and presets.

![The calendar panel](site/assets/product/calendar.webp)

**Menus.** Each top bar icon opens its own menu.

- **Wi-Fi**: nearby networks with link speed and signal, live upload and download, DNS, and sharing as a QR code.
- **Bluetooth**: paired and nearby devices, with AirPods battery for each bud and the case, and their listening modes.
- **Battery**: charge and drain rates, power profiles, a charge limit, and cycles, health and capacity.

![The Wi-Fi, Bluetooth and battery menus](site/assets/product/menus.webp)

**Power.** The power button blurs the screen and fans out lock, sleep, log out, restart and shut down from the corner.

![The power menu](site/assets/product/power.webp)

**Desktop switcher.** Super+Tab shows the current desktop with its neighbours tilted to either side, and the AI and Music workspaces below.

![The desktop switcher](site/assets/product/switcher.webp)

**Launcher, music and settings.** Super+Space searches your apps. The music player puts the artwork over a live spectrum. Settings holds wallpaper, sound, display and the rest in one window.

![The app launcher](site/assets/product/launcher.webp)

**Companion apps.** The installer offers [picktures](https://github.com/dsksnkz/QuickApps/tree/main/picktures), a fast image viewer from QuickApps, and `ghost update` keeps it up to date alongside the shell.

<table>
  <tr>
    <td width="50%"><img src="site/assets/product/settings.webp" alt="Settings"></td>
    <td width="50%"><img src="site/assets/product/media.webp" alt="Music player"></td>
  </tr>
</table>

**Lock and login.** A clock over your wallpaper; any key brings up the password field. A matching login screen is included.

![The ghOSt login screen](site/assets/product/login.webp)

## Install

```sh
git clone https://github.com/dsksnkz/ghOSt.git
cd ghOSt
./install.sh
```

The installer also asks whether to add the optional `picktures` image viewer from [QuickApps](https://github.com/dsksnkz/QuickApps). Pass `--picktures` to `./install.sh` for an unattended install, and `ghost update` updates it with the shell.

<p align="center"><sub>Designed in Figma by dsksnkz. Code written with AI. Screens show sample data.</sub></p>
