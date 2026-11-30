"""Pith's on-screen latencies against FEATURES.md §1 (decision 83), for `make latency`.

Records Pith's log while you type Support/typing-list.txt, or while the typist types it, saves it in .build/latency/,
then prints each latency's median, 19 times in 20 and slowest. Pith logs them at debug level, from macOS receiving the
key to its frame drawn (Sources/Launcher/Log.swift); queries are never logged.

    latency.py                  record until return or ctrl-C
    latency.py --seconds 300    record for 5 minutes
    latency.py --typist PATH    the typist types the list at each of PACES, one recording each (decision 84)
    latency.py --file FILE      summarize a recording again
"""

import argparse
import json
import math
import os
import re
import subprocess
import sys
import threading
import time
from datetime import datetime

SUBSYSTEM = "dev.edoardo.pith"
PROCESS = "Pith.app/Contents/MacOS/Pith"
HERE = os.path.dirname(os.path.abspath(__file__))
LINE = re.compile(
    r"^(?P<label>.+?): (?P<total>[\d.]+) ms = delivery (?P<delivery>[\d.]+) \+ update (?P<update>[\d.]+)"
    r" \+ draw (?P<draw>[\d.]+)$"
)
HOTKEYS = {"⌘P → panel drawn": "launcher", "⌘⇧V → panel drawn": "clipboard"}
KEYSTROKE = "keystroke → results drawn"
# The typist's paces: words a minute, how long a key is held, and who types like that (Dhakal et al., CHI 2018: 52
# words a minute on average, keys held 116 ms; its fast typists hold them 104 ms).
PACES = [
    (52, 0.116, "52 words a minute, an average person"),
    (100, 0.104, "100 words a minute, a fast typist"),
]
# FEATURES.md §1: the median and 19 times in 20, in ms.
TARGETS = {
    "⌘P → panel drawn": (16, 33),
    "⌘⇧V → panel drawn": (16, 33),
    "keystroke → results drawn, launcher": (8, 16),
    "keystroke → results drawn, clipboard": (8, 16),
}


def running_pids():
    found = subprocess.run(["pgrep", "-f", PROCESS], capture_output=True, text=True).stdout.split()
    return sorted(int(pid) for pid in found)


def record(seconds=None, typist=None, pace=None, countdown=10):
    """Records until done, and returns the recording and whether it covers the whole list."""
    folder = os.path.join(".build", "latency")
    os.makedirs(folder, exist_ok=True)
    name = datetime.now().strftime("%Y-%m-%d-%H%M%S") + ("-%dwpm" % pace[0] if pace else "")
    path = os.path.join(folder, name + ".ndjson")
    running = running_pids()
    if not running:
        print("Pith isn't running: start it, then run this again.")
        sys.exit(1)
    finished = True
    stream = subprocess.Popen(
        ["/usr/bin/log", "stream", "--level", "debug", "--style", "ndjson",
         "--predicate", 'subsystem == "%s"' % SUBSYSTEM],
        stdout=subprocess.PIPE, text=True, start_new_session=True,
    )
    with open(path, "w") as out:
        # Pith's processes that were already running: one that starts later has its first uses after launch.
        typed_by = "the typist, at " + pace[2] if pace else "hand"
        out.write(json.dumps({"recording": {
            "started": datetime.now().isoformat(), "running": running, "typed by": typed_by}}) + "\n")
        copier = threading.Thread(target=lambda: [out.write(line) for line in stream.stdout], daemon=True)
        copier.start()
        if typist:
            # Ctrl-C reaches the typist too, and stops it.
            child = subprocess.Popen([typist, "--wpm", str(pace[0]), "--hold", str(pace[1]),
                                      "--countdown", str(countdown)])
            try:
                finished = child.wait() == 0
            except KeyboardInterrupt:
                child.wait()
                finished = False
            time.sleep(1)  # the last latencies reach the log
        else:
            with open(os.path.join(HERE, "typing-list.txt")) as typing:
                print(typing.read())
            try:
                if seconds:
                    print("Recording for %d s." % seconds)
                    time.sleep(seconds)
                else:
                    input("Recording. Press return here when you're done.\n")
            except (KeyboardInterrupt, EOFError):
                pass
        stream.terminate()
        stream.wait()
        copier.join(timeout=2)
    print("\nSaved in %s\n" % path)
    return path, finished


