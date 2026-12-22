#!/usr/bin/env python3
"""The load guard - the golden rule's watchdog (CLAUDE.md: the user's games come first).

Every CHECK_S seconds (10 - the user: "check at least every 12 seconds even when the agents run and adjust
accordingly") it looks whether the user is gaming - a Steam game launched (reaper SteamLaunch), a Proton / Wine game, a
gamescope session, or another program (not mine) working the GPU hard. While they are, my work is SLOWED, never frozen
(the user: "dont freeze your work, just slow it down enough for me to play my game ... with at least 60 FPS"): every
Godot of mine (tests, bakes, exports, fps_test, my --bot window, anything an agent started - never the user's own
--playtest or editor) runs only `duty` of each SLICE_S (stopped the rest: SIGSTOP / SIGCONT), the duty steered so the
game keeps its frame rate:
- by its FPS when MangoHud logs it (MANGOHUD_LOG_DIR: the newest *.csv there, if fresh - the median and the 20th
  percentile of the last ~30 s; _steer): under FPS_MIN less duty, at it with the machine to spare (a cap) more - both shares;
- else by headroom: the GPU over GPU_HIGH % busy, its memory over VRAM_HIGH, or under CPU_IDLE_MIN of the CPU idle -
  less duty; plenty spare - more.
Two shares: the headless ones (tests, bakes, exports - no GPU) steered by the CPU alone (idle under CPU_IDLE_MIN: less);
the windowed ones (my --bot window, fps_test, ship_sheet - the GPU) by the FPS / the GPU as above.
Slowing gives no graphics memory back, so my one window (tools/bot_window.py) is CLOSED when they're gaming and the card's
memory is over VRAM_HIGH (looked at every 2 s; since 2026-12-22, the user: "Yes, add that" - Morpheas left open in it had
filled the card, 7.98 of 8 GB, and the driver crashed in their game); bot_window.py opens no new one till they've done.
Not gaming: full speed. Always reniced to 19 / idle I/O.

    python3 tools/load_guard.py ensure    # started in the background if it isn't running (the SessionStart hook)
    python3 tools/load_guard.py status    # the state: gaming or not, what's paused
    python3 tools/load_guard.py gaming    # exit 0 if the user is gaming now (for hooks and scripts)
    python3 tools/load_guard.py run       # the loop itself, in the foreground
    python3 tools/load_guard.py stop
    python3 tools/load_guard.py pause     # the user's pause: ALL my Godots stopped (held) till resume; the timer books it
    python3 tools/load_guard.py resume

State: ~/.cache/space-atrapos-guard/state.json; log: guard.log beside it.
"""
import json
import os
import re
import signal
import subprocess
import sys
import time

CHECK_S = 10.0
RESUME_S = 30.0          # s free before full speed again
SLICE_S = 0.5            # s: one run / stop cycle
DUTY_MIN = 0.05
DUTY_START = 0.35        # (as gaming begins)
FPS_MIN = 60.0
GPU_HIGH = 90.0          # % busy
VRAM_HIGH = 0.85         # of the card's memory
CPU_IDLE_MIN = 0.20      # of all the cores
MANGOHUD_LOG_DIR = os.path.expanduser("~/.cache/mangohud-logs")
GPU_BUSY_SM = 40          # % of the GPU's cores one program of someone else's uses: "busy"
DIR = os.path.expanduser("~/.cache/space-atrapos-guard")
STATE = os.path.join(DIR, "state.json")
LOG = os.path.join(DIR, "guard.log")
PIDF = os.path.join(DIR, "guard.pid")
HOLDS = os.path.join(DIR, "holds.log")   # "<start> <end>" a line: every hold of my measurements (perf_sig.held_during)
# A measurement of mine (fps_test's tour, load_test's game): with the user gaming its numbers are worthless and it takes
# the GPU they play on - so it's PAUSED whole (not slowed) as their game starts and let go when it's closed (RESUME_S
# later); the run sees the hold (holds.log) and says its numbers are void. (The user, 2026-12-17: "this autopause should
# happen automatically, and it should also resume automatically when I close the window of the game".)
MEASURE_PAT = re.compile(r"fps_tour\.gd|--live=6073|--measure")
WINDOW_PAT = re.compile(r"--live=6072\b")   # my one window (bot_window.py PORT)
VRAM_OPEN = 0.60         # gaming: my window isn't opened with more of the card's memory used than this (a world or Morpheas takes ~3 GB)
CLOSED = os.path.join(DIR, "window_closed")   # present: my window was closed for the game they're playing - none opened till it's gone
HOLD = os.path.join(DIR, "hold")   # present: every Godot of mine held stopped (the user's pause - `pause` / `resume`)

