"""Plays the game's checks: scripted runs of the real game that catch breakage
before a release.

Usage:
    python tools/tests/run_checks.py [check ...] [--window] [--keep]

Each check is a file in tests/checks/<name>.check. Each is played in a
game of its own, started fresh with a scratch save (a new character, never the
real saves) and steered by RemoteControl (`--control=`); its log and pictures
are kept in build/checks/<name>/. With no names, every check is played.
--window shows the game (it runs headless otherwise); --keep leaves each game
open at the end.

A check file:
    # A comment.
    character <race> <class>       the new character's race and class numbers
    <command>                      any RemoteControl or dev console line
    <command> => <text>            ...whose result must be exactly <text>
    <command> =~ <text>            ...whose result must contain <text>
    <command> !~ <text>            ...whose result must not contain <text>

A command fails its check when its result starts with "!" or "error:" (the
dev console's and expressions' errors) unless the line expects that, and a
check fails on any script error in the game's log. Exit code 1 when any check
fails.
"""

import os
import re
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GODOT = r"D:\Godot_v4.6\Godot_v4.6-stable_win64_console.exe"
# The screen windowed checks open on (`--monitor=` in Settings.test_monitor):
# "other" is the first screen that isn't the primary one, out of the way.
MONITOR = os.environ.get("AI_RPG_TEST_MONITOR", "other")


def screen_number(monitor):
    """Godot's number for the screen `monitor` names ("other": the first
    that isn't the primary one), in the order Windows lists them, as Godot
    numbers them, so `--screen` makes the window there from the start."""
    if monitor != "other":
        return int(monitor)
    if sys.platform != "win32":
        return 0
    import ctypes
    from ctypes import wintypes
    primary = []
    def found(handle, dc, rect, data):
        info = (ctypes.c_ulong * 10)()
        info[0] = ctypes.sizeof(info)
        ctypes.windll.user32.GetMonitorInfoW(handle, info)
        primary.append(bool(info[9] & 1))
        return True
    callback = ctypes.WINFUNCTYPE(ctypes.c_int, wintypes.HMONITOR, wintypes.HDC, ctypes.POINTER(wintypes.RECT), wintypes.LPARAM)
    ctypes.windll.user32.EnumDisplayMonitors(None, None, callback(found), 0)
    for number, is_primary in enumerate(primary):
        if not is_primary:
            return number
    return 0
CHECKS = os.path.join(ROOT, "tests", "checks")
OUT = os.path.join(ROOT, "build", "checks")
# Seconds to wait for the game to start, and for any one command.
START_TIMEOUT = 240
COMMAND_TIMEOUT = 300
# Log lines that are errors, and those that aren't the game's fault (the
# engine's own leak report as it quits).
ERROR = re.compile(r"SCRIPT ERROR|^ERROR:|^\s*ERROR:")
NOT_ERRORS = re.compile(r"leaked|still in use at exit|RID allocations")