def percentile(values, percent):
    ordered = sorted(values)
    if percent == 50 and len(ordered) % 2 == 0:
        return (ordered[len(ordered) // 2 - 1] + ordered[len(ordered) // 2]) / 2
    rank = math.ceil(percent / 100 * len(ordered))
    return ordered[max(0, min(len(ordered), rank) - 1)]


def summarize(path):
    running = set()
    typed_by = "hand"
    samples = {}  # label → [(total, delivery, update, draw)]
    first = []  # (label, total), the first of each after a launch
    mode = {}  # pid → the panel's mode, from its last hotkey
    seen = set()  # (pid, label)
    with open(path) as lines:
        for line in lines:
            try:
                entry = json.loads(line)
            except ValueError:
                continue  # `log stream`'s own lines
            if "recording" in entry:
                running = set(entry["recording"]["running"])
                typed_by = entry["recording"].get("typed by", "hand")
                continue
            match = LINE.match(entry.get("eventMessage", ""))
            if not match:
                continue
            pid = entry.get("processID")
            label = match["label"]
            if label in HOTKEYS:
                mode[pid] = HOTKEYS[label]
            elif label == KEYSTROKE:
                label += ", " + mode.get(pid, "launcher")
            values = tuple(float(match[key]) for key in ("total", "delivery", "update", "draw"))
            if pid not in running and (pid, label) not in seen:
                seen.add((pid, label))
                first.append((label, values[0]))
                continue
            samples.setdefault(label, []).append(values)

    if not samples and not first:
        print("No latencies in %s: was Pith used while recording?" % path)
        return
    print("%s: typed by %s" % (os.path.basename(path), typed_by))
    width = max(len(label) for label in list(samples) + list(TARGETS))
    print("%-*s  %5s  %8s  %8s  %8s   %s" % (width, "", "count", "median", "19 in 20", "slowest", "target"))
    for label in TARGETS:
        if label not in samples:
            continue
        totals = [values[0] for values in samples[label]]
        median, p95 = percentile(totals, 50), percentile(totals, 95)
        target = TARGETS[label]
        verdict = "met" if median <= target[0] and p95 <= target[1] else "missed"
        print("%-*s  %5d  %5.1f ms  %5.1f ms  %5.1f ms   %d / %d ms, %s" % (
            width, label, len(totals), median, p95, max(totals), target[0], target[1], verdict))
        parts = ["%s %.1f / %.1f" % (name, percentile(column, 50), percentile(column, 95))
                 for name, column in zip(("delivery", "update", "draw"), list(zip(*samples[label]))[1:])]
        print("%-*s  of it, median / 19 in 20: %s" % (width, "", ", ".join(parts)))
        if len(totals) < 20:
            print("%-*s  fewer than 20: too few to judge 19 in 20" % (width, ""))
    for label, total in first:
        print("first after launch: %s %.1f ms" % (label, total))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--seconds", type=int, help="record for this long instead of until return")
    parser.add_argument("--typist", help="the typist types the list, once at each pace")
    parser.add_argument("--file", help="summarize this recording instead of making one")
    arguments = parser.parse_args()
    if arguments.file:
        summarize(arguments.file)
    elif arguments.typist:
        recordings = []
        for number, pace in enumerate(PACES):
            path, finished = record(typist=arguments.typist, pace=pace, countdown=10 if number == 0 else 2)
            recordings.append(path)
            if not finished:
                print("The typist stopped early: this recording covers part of the list.\n")
                break
        for path in recordings:
            summarize(path)
            print()
    else:
        summarize(record(arguments.seconds)[0])


if __name__ == "__main__":
    main()