GAME_PAT = re.compile(r"reaper SteamLaunch|gamescope|proton waitforexitandrun|\.exe\b", re.I)
GAME_SKIP = re.compile(r"steamwebhelper|services\.exe|winedevice|explorer\.exe|rundll32|plugplay|svchost|tabtip|conhost|update\.exe|updater|edgeupdate|setup\.exe|installer|crashhandler|winemenubuilder|start\.exe|wineboot", re.I)   # (Wine's background services, updaters and installers: not a game)


def _procs():
    out = []
    for pid in os.listdir("/proc"):
        if not pid.isdigit():
            continue
        try:
            with open(f"/proc/{pid}/cmdline", "rb") as f:
                cmd = f.read().replace(b"\0", b" ").decode("utf-8", "replace").strip()
        except OSError:
            continue
        if cmd:
            out.append((int(pid), cmd))
    return out


def mine(cmd: str) -> bool:
    """A Godot of my work's (not the user's playtest or editor)."""
    if not re.search(r"(^|/)godot[^ ]*( |$)", cmd.split(" -- ")[0]) or "--playtest" in cmd:
        return False
    return ("--bot" in cmd or "--headless" in cmd or " -s " in cmd or "--export" in cmd) and " -e " not in cmd and "--editor" not in cmd


def _draws(pid: int) -> bool:
    """Whether a process has a graphics library loaded (Vulkan, GL, the NVIDIA driver, D3D / DXVK) - a game's window."""
    try:
        with open(f"/proc/{pid}/maps", "r", errors="replace") as f:
            return re.search(r"libnvidia-glcore|libvulkan|libGLX|libEGL|winevulkan|d3d9|d3d11|d3d12|dxvk|vkd3d|wined3d", f.read()) is not None
    except OSError:
        return True   # (can't tell: counted, the safe way)


def gaming(procs) -> str:
    """Why the user's gaming now ("" if not)."""
    for pid, cmd in procs:
        if GAME_PAT.search(cmd) and not GAME_SKIP.search(cmd):
            if ".exe" in cmd.lower() and not _draws(pid):
                continue   # (a Wine program that draws nothing - a service, an updater: Bonjour, EdgeUpdate - not a game)
            return cmd[:120]
    try:
        mypids = {p for p, c in procs if mine(c)}
        r = subprocess.run(["nvidia-smi", "pmon", "-c", "1", "-s", "u"], capture_output=True, text=True, timeout=8)
        for line in r.stdout.splitlines():
            f = line.split()
            if len(f) > 4 and f[0].isdigit() and f[1].isdigit() and f[3].isdigit():
                pid, sm, name = int(f[1]), int(f[3]), " ".join(f[8:]) if len(f) > 8 else f[-1]
                if sm >= GPU_BUSY_SM and pid not in mypids and not name.startswith("godot"):
                    return f"GPU {sm}% by {name} ({pid})"
    except Exception:
        pass
    return ""


def log(msg: str) -> None:
    with open(LOG, "a") as f:
        f.write(time.strftime("%Y-%m-%d %H:%M:%S ") + msg + "\n")


def save(st: dict) -> None:
    tmp = STATE + ".tmp"
    with open(tmp, "w") as f:
        json.dump(st, f, indent=1)
    os.replace(tmp, STATE)


def running() -> int:
    try:
        pid = int(open(PIDF).read().strip())
        os.kill(pid, 0)
        with open(f"/proc/{pid}/cmdline", "rb") as f:
            if b"load_guard" in f.read():
                return pid
    except Exception:
        pass
    return 0


def _cpu_times():
    with open("/proc/stat") as f:
        v = [int(x) for x in f.readline().split()[1:]]
    return v[3] + v[4], sum(v)


