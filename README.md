# live-wallpaper-ubuntu

A lightweight bash script that turns any video file into a live, animated desktop wallpaper on Ubuntu (X11 + GNOME/Mutter). Built on top of `xwinwrap` and `mpv`, with playback speed control and clean start/stop management.

![platform](https://img.shields.io/badge/platform-Ubuntu%20%7C%20Debian-orange)
![session](https://img.shields.io/badge/session-X11%20only-blue)
![license](https://img.shields.io/badge/license-MIT-green)

## Features

- Loops any video file as your desktop background
- Auto-installs missing dependencies (`mpv`, `wmctrl`, `socat`, `xprop`, build tools)
- Auto-builds and installs `xwinwrap` from source if it's not already available
- Removes the window title bar automatically so the video fills the desktop cleanly
- Live playback speed control — speed up or slow down without restarting
- Simple `start` / `stop` / `restart` / `status` interface with PID tracking, so it won't leave orphaned processes behind

## Requirements

- Ubuntu or another Debian-based distro (uses `apt`)
- **X11 session** — this does not work on Wayland, since `xwinwrap` relies on X11 window overrides that Wayland compositors don't support. Check your session type with:
  ```bash
  echo $XDG_SESSION_TYPE
  ```
  If it prints `wayland`, log out and switch to "Ubuntu on Xorg" from the login screen's session picker before using this script.
- GNOME/Mutter (tested) or another compositor that respects Motif WM hints for decoration removal

## Installation

```bash
git clone https://github.com/LUC-I-FER/live-wallpaper-ubuntu.git
cd live-wallpaper-ubuntu
chmod +x wallpaper.sh
```

No manual dependency installation needed — the script handles that on first run.

## Usage

```bash
./wallpaper.sh start /path/to/video.mp4          # start with default speed (1.0x)
./wallpaper.sh start /path/to/video.mp4 1.5      # start at 1.5x speed
./wallpaper.sh speed 0.5                         # change speed of a running wallpaper, live
./wallpaper.sh restart /path/to/video.mp4         # stop and start again (e.g. to swap videos)
./wallpaper.sh status                            # check if it's currently running
./wallpaper.sh stop                              # stop the wallpaper
./wallpaper.sh deps                              # install/check dependencies without starting anything
```

The first `start` will trigger dependency checks and installs, which may prompt for your `sudo` password.

### Run on login (optional)

To have the wallpaper start automatically at login, add an entry via **Startup Applications** (`gnome-startup-applications`, install if missing) with the command:

```
/full/path/to/wallpaper.sh start /full/path/to/video.mp4
```

Use full absolute paths — startup scripts don't reliably resolve `~` or relative paths.

## How it works

- [`xwinwrap`](https://github.com/mmhobi7/xwinwrap) creates a borderless window pinned to the desktop layer
- `mpv` plays the video inside that window, decoded via hardware acceleration (`--hwdec=auto`) with `--panscan=1` to crop-to-fill the screen without distortion
- Motif WM hints are set on the window via `xprop` to strip the title bar GNOME would otherwise add
- `mpv`'s `--input-ipc-server` opens a local socket, letting the `speed` command adjust playback rate live via `socat` without restarting the video
- A PID file (`~/.wallpaper.pid`) tracks the running process for clean stop/restart behavior

## Known limitations

- **Wayland is not supported.** GNOME's default Wayland compositor (Mutter) doesn't implement the `wlr-layer-shell` protocol that Wayland-native alternatives like `mpvpaper` need, and `xwinwrap` is X11-only. If you're on Wayland, you'll need to switch to an X11 session.
- Higher-resolution or high-bitrate videos will use more CPU/GPU than a static wallpaper — enabling `--hwdec=auto` (already on by default in this script) helps significantly.
- Only tested on GNOME/Mutter. Other window managers may handle the borderless-window trick differently.

## License

MIT — see [LICENSE](LICENSE).
