#!/bin/bash

# Live wallpaper controller for Ubuntu (X11 + GNOME)
# Usage: ./wallpaper.sh start [path/to/video.mp4] [speed]
#        ./wallpaper.sh stop
#        ./wallpaper.sh restart [path/to/video.mp4] [speed]
#        ./wallpaper.sh status
#        ./wallpaper.sh speed <value>
#        ./wallpaper.sh deps

PIDFILE="$HOME/.wallpaper.pid"
SOCKFILE="/tmp/wallpaper-mpv.sock"
DEFAULT_VIDEO="$HOME/Downloads/wallpaper_video_001.mp4"
DEFAULT_SPEED="1.0"
BUILD_DIR="$HOME/.local/share/wallpaper-script/xwinwrap-src"

check_dependencies() {
    local missing_apt=()
    local need_xwinwrap=0

    command -v mpv >/dev/null 2>&1 || missing_apt+=("mpv" "libmpv-dev")
    command -v wmctrl >/dev/null 2>&1 || missing_apt+=("wmctrl")
    command -v socat >/dev/null 2>&1 || missing_apt+=("socat")
    command -v xprop >/dev/null 2>&1 || missing_apt+=("x11-utils")
    command -v git >/dev/null 2>&1 || missing_apt+=("git")
    command -v make >/dev/null 2>&1 || missing_apt+=("build-essential")
    dpkg -s libx11-dev >/dev/null 2>&1 || missing_apt+=("libx11-dev")
    dpkg -s libxrender-dev >/dev/null 2>&1 || missing_apt+=("libxrender-dev")
    dpkg -s pkg-config >/dev/null 2>&1 || missing_apt+=("pkg-config")

    command -v xwinwrap >/dev/null 2>&1 || need_xwinwrap=1

    if [ ${#missing_apt[@]} -gt 0 ]; then
        local unique_pkgs=($(printf "%s\n" "${missing_apt[@]}" | sort -u))
        echo "Installing missing dependencies: ${unique_pkgs[*]}"
        sudo apt update
        sudo apt install -y "${unique_pkgs[@]}"
        if [ $? -ne 0 ]; then
            echo "Error: failed to install dependencies via apt."
            exit 1
        fi
    fi

    if [ "$need_xwinwrap" -eq 1 ]; then
        install_xwinwrap
    fi
}

install_xwinwrap() {
    echo "xwinwrap not found — building it from source..."
    mkdir -p "$(dirname "$BUILD_DIR")"

    if [ ! -d "$BUILD_DIR" ]; then
        git clone https://github.com/mmhobi7/xwinwrap.git "$BUILD_DIR"
        if [ $? -ne 0 ]; then
            echo "Error: failed to clone xwinwrap repo. Check your network connection."
            exit 1
        fi
    fi

    (
        cd "$BUILD_DIR" || exit 1
        make
    )
    if [ $? -ne 0 ]; then
        echo "Error: xwinwrap build failed."
        exit 1
    fi

    sudo make -C "$BUILD_DIR" install
    if [ $? -ne 0 ]; then
        echo "Error: xwinwrap install failed."
        exit 1
    fi

    if ! command -v xwinwrap >/dev/null 2>&1; then
        echo "Error: xwinwrap still not found on PATH after install."
        exit 1
    fi

    echo "xwinwrap installed successfully."
}

start_wallpaper() {
    check_dependencies

    VIDEO="${1:-$DEFAULT_VIDEO}"
    SPEED="${2:-$DEFAULT_SPEED}"

    if [ ! -f "$VIDEO" ]; then
        echo "Error: video file not found: $VIDEO"
        exit 1
    fi

    if [ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
        echo "Wallpaper already running (PID $(cat "$PIDFILE")). Run 'stop' first."
        exit 1
    fi

    xwinwrap -fs -s -st -sp -b -nf -- mpv -wid WID --loop --no-audio --no-osc --panscan=1 --hwdec=auto --speed="$SPEED" --input-ipc-server="$SOCKFILE" "$VIDEO" &
    XWINWRAP_PID=$!
    echo "$XWINWRAP_PID" > "$PIDFILE"

    sleep 2
    WIN_ID=$(wmctrl -lx | tail -1 | awk '{print $1}')
    if [ -n "$WIN_ID" ]; then
        xprop -id "$WIN_ID" -f _MOTIF_WM_HINTS 32c -set _MOTIF_WM_HINTS "0x2, 0x0, 0x0, 0x0, 0x0"
    fi

    echo "Wallpaper started (PID $XWINWRAP_PID) with $VIDEO at speed ${SPEED}x"
}

set_speed() {
    SPEED="$1"

    if [ -z "$SPEED" ]; then
        echo "Usage: $0 speed <value>   (e.g. 0.5, 1.0, 1.5, 2.0)"
        exit 1
    fi

    if [ ! -S "$SOCKFILE" ]; then
        echo "Error: wallpaper isn't running (no active mpv socket found). Start it first."
        exit 1
    fi

    echo '{ "command": ["set_property", "speed", '"$SPEED"'] }' | socat - "$SOCKFILE" >/dev/null 2>&1

    if [ $? -eq 0 ]; then
        echo "Speed set to ${SPEED}x"
    else
        echo "Error: failed to set speed. Is 'socat' installed? (sudo apt install socat)"
        exit 1
    fi
}

stop_wallpaper() {
    if [ -f "$PIDFILE" ]; then
        PID=$(cat "$PIDFILE")
        if kill -0 "$PID" 2>/dev/null; then
            kill "$PID" 2>/dev/null
        fi
        rm -f "$PIDFILE"
    fi

    pkill -x xwinwrap 2>/dev/null
    pkill -f "mpv -wid" 2>/dev/null

    rm -f "$SOCKFILE"

    echo "Wallpaper stopped."
}

status_wallpaper() {
    if [ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
        echo "Wallpaper is running (PID $(cat "$PIDFILE"))."
    else
        echo "Wallpaper is not running."
    fi
}

case "$1" in
    start)
        start_wallpaper "$2" "$3"
        ;;
    stop)
        stop_wallpaper
        ;;
    restart)
        stop_wallpaper
        sleep 1
        start_wallpaper "$2" "$3"
        ;;
    status)
        status_wallpaper
        ;;
    speed)
        set_speed "$2"
        ;;
    deps)
        check_dependencies
        echo "All dependencies present."
        ;;
    *)
        echo "Usage: $0 {start [video_path] [speed]|stop|restart [video_path] [speed]|status|speed <value>|deps}"
        echo ""
        echo "Examples:"
        echo "  $0 start                                # default video, 1.0x speed"
        echo "  $0 start ~/Downloads/clip.mp4 1.5        # custom video at 1.5x speed"
        echo "  $0 speed 0.5                             # slow down currently running wallpaper to 0.5x"
        echo "  $0 stop"
        echo "  $0 deps                                  # check/install dependencies without starting anything"
        exit 1
        ;;
esac