def _gpu():
    """(busy %, memory used share) - or (0, 0)."""
    try:
        r = subprocess.run(["nvidia-smi", "--query-gpu=utilization.gpu,memory.used,memory.total", "--format=csv,noheader,nounits"],
                           capture_output=True, text=True, timeout=5)
        u, m, t = [float(x) for x in r.stdout.strip().split(",")[:3]]
        return u, m / max(t, 1.0)
    except Exception:
        return 0.0, 0.0


def _game_fps():
    """The game's FPS from MangoHud's newest log (fresh: written in the last 5 s) - or None."""
    try:
        logs = [os.path.join(MANGOHUD_LOG_DIR, f) for f in os.listdir(MANGOHUD_LOG_DIR) if f.endswith(".csv")]
        if not logs:
            return None
        f = max(logs, key=os.path.getmtime)
        if time.time() - os.path.getmtime(f) > 5:
            return None
        with open(f, "rb") as fh:
            fh.seek(max(0, os.path.getsize(f) - 8192))
            rows = fh.read().decode("utf-8", "replace").strip().splitlines()[-30:]   # (a row a second)
        vals = []
        for r in rows:
            try:
                vals.append(float(r.split(",")[0]))
            except ValueError:
                pass
        if not vals:
            return None
        vals.sort()
        return vals[len(vals) // 2], vals[len(vals) // 5]   # (its median and low end - the 20th percentile - of the last ~20 s)
    except Exception:
        return None


def _steer(duty: float, fps, gpu, idle: float) -> float:
    """A share steered by the game's frame rate (`fps`: its median, its low end): its median under FPS_MIN or its low end
    well under it - less (the low end alone can be its own stutters: loading, shaders compiled); at FPS_MIN or over with
    the machine to spare (a frame cap or vsync holding it there - the GPU not full, the CPU idle enough) - a little more,
    watched: the next look takes it back if the median falls."""
    med, low = fps
    if med < FPS_MIN - 2 or low < FPS_MIN * 0.75:
        return duty * 0.6
    if med >= FPS_MIN - 1 and gpu[0] < GPU_HIGH - 10 and idle > CPU_IDLE_MIN:
        return min(1.0, duty + 0.1)
    return duty


def _signal(pids, sig) -> None:
    for p in pids:
        try:
            os.kill(p, sig)
        except OSError:
            pass


def close_window(procs, used: float) -> list:
    """My one window closed (the user's game needs the card's memory, `used` of it taken): the pids told to end."""
    pids = [p for p, c in procs if mine(c) and WINDOW_PAT.search(c) and "--headless" not in c]
    if pids:
        again = os.path.exists(CLOSED)   # (told before and still here: ended the hard way)
        with open(CLOSED, "w") as fh:
            fh.write("%.1f" % time.time())
        _signal(pids, signal.SIGKILL if again else signal.SIGTERM)
        _signal(pids, signal.SIGCONT)   # (one stopped by a slice gets it now)
        log("my window CLOSED: the user's game needs the graphics memory (%.0f%% used)" % (used * 100))
    return pids


def no_window() -> str:
    """Why my window mustn't be opened now ("": it may)."""
    why = gaming(_procs())
    if not why:
        return ""
    if os.path.exists(CLOSED):
        return "the guard closed it for the user's game - not opened again till the game's closed"
    used = _gpu()[1]
    if used > VRAM_OPEN:
        return "the user is gaming and %.0f%% of the graphics memory is used" % (used * 100)
    return ""


def loop() -> None:
    os.makedirs(DIR, exist_ok=True)
    with open(PIDF, "w") as f:
        f.write(str(os.getpid()))
    try:
        os.nice(0)
    except OSError:
        pass
    my: list = []
    heads: set = set()
    meas: set = set()
    held_since = 0.0
    duty = 1.0
    hduty = 1.0
    gaming_now = ""
    free_since = 0.0
    last_check = 0.0
    last_scan = 0.0
    cpu0 = _cpu_times()
    fps = None
    gpu = (0.0, 0.0)
    idle = 1.0
    log("guard started (slows, never freezes)")
    _signal([p for p, c in _procs() if mine(c)], signal.SIGCONT)   # (none left stopped by an earlier guard)

    def let_go(*_):
        _signal(my, signal.SIGCONT)
        log("guard stopped (all at full speed)")
        sys.exit(0)

    signal.signal(signal.SIGTERM, let_go)
    signal.signal(signal.SIGINT, let_go)
    try:
        while True:
            now = time.time()
            if now - last_scan >= 2.0:   # (new processes of mine caught within 2 s)
                procs = _procs()
                new = [p for p, c in procs if mine(c)]
                for p in set(new) - set(my):
                    try:
                        os.setpriority(os.PRIO_PROCESS, p, 19)
                        subprocess.run(["ionice", "-c3", "-p", str(p)], capture_output=True, timeout=2)
                    except Exception:
                        pass
                my = new
                heads = {p for p, c in procs if p in set(new) and "--headless" in c}
                meas = {p for p, c in procs if p in set(new) and MEASURE_PAT.search(c)}
                last_scan = now
                if gaming_now and any(WINDOW_PAT.search(c) for p, c in procs if p in set(new) - heads):
                    used = _gpu()[1]
                    if used > VRAM_HIGH:
                        close_window(procs, used)
            if now - last_check >= CHECK_S:
                why = gaming(procs)
                cpu1 = _cpu_times()
                idle = (cpu1[0] - cpu0[0]) / max(cpu1[1] - cpu0[1], 1)
                cpu0 = cpu1
                gpu = _gpu()
                fps = _game_fps()
                if why:
                    free_since = 0.0
                    if not gaming_now:
                        duty = min(duty, DUTY_START)
                        hduty = 1.0 if idle > CPU_IDLE_MIN * 2 else DUTY_START
                    elif fps is not None:   # (its frame rate known: both shares by it - the CPU's work costs frames too)
                        hduty = max(DUTY_MIN, _steer(hduty, fps, gpu, idle))
                    elif idle < CPU_IDLE_MIN:
                        hduty = max(DUTY_MIN, hduty * 0.6)
                    elif idle > CPU_IDLE_MIN * 2:
                        hduty = min(1.0, hduty + 0.15)
                    if not gaming_now:
                        pass
                    elif fps is not None:
                        duty = _steer(duty, fps, gpu, idle)
                    elif gpu[0] > GPU_HIGH or gpu[1] > VRAM_HIGH or idle < CPU_IDLE_MIN:
                        duty *= 0.6
                    elif gpu[0] < GPU_HIGH - 15 and idle > CPU_IDLE_MIN * 2:
                        duty = min(1.0, duty + 0.1)
                    duty = max(DUTY_MIN, duty)
                else:
                    free_since = free_since or now
                    if now - free_since >= RESUME_S:
                        duty = 1.0
                        hduty = 1.0
                        if os.path.exists(CLOSED):
                            os.remove(CLOSED)
                if (why or "") != (gaming_now or "") and bool(why) != bool(gaming_now):
                    log(("GAMING: " + why) if why else "free")
                gaming_now = why
                save({"gaming": bool(why), "why": why, "duty": round(duty, 2), "headless_duty": round(hduty, 2), "headless": sorted(heads), "mine": my, "fps": fps,
                      "gpu_busy": gpu[0], "vram": round(gpu[1], 2), "cpu_idle": round(idle, 2), "checked": now,
                      "checked_at": time.strftime("%H:%M:%S"), "every_s": CHECK_S})
                log(f"duty {duty:.2f} headless {hduty:.2f} gpu {gpu[0]:.0f}% vram {gpu[1]:.2f} idle {idle:.2f} fps {fps} mine {len(my)}") if why and my else None
                last_check = now
            if os.path.exists(HOLD):   # (the user's pause: all of mine stopped till `resume` - new ones too, within 2 s)
                _signal(my, signal.SIGSTOP)
                time.sleep(SLICE_S)
                if not os.path.exists(HOLD):
                    _signal(my, signal.SIGCONT)
                    log("resumed by the user")
                continue
            hold_meas = bool(meas) and (bool(gaming_now) or (free_since and now - free_since < RESUME_S and held_since > 0))
            if hold_meas:
                _signal(list(meas), signal.SIGSTOP)
                if not held_since:
                    held_since = now
                    log("measurements PAUSED (the user's game: %s)" % gaming_now[:60])
                    _timer("pause")
            elif held_since:
                _signal(list(meas), signal.SIGCONT)
                with open(HOLDS, "a") as fh:
                    fh.write("%.1f %.1f\n" % (held_since, now))
                log("measurements resumed (the game's closed) - held %.0f s, their numbers void" % (now - held_since))
                held_since = 0.0
                _timer("resume")
            # (one slice: each set runs its share of it, then waits stopped till the slice ends)
            win = [p for p in my if p not in heads and not (hold_meas and p in meas)]
            hd = [p for p in my if p in heads and not (hold_meas and p in meas)]
            plan = sorted([(duty if win and duty < 0.999 else 1.0, win), (hduty if hd and hduty < 0.999 else 1.0, hd)], key=lambda x: x[0])
            if plan[0][0] >= 0.999:
                time.sleep(SLICE_S)
                continue
            t = 0.0
            stopped = []
            for share, ps in plan:
                if share >= 0.999 or not ps:
                    continue
                time.sleep(max(0.0, SLICE_S * share - t))
                t = SLICE_S * share
                _signal(ps, signal.SIGSTOP)
                stopped += ps
            time.sleep(max(0.0, SLICE_S - t))
            _signal(stopped, signal.SIGCONT)
    finally:
        if held_since:
            with open(HOLDS, "a") as fh:
                fh.write("%.1f %.1f\n" % (held_since, time.time()))
        _signal(my, signal.SIGCONT)


def _timer(a: str) -> None:
    """The timed run (publish_timer.py, if one is running) books the hold as the user's time."""
    try:
        subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), "publish_timer.py"), a],
                       capture_output=True, timeout=10)
    except Exception:
        pass


