<h1 align="center">Frieren-windots</h1>

<p align="center">pastel pink Frieren theme for normal Windows 11, no tiling window manager</p>

![pink bar on top of the Frieren wallpaper](assets/desktop.webp)

## What's in it

| | |
|---|---|
| Bar | [YASB](https://github.com/amnweb/yasb) 2.1.0. Open apps, CPU, GPU, music in the middle, tray, volume, clock. The heart opens Start |
| Taskbar | hidden with [THide](https://github.com/amnweb/thide) |
| Launcher | [Flow Launcher](https://github.com/Flow-Launcher/Flow.Launcher) + Everything, `Alt` + `Space` |
| Start menu, notifications | pink, through [Windhawk](https://github.com/ramensoftware/windhawk) |
| Windows | 10px gaps and round corners when maximised or snapped, pink accent, light mode |
| Wallpapers | five, switch them from the bar |

## Install

1. [Download the zip](https://github.com/ejb231/Frieren-windots/archive/refs/heads/main.zip) and unpack it somewhere it can stay.
2. Run `Install.cmd`, pick a wallpaper and press **Install**.
3. Get these four in Windhawk, then press **Load settings** in the installer:
   - Windows 11 Start Menu Styler
   - Windows 11 Notification Center Styler
   - Maximized Window Margins
   - Custom Window Corner Radius. It hooks `dwm.exe`, so skip it if you play Valorant or League
4. Restart.

![the installer, with five wallpapers to pick from](assets/installer.webp)

Run `Install.cmd` again to repair it, change the wallpaper or remove it. Removing puts back the configs, colours and wallpaper you had.

Without the window:

```powershell
powershell -ExecutionPolicy Bypass -File setup\install.ps1 -Run
powershell -ExecutionPolicy Bypass -File setup\install.ps1 -Remove
```

## Changing things

| | |
|---|---|
| `~/.config/yasb` | the bar |
| `setup/theme` | colours, wallpapers, Flow theme. Run `Install.cmd` again after editing |
| `setup/windhawk` | gaps, corner size, Start menu and notification colours. **Load settings** applies them |

## Thanks

- [YASB](https://github.com/amnweb/yasb) theme "Simple Floating Widgets" by elrondforwin, which the bar is based on
- Sakura by Misterio77 for the colours
- m417z and Mário Barbosa for the Windhawk mods
- Wallpapers from Wallhaven: [sunset](https://wallhaven.cc/w/x629ml), [pink cosmos](https://wallhaven.cc/w/lyk3zy), [flower crown](https://wallhaven.cc/w/5yz361), [purple dusk](https://wallhaven.cc/w/9ozlpk), [feet in the water](https://wallhaven.cc/w/yxz83x)