def read_check(path):
    """[(line number, command, kind, expected)] and the character."""
    character = ("1", "10")
    steps = []
    for number, raw in enumerate(open(path, encoding="utf-8"), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("character "):
            parts = line.split()
            character = (parts[1], parts[2] if len(parts) > 2 else "10")
            continue
        kind, expected = "", ""
        for mark in ("=>", "=~", "!~"):
            if " %s " % mark in line:
                line, expected = [part.strip() for part in line.split(" %s " % mark, 1)]
                kind = mark
                break
        steps.append((number, line, kind, expected))
    return character, steps


class Game:
    """One game, started fresh and steered through its control folder."""

    def __init__(self, name, character, window):
        self.folder = os.path.join(OUT, name)
        os.makedirs(self.folder, exist_ok=True)
        self.control = os.path.join(self.folder, "control")
        os.makedirs(self.control, exist_ok=True)
        for old in ("in.txt", "out.txt"):
            path = os.path.join(self.control, old)
            if os.path.exists(path):
                os.remove(path)
        save = os.path.join(self.folder, "save.json")
        for old in (save, save + ".bak"):
            if os.path.exists(old):
                os.remove(old)
        self.log_path = os.path.join(self.folder, "game.log")
        args = [GODOT, "--path", ROOT]
        if window:
            args += ["--screen", str(screen_number(MONITOR))]
        else:
            args.append("--headless")
        args += ["--", "--save=" + save, "--control=" + self.control, "--monitor=" + MONITOR,
                 "--test-character=%s,%s" % character]
        self.log = open(self.log_path, "w", encoding="utf-8")
        self.process = subprocess.Popen(args, stdout=self.log, stderr=subprocess.STDOUT)
        self.child = None
        self.read = 0

    def _lines(self):
        path = os.path.join(self.control, "out.txt")
        if not os.path.exists(path):
            return []
        with open(path, encoding="utf-8", errors="replace") as handle:
            return handle.read().splitlines()

    def wait_ready(self):
        end = time.time() + START_TIMEOUT
        while time.time() < end:
            lines = self._lines()
            for line in lines:
                found = re.match(r"ready \(pid (\d+)\)", line)
                if found:
                    self.child = int(found.group(1))
                    self.read = len(lines)
                    return True
            if self.process.poll() is not None:
                return False
            time.sleep(0.5)
        return False

    def run(self, command):
        """The command's result line, or None if it never came."""
        with open(os.path.join(self.control, "in.txt"), "a", encoding="utf-8") as handle:
            handle.write(command + "\n")
        end = time.time() + COMMAND_TIMEOUT
        while time.time() < end:
            lines = self._lines()
            # Lines not starting "> " go on the answer before them (a result
            # of several lines), so they're passed over here.
            while self.read < len(lines) and not lines[self.read].startswith("> "):
                self.read += 1
            if len(lines) > self.read:
                line = lines[self.read]
                self.read += 1
                time.sleep(0.2)
                lines = self._lines()
                while self.read < len(lines) and not lines[self.read].startswith("> "):
                    line += "\n" + lines[self.read]
                    self.read += 1
                return line
            if self.process.poll() is not None:
                return None
            time.sleep(0.2)
        return None

    def stop(self):
        try:
            self.run("quit")
            self.process.wait(timeout=30)
        except Exception:
            pass
        # The console exe starts the game as a child of its own.
        for pid in (self.child, self.process.pid):
            if pid:
                subprocess.run(["taskkill", "/F", "/PID", str(pid)], capture_output=True)
        self.log.close()

    def errors(self):
        with open(self.log_path, encoding="utf-8", errors="replace") as handle:
            lines = handle.read().splitlines()
        found = []
        for i, line in enumerate(lines):
            if ERROR.search(line) and not NOT_ERRORS.search(line):
                where = lines[i + 1].strip() if i + 1 < len(lines) else ""
                found.append(line.strip() + ("  " + where if where.startswith("at:") else ""))
        return found


def result_of(command, line):
    """What a RemoteControl output line says the command did."""
    head = "> " + command
    if line.startswith(head + ": "):
        return line[len(head) + 2:]
    if line.startswith(head):
        return line[len(head):].strip()
    return line


def play(name, window, keep):
    character, steps = read_check(os.path.join(CHECKS, name + ".check"))
    started = time.time()
    game = Game(name, character, window)
    problems = []
    try:
        if not game.wait_ready():
            problems.append("the game didn't start (see %s)" % game.log_path)
        else:
            for number, command, kind, expected in steps:
                line = game.run(command)
                if line is None:
                    problems.append("line %d, %s: no answer (the game stopped or hung)" % (number, command))
                    break
                result = result_of(command, line)
                failed = result.startswith("!") or result.startswith("error:")
                if kind == "=>":
                    if result != expected:
                        problems.append("line %d, %s: got %r, wanted %r" % (number, command, result, expected))
                elif kind == "=~":
                    if expected not in result:
                        problems.append("line %d, %s: got %r, wanted it to hold %r" % (number, command, result, expected))
                elif kind == "!~":
                    if expected in result:
                        problems.append("line %d, %s: got %r, which holds %r" % (number, command, result, expected))
                elif failed:
                    problems.append("line %d, %s: %s" % (number, command, result))
    finally:
        if not keep:
            game.stop()
    problems += ["log: " + error for error in game.errors()]
    return problems, time.time() - started


def main(argv):
    window = "--window" in argv
    keep = "--keep" in argv
    names = [a for a in argv if not a.startswith("--")]
    if not names:
        names = sorted(f[:-6] for f in os.listdir(CHECKS) if f.endswith(".check"))
    failed = 0
    for name in names:
        print("%-24s" % name, end="", flush=True)
        problems, seconds = play(name, window, keep)
        if problems:
            failed += 1
            print("FAILED (%.0f s)" % seconds)
            for problem in problems:
                print("    " + problem)
        else:
            print("ok (%.0f s)" % seconds)
    print("%d of %d checks passed" % (len(names) - failed, len(names)))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