def main() -> None:
    a = sys.argv[1] if len(sys.argv) > 1 else "status"
    os.makedirs(DIR, exist_ok=True)
    if a == "run":
        if running():
            print("already running")
            return
        loop()
    elif a == "ensure":
        if running():
            return
        subprocess.Popen(["nice", "-n", "5", sys.executable, os.path.abspath(__file__), "run"], start_new_session=True,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL)
        time.sleep(0.5)
        print("load guard started")
    elif a == "stop":
        p = running()
        if p:
            os.kill(p, signal.SIGTERM)
        print("stopped" if p else "not running")
    elif a in ("pause", "resume"):
        # The user takes the machine back (or returns it): every Godot of mine stopped / let go at once - the guard holds
        # them (and any new one) while the file is there; the timed run (publish_timer) books the gap as the user's.
        if a == "pause":
            open(HOLD, "w").write(str(time.time()))
            if not running():
                main_args = [sys.executable, os.path.abspath(__file__), "run"]
                subprocess.Popen(["nice", "-n", "5"] + main_args, start_new_session=True, stdout=subprocess.DEVNULL,
                                 stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL)
            _signal([p for p, c in _procs() if mine(c)], signal.SIGSTOP)
            log("PAUSED by the user")
        else:
            if os.path.exists(HOLD):
                try:
                    t = float(open(HOLD).read().strip())
                    with open(HOLDS, "a") as fh:
                        fh.write("%.1f %.1f\n" % (t, time.time()))
                except ValueError:
                    pass
                os.remove(HOLD)
            _signal([p for p, c in _procs() if mine(c)], signal.SIGCONT)
            log("resumed by the user")
        timer = os.path.join(os.path.dirname(os.path.abspath(__file__)), "publish_timer.py")
        subprocess.run([sys.executable, timer, a], capture_output=True, timeout=10)
        print(("paused: %d Godot process(es) of mine held" if a == "pause" else "resumed: %d Godot process(es) of mine running")
              % len([p for p, c in _procs() if mine(c)]))
    elif a == "gaming":
        why = gaming(_procs())
        print(why or "free")
        sys.exit(0 if why else 1)
    else:
        st = {}
        try:
            st = json.load(open(STATE))
        except Exception:
            pass
        st["guard_running"] = bool(running())
        if st.get("checked"):
            st["age_s"] = round(time.time() - st["checked"], 1)
        print(json.dumps(st, indent=1))


if __name__ == "__main__":
    main()
