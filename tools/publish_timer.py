#!/usr/bin/env python3
"""Times a publish ("publish change", "publish game", "publish", "optimise") phase by phase, for the report the user
gets at the end of every one (CLAUDE.md "Commands": the timing rule).

    python3 tools/publish_timer.py start "publish"          # the clock starts (a new run)
    python3 tools/publish_timer.py phase "tests: whole suite" # the phase before ends, this one starts
    python3 tools/publish_timer.py note "1 flaky test retried" # a remark on the current phase
    python3 tools/publish_timer.py end                       # the last phase ends; the report is printed
    python3 tools/publish_timer.py report [N]                # the run's report again (or the last N runs' totals)

Every run is kept in external/patcher/publish_times.jsonl (one line a run: its command, start, phases with their
seconds and notes) - to compare one publish with the ones before it. Time between phases that no phase claimed shows
as "(unaccounted)": waiting, thinking, mistakes - say what it was.
"""
import json, os, sys, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CUR = os.path.join(ROOT, "external", "patcher", "publish_timer_current.json")
LOG = os.path.join(ROOT, "external", "patcher", "publish_times.jsonl")


def hms(s):
    s = int(round(s))
    return "%dh %02dm %02ds" % (s // 3600, s % 3600 // 60, s % 60) if s >= 3600 else "%dm %02ds" % (s // 60, s % 60)


def load():
    if not os.path.exists(CUR):
        sys.exit("no publish being timed - start one: publish_timer.py start <command>")
    return json.load(open(CUR))


def save(run):
    json.dump(run, open(CUR, "w"), indent=1)


def close_phase(run, now):
    if run["phases"] and run["phases"][-1].get("end") is None:
        run["phases"][-1]["end"] = now


def report(run):
    t0, t1 = run["start"], run.get("end") or time.time()
    total = t1 - t0
    print("%s - %s to %s: %s" % (run["command"], time.strftime("%H:%M:%S", time.localtime(t0)),
                                 time.strftime("%H:%M:%S", time.localtime(t1)), hms(total)))
    claimed = 0.0
    prev = t0
    for p in run["phases"]:
        if p["start"] - prev > 5:
            print("  %-44s %10s  %4.1f%%" % ("(unaccounted)", hms(p["start"] - prev), 100 * (p["start"] - prev) / max(total, 1)))
        d = (p.get("end") or t1) - p["start"]
        claimed += d
        print("  %-44s %10s  %4.1f%%%s" % (p["name"], hms(d), 100 * d / max(total, 1),
                                          "".join("\n      - " + n for n in p.get("notes", []))))
        prev = p.get("end") or t1
    if t1 - prev > 5:
        print("  %-44s %10s  %4.1f%%" % ("(unaccounted)", hms(t1 - prev), 100 * (t1 - prev) / max(total, 1)))
    print("  %-44s %10s" % ("total", hms(total)))


def main():
    a = sys.argv[1:]
    if not a:
        print(__doc__)
        sys.exit(1)
    now = time.time()
    if a[0] == "start":
        save({"command": " ".join(a[1:]) or "publish", "start": now, "phases": []})
        print("timing %s from %s" % (" ".join(a[1:]) or "publish", time.strftime("%H:%M:%S")))
    elif a[0] == "phase":
        run = load()
        close_phase(run, now)
        run["phases"].append({"name": " ".join(a[1:]), "start": now, "end": None, "notes": []})
        save(run)
        print("%s  %s (at %s)" % (time.strftime("%H:%M:%S"), " ".join(a[1:]), hms(now - run["start"])))
    elif a[0] == "note":
        run = load()
        if run["phases"]:
            run["phases"][-1].setdefault("notes", []).append(" ".join(a[1:]))
        save(run)
    elif a[0] == "end":
        run = load()
        close_phase(run, now)
        run["end"] = now
        with open(LOG, "a") as fh:
            fh.write(json.dumps(run) + "\n")
        os.remove(CUR)
        report(run)
    elif a[0] == "report":
        if len(a) > 1 and os.path.exists(LOG):
            for l in open(LOG).readlines()[-int(a[1]):]:
                r = json.loads(l)
                print("%s  %-16s %s" % (time.strftime("%Y-%m-%d %H:%M", time.localtime(r["start"])), r["command"], hms(r["end"] - r["start"])))
        else:
            report(load() if os.path.exists(CUR) else json.loads(open(LOG).readlines()[-1]))


if __name__ == "__main__":
    main()
