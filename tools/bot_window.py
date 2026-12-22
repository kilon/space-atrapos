#!/usr/bin/env python3
"""Claude's ONE game window (the rule since 2026-12-08: one window of mine, kept open, changes hot-reloaded into it -
never a window opened and closed per check; every new window used to take the user's focus).

    python3 tools/bot_window.py            # open it if it isn't running (upper-left, muted, no focus, LiveLink port 6072)
    python3 tools/bot_window.py env        # the XDG_DATA_HOME of my windows (its bot_override.cfg written): for a
                                           #   windowed tool run that can't be the one window (exports, ship_sheet)
    python3 tools/bot_window.py restart    # closed and opened again (only when a change can't hot-reload)

While the user games it isn't opened with the graphics card's memory over 60 % used, and the load guard closes it over 85 %
(load_guard.py: a full card crashed the driver in their game, 2026-12-22).

Then drive it with LiveLink on its port: `LIVE_PORT=6072 python3 tools/live.py state|eval|run|shot|reload ...`
(the user's playtest stays on 6070). Its user data is a scratch folder of its own (~/.cache/space-atrapos-bot), with
bot_override.cfg: project.godot's config/project_settings_override reads it before the window is made, so the window
never takes the focus (display/window/size/no_focus) - the user's own user data has no such file.
"""
import os, socket, subprocess, sys, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.expanduser("~/.cache/space-atrapos-bot")
APP = os.path.join(DATA, "godot", "app_userdata", "Space Atrapos")
PORT = 6072
OVERRIDE = "[display]\n\nwindow/size/mode=1\n"


def prepare():
    os.makedirs(APP, exist_ok=True)
    with open(os.path.join(APP, "bot_override.cfg"), "w") as fh:
        fh.write(OVERRIDE)
    cfg = os.path.join(APP, "settings.cfg")
    if not os.path.exists(cfg):   # (muted for good)
        with open(cfg, "w") as fh:
            fh.write("[audio]\n\nmaster=0.0\n")
    return DATA


def running():
    try:
        socket.create_connection(("127.0.0.1", PORT), timeout=1).close()
        return True
    except OSError:
        return False


def start():
    prepare()
    if running():
        print("my window is open (LiveLink %d)" % PORT)
        return
    import load_guard
    why = load_guard.no_window()
    if why:
        sys.exit("my window stays closed: " + why)
    log = open(os.path.join(DATA, "window.log"), "a")
    subprocess.Popen(["godot", "--path", ROOT, "--position", "0,30", "--resolution", "1600x900", "--",
                      "--bot", "--mute", "--live=%d" % PORT], env=dict(os.environ, XDG_DATA_HOME=DATA),
                     stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
    for _ in range(120):
        if running():
            print("my window opened (LiveLink %d): LIVE_PORT=%d python3 tools/live.py ..." % (PORT, PORT))
            return
        time.sleep(0.5)
    sys.exit("it didn't come up in 60 s - see %s" % os.path.join(DATA, "window.log"))


if __name__ == "__main__":
    a = sys.argv[1:]
    if a and a[0] == "env":
        print(prepare())
    elif a and a[0] == "restart":
        if running():
            subprocess.run([sys.executable, os.path.join(ROOT, "tools", "live.py"), "eval", "get_tree().quit()"],
                           env=dict(os.environ, LIVE_PORT=str(PORT)), capture_output=True)
            for _ in range(40):
                if not running():
                    break
                time.sleep(0.25)
        start()
    else:
        start()
