#!/bin/sh
# (Re)start Skald on the phone outside the sandbox, logging to /tmp/skald.log
# there, and show the first few seconds of log. `tools/run.sh log` just shows the log.
set -eu
HOST=${SKALD_HOST:-callback}

if [ "${1:-}" = "log" ]; then
    exec ssh "$HOST" 'cat /tmp/skald.log'
fi

ssh "$HOST" '
    pkill -f "sailfish-qml skald" 2>/dev/null || true
    sleep 1
    # Borrow the GUI session environment from the keyboard process.
    p=$(pgrep -f maliit-server | head -1)
    eval "$(tr "\0" "\n" < /proc/$p/environ \
        | grep -E "^(WAYLAND_DISPLAY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS|QT_QPA_PLATFORM|EGL_PLATFORM|EGL_DRIVER|QT_WAYLAND_[A-Z_]*|QT_IM_MODULE|QMLSCENE_DEVICE|QT_GSTREAMER_PLAYBIN_FLAGS|QT_DF_[A-Z]*)=" \
        | sed "s/^/export /")"
    cd /tmp
    nohup sailfish-qml skald > /tmp/skald.log 2>&1 < /dev/null &
    sleep 5
    cat /tmp/skald.log
'
