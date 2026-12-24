#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Olivier Parra
# SPDX-FileContributor: Claude (Anthropic)
# SPDX-License-Identifier: MIT
"""The bench: the core of osxsms alone, played by scripts, compared with its
references.

  python3 bench/bench.py check [NAME...]
      Runs the tests, all of them or those named, and compares each one with
      its reference. The exit status is 1 when one of them differs.

  python3 bench/bench.py record [NAME...]
      Runs the tests and writes their references in bench/references. A commit
      that changes a reference does nothing else, and says why.

  python3 bench/bench.py show NAME [BEFORE [AFTER]] [--frames LIST]
      Writes pictures of the game NAME as PNG files, and its sound as a WAV
      file, in ~/Library/Caches/osxsms/show/NAME. A program that writes its
      results on the screen is shown as a game. BEFORE and AFTER are versions
      that git knows, like HEAD or HEAD~1; without AFTER, the files as they are
      now. With BEFORE, the pictures of both are also put side by side, with
      the pixels that changed. LIST is "all", or frames and ranges like
      "1,600-660"; by default, twelve frames, taken among those whose picture
      changed, if any.

The emulator is built for arm64 and x86_64. check and record play each test on
each slice that this Mac can run, x86_64 under Rosetta on Apple silicon: check
compares every slice with the same reference, and record writes a reference
only when the slices agree. show plays the slice of this Mac.

The tests are listed in bench/tests.txt. Their files are not in the repository,
except the programs of our own: python3 tools/fetch.py downloads them into
~/Library/Caches/osxsms/test-files. Without its file, a test is skipped, and
says so.
"""

import argparse
import concurrent.futures
import difflib
import glob
import hashlib
import io
import os
import shutil
import struct
import subprocess
import sys
import tarfile
import tempfile
import time
import wave
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
CORE = os.path.join(ROOT, "osxsms", "emu")
TESTS = os.path.join(HERE, "tests.txt")
REFERENCES = os.path.join(HERE, "references")
CACHE = os.path.expanduser("~/Library/Caches/osxsms")
FILES = os.path.join(CACHE, "test-files")
SHOW = os.path.join(CACHE, "show")

# The flags of the emulator for its core, in Release. The warnings of the core
# belong to the build of the emulator: here, -w hides them, and -Wl,-w hides
# those of the linker, which aligns down the globals of its headers.
CFLAGS = ["-Os", "-std=gnu99", "-DLSB_FIRST", "-DALIGN_DWORD"]
WIDTH, HEIGHT, RATE = 256, 192, 22050

# The slices of the emulator. The bench plays those that this Mac can run: on
# Apple silicon, x86_64 runs under Rosetta.
SLICES = ("arm64", "x86_64")

KEYS = {
    "zex": ("title",),
    "screen": ("title", "frames", "keys", "pages"),
    "game": ("title", "frames", "keys"),
}
# Where the file of a test comes from: a download, or a "program" of our own, in
# the repository.
DOWNLOAD = ("file", "sha256", "url")
# What a reference keeps of its test, to know that it still belongs to it.
RECORDED = {
    "zex": ("file", "sha256"),
    "screen": ("file", "sha256", "frames", "keys", "pages"),
    "game": ("file", "sha256", "frames", "keys"),
}
# What the lines of a reference are.
LINES = {
    "zex": "what the program prints",
    "screen": "for each page, its frame and the CRC-32 of its picture, then its text",
    "game": "each frame, the CRC-32 of its picture and the CRC-32 of its sound",
}


class Failure(Exception):
    pass


# --- Tests and their files -------------------------------------------------

def read_tests(path=TESTS):
    """The tests of tests.txt, in their order, as dictionaries of their keys."""
    tests, test = [], None
    with open(path, encoding="utf-8") as f:
        for number, line in enumerate(f, 1):
            if not line.strip() or line.startswith("#"):
                continue
            key, _, value = line.strip().partition(" ")
            value, where = value.strip(), f"{path}:{number}"
            if key in KEYS:
                test = {"kind": key, "name": value, "where": where}
                tests.append(test)
            elif test is None or key not in (*KEYS[test["kind"]], *DOWNLOAD, "program"):
                raise Failure(f"{where}: {key!r} is not expected here")
            elif key == "keys":
                test["keys"] = test["keys"] + "," + value if "keys" in test else value
            elif key in test:
                raise Failure(f"{where}: {key!r} is given twice")
            else:
                test[key] = value
    names = set()
    for test in tests:
        source = ("program",) if "program" in test else DOWNLOAD
        missing = [key for key in (*KEYS[test["kind"]], *source) if key not in test]
        if missing:
            raise Failure(f"{test['where']}: {test['name']} has no {', '.join(missing)}")
        if "program" in test:
            if any(key in test for key in DOWNLOAD):
                raise Failure(f"{test['where']}: {test['name']} is a program of the repository, "
                              f"without {', '.join(DOWNLOAD)}")
            test["rom"] = rom(os.path.join(HERE, test["program"]))
            test["file"] = os.path.splitext(os.path.basename(test["program"]))[0] + ".sms"
            test["sha256"] = hashlib.sha256(test["rom"]).hexdigest()
        if test["name"] in names:
            raise Failure(f"{test['where']}: there is already a test {test['name']}")
        if "frames" in test and not test["frames"].isdigit():
            raise Failure(f"{test['where']}: the frames of {test['name']} are not a number")
        names.add(test["name"])
    return tests


def select(tests, names):
    if not names:
        return tests
    known = {test["name"]: test for test in tests}
    unknown = [name for name in names if name not in known]
    if unknown:
        raise Failure(f"no test {', '.join(unknown)}. The tests: {', '.join(known)}")
    return [known[name] for name in names]


def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def rom(path):
    """The 32 KB of a program of our own, from what its assembler wrote: lines
    of bytes in hexadecimal, each with its address and its checksum (Intel HEX).
    The American console starts a game only if the header at 0x7FF0 holds the
    sum of the bytes before it: the assembler does not know it, so it is added
    here."""
    data = bytearray(0x8000)
    try:
        with open(path, encoding="ascii") as f:
            for number, line in enumerate(f, 1):
                try:
                    record = bytes.fromhex(line.strip().removeprefix(":"))
                    size, start, kind = record[0], record[1] << 8 | record[2], record[3]
                except (ValueError, IndexError):
                    raise Failure(f"{path}:{number}: this is not Intel HEX") from None
                if len(record) != size + 5 or sum(record) & 0xFF or start + size > len(data):
                    raise Failure(f"{path}:{number}: this line is damaged")
                if kind == 0:
                    data[start:start + size] = record[4:4 + size]
    except (OSError, UnicodeDecodeError) as error:
        raise Failure(f"{path}: {error}") from None
    data[0x7FFA:0x7FFC] = (sum(data[:0x7FF0]) & 0xFFFF).to_bytes(2, "little")
    return bytes(data)


def test_file(test, out):
    """The path of the file of a test, and None; or None, and why not. A program
    of our own is written in the folder given."""
    if "rom" in test:
        path = os.path.join(out, test["file"])
        with open(path, "wb") as f:
            f.write(test["rom"])
        return path, None
    path = os.path.join(FILES, test["file"])
    if not os.path.isfile(path):
        return None, f"{test['file']} is missing: python3 tools/fetch.py downloads it"
    if sha256(path) != test["sha256"]:
        return None, f"{test['file']} is not the expected file: python3 tools/fetch.py fetches it again"
    return path, None


# --- Building and running the drivers ----------------------------------------

def run(command, name=None, **options):
    result = subprocess.run(command, capture_output=True, text=True, **options)
    if result.returncode:
        raise Failure(f"{name or os.path.basename(command[0])} failed:\n{result.stderr}")
    return result


def compile_(command, **options):
    sys.stderr.write(run(["xcrun", "clang", *command], **options).stderr)


def slices():
    """The slices that this Mac can run, and why it cannot run the others."""
    runnable, others = [], []
    for arch in SLICES:
        if subprocess.run(["arch", "-" + arch, "/usr/bin/true"], capture_output=True).returncode == 0:
            runnable.append(arch)
        elif arch == "x86_64":
            others.append("x86_64 not played: Rosetta is not installed "
                          "(softwareupdate --install-rosetta)")
        else:
            others.append(f"{arch} not played: this Mac cannot run it")
    if not runnable:
        raise Failure("this Mac can run none of the slices")
    return runnable, others


def build(core, drivers, out, programs=("play", "zex"), arches=()):
    """Builds the drivers of a version: its core, compiled as the emulator
    compiles it, and play.c or zex.c around it, for the slices given, or else
    for this Mac. Returns their paths."""
    flags = [flag for arch in arches for flag in ("-arch", arch)]
    includes = []
    for folder in ("common", "cpu", "vm", "sound", "host"):
        includes += ["-isystem", os.path.join(core, folder)]
    sources = [os.path.join(core, "cpu", "z80.c")]
    for folder in ("vm", "sound", "host"):
        sources += sorted(glob.glob(os.path.join(core, folder, "*.c")))
    objects = os.path.join(out, "objects")
    os.makedirs(objects)
    compile_(["-c", *flags, *CFLAGS, "-w", *includes, *sources], cwd=objects)
    paths = []
    for program in programs:
        path = os.path.join(out, program)
        if program == "play":
            inputs = sorted(glob.glob(os.path.join(objects, "*.o"))) + ["-lz"]
        else:
            inputs = [os.path.join(objects, "z80.o")]
        compile_([*flags, *CFLAGS, "-Wall", "-Wextra", "-Wl,-w", *includes,
                  os.path.join(drivers, program + ".c"), *inputs, "-o", path])
        paths.append(path)
    return paths


def git(*arguments):
    return subprocess.run(["git", "-C", ROOT, *arguments], capture_output=True, text=True)


def extract(version, into):
    """Writes the core and the drivers of a version that git knows into a
    folder. Returns the folder of the core, the folder of the drivers, and
    the short name of the commit. A version older than the bench is played by
    the drivers as they are now."""
    found = git("rev-parse", "--verify", "--quiet", version + "^{commit}")
    if found.returncode:
        raise Failure(f"git does not know the version {version}")
    commit = found.stdout.strip()
    for core in ("osxsms/emu", "osxsms/osxsms/emu"):
        if git("cat-file", "-e", f"{commit}:{core}/cpu/z80.c").returncode == 0:
            break
    else:
        raise Failure(f"{version} has no core")
    paths = [core]
    if git("cat-file", "-e", f"{commit}:bench/play.c").returncode == 0:
        paths.append("bench")
    archive = subprocess.run(["git", "-C", ROOT, "archive", "--format=tar", commit, *paths],
                             capture_output=True, check=True).stdout
    with tarfile.open(fileobj=io.BytesIO(archive)) as tar:
        tar.extractall(into)
    drivers = os.path.join(into, "bench") if "bench" in paths else HERE
    short = git("rev-parse", "--short", commit).stdout.strip()
    return os.path.join(into, core), drivers, short


def on(arch, command):
    """A command run on the slice given, or else on that of this Mac, and its
    name for the messages."""
    name = os.path.basename(command[0])
    if arch is None:
        return command, name
    return ["arch", "-" + arch, *command], f"{name} on {arch}"


def play(program, test, path, pictures=None, frames=(), sound=None, arch=None):
    """Plays a game. Returns a line per frame: its number, the CRC-32 of its
    picture, the CRC-32 of its sound. Writes the pictures of the frames given,
    and the whole sound, into the files given."""
    command = [program, path, test["frames"], test["keys"]]
    if pictures and frames:
        command += [pictures, ",".join(map(str, frames))]
    if sound:
        command.append(sound)
    return run(*on(arch, command)).stdout.splitlines()


def read_pages(program, test, path, arch=None):
    """Plays a program that writes its results on the screen. Returns, for each
    of its pages, a line with its frame and the CRC-32 of its picture, then the
    lines of its text."""
    pages = frame_list(test["pages"], int(test["frames"]))
    command = [program, "-text", ",".join(map(str, pages)), path, test["frames"], test["keys"]]
    return run(*on(arch, command)).stdout.splitlines()


def zex(program, path, arch=None):
    """Runs a Z80 test program. Returns the lines that it prints."""
    return run(*on(arch, [program, path])).stdout.splitlines()


# --- References ----------------------------------------------------------------

def reference_path(test):
    return os.path.join(REFERENCES, test["name"] + ".txt")


def read_reference(test):
    """The keys and the lines of the reference of a test, or None."""
    try:
        with open(reference_path(test), encoding="utf-8") as f:
            head, _, body = f.read().partition("\n\n")
    except FileNotFoundError:
        return None
    keys = {}
    for line in head.splitlines():
        if line and not line.startswith("#"):
            key, _, value = line.partition(" ")
            keys[key] = value.strip()
    return keys, body.splitlines()


def write_reference(test, lines):
    # REUSE-IgnoreStart
    head = [f"# SPDX-FileCopyrightText: {time.strftime('%Y')} Olivier Parra",
            "# SPDX-License-Identifier: MIT",
            "#",
            f"# The reference of {test['name']}, written by python3 bench/bench.py record.",
            f"# After the blank line: {LINES[test['kind']]}."]
    # REUSE-IgnoreEnd
    head += [f"{key:7} {test[key]}".rstrip() for key in RECORDED[test["kind"]]]
    os.makedirs(REFERENCES, exist_ok=True)
    with open(reference_path(test), "w", encoding="utf-8") as f:
        f.write("\n".join(head) + "\n\n" + "\n".join(lines) + "\n")


def changed_frames(old, new, column):
    """The frames whose picture (column 1) or sound (column 2) differ."""
    return [int(b.split()[0]) for a, b in zip(old, new) if a.split()[column] != b.split()[column]]


def count(number, noun):
    """A number and its noun: 1 frame, 2 frames."""
    return f"{number} {noun}{'' if number == 1 else 's'}"


def summary(test, lines):
    if test["kind"] == "game":
        return count(len(lines), "frame")
    passed = sum("  OK" in line or line.endswith(" Ok.") for line in lines)
    failed = sum("ERROR" in line or line.endswith(" Error.") for line in lines)
    return f"{passed} OK, {failed} ERROR"


def differences(test, old, new):
    """What changed between two runs of a test, in words, or None."""
    if old == new:
        return None
    if test["kind"] != "game":
        changes = [line for line in difflib.unified_diff(old, new, lineterm="", n=0)
                   if line[:1] in "+-" and not line.startswith(("+++", "---"))]
        return "the program prints other lines:\n" + "\n".join("      " + line for line in changes[:20])
    if len(old) != len(new):
        return f"{count(len(new), 'frame')} instead of {len(old)}"
    parts = []
    for column, what in ((1, "pictures"), (2, "sounds")):
        frames = changed_frames(old, new, column)
        if frames:
            parts.append(f"{what} differ in {count(len(frames), 'frame')}, from frame {frames[0]}")
    return ", ".join(parts)


# --- Commands ------------------------------------------------------------------

def run_tests(tests, arches):
    """Runs the tests on each slice given, all at the same time. Returns, for
    each test, its lines by slice, and None; or None, and why it was skipped."""
    with tempfile.TemporaryDirectory() as out:
        files = [test_file(test, out) for test in tests]
        jobs = [(test, path, arch) for test, (path, _) in zip(tests, files) if path for arch in arches]
        play_program, zex_program = build(CORE, HERE, out, arches=arches)

        def one(job):
            test, path, arch = job
            if test["kind"] == "zex":
                return zex(zex_program, path, arch=arch)
            if test["kind"] == "screen":
                return read_pages(play_program, test, path, arch=arch)
            return play(play_program, test, path, arch=arch)

        with concurrent.futures.ThreadPoolExecutor(max_workers=os.cpu_count()) as pool:
            done = iter(pool.map(one, jobs))
            results = []
            for path, why in files:
                if path is None:
                    results.append((None, why))
                else:
                    results.append(({arch: next(done) for arch in arches}, None))
    return results


def verdict(test, reference, lines):
    """Why the lines of a test are not those of its reference, or None."""
    if reference is None:
        return f"no reference: python3 bench/bench.py record {test['name']}"
    keys, old = reference
    other = [key for key in RECORDED[test["kind"]] if keys.get(key) != test[key]]
    if other:
        return (f"its {' and '.join(other)} changed since its reference was recorded: "
                f"record it again, in a commit that says why")
    return differences(test, old, lines)


def check(names):
    tests = select(read_tests(), names)
    arches, others = slices()
    start = time.time()
    results = run_tests(tests, arches)
    width = max(len(test["name"]) for test in tests)
    same = different = skipped = 0
    for test, (runs, why) in zip(tests, results):
        name = test["name"].ljust(width)
        if runs is None:
            print(f"{name}  skipped: {why}")
            skipped += 1
            continue
        reference = read_reference(test)
        messages = {arch: verdict(test, reference, lines) for arch, lines in runs.items()}
        if not any(messages.values()):
            print(f"{name}  same as its reference: {summary(test, runs[arches[0]])}")
            same += 1
            continue
        if len(set(messages.values())) == 1:
            message = messages[arches[0]]
        else:
            message = "; ".join(f"on {arch}, {text or 'the same as its reference'}"
                                for arch, text in messages.items())
        print(f"{name}  DIFFERENT: {message}")
        different += 1
    print(f"\n{same} same, {different} different, {skipped} skipped, on {' and '.join(arches)}, "
          f"in {time.time() - start:.1f} s.")
    for other in others:
        print(other + ".")
    if different:
        print("To see and hear a game: python3 bench/bench.py show NAME HEAD")
    return 1 if different else 0


def record(names):
    tests = select(read_tests(), names)
    arches, others = slices()
    results = run_tests(tests, arches)
    width = max(len(test["name"]) for test in tests)
    status = 0
    for test, (runs, why) in zip(tests, results):
        name = test["name"].ljust(width)
        if runs is None:
            print(f"{name}  not recorded: {why}")
            status = 1
            continue
        lines = runs[arches[0]]
        disagree = [f"{arch} differs from {arches[0]}: {differences(test, lines, other)}"
                    for arch, other in runs.items() if other != lines]
        if disagree:
            print(f"{name}  not recorded, the slices disagree: {'; '.join(disagree)}")
            status = 1
            continue
        reference = read_reference(test)
        if reference is None:
            before = "new"
        else:
            before = differences(test, reference[1], lines) or "the same as before"
        write_reference(test, lines)
        print(f"{name}  recorded, {summary(test, lines)}: {before}")
    print(f"\nOn {' and '.join(arches)}.")
    for other in others:
        print(other + ".")
    return status


def frame_list(text, total):
    if text == "all":
        return list(range(1, total + 1))
    frames = set()
    for part in text.split(","):
        first, _, last = part.partition("-")
        try:
            first, last = int(first), int(last or first)
        except ValueError:
            raise Failure(f"{text!r} is not a list of frames") from None
        if not 1 <= first <= last <= total:
            raise Failure(f"{part!r}: the frames go from 1 to {total}, the first one before the last")
        frames.update(range(first, last + 1))
    return sorted(frames)


def chosen_frames(total, changed):
    """Twelve frames among those whose picture changed, or across the game."""
    if changed:
        if len(changed) <= 12:
            return changed
        return sorted({changed[round(i * (len(changed) - 1) / 11)] for i in range(12)})
    step = max(1, total // 12)
    return list(range(step, total + 1, step))[:12]


def write_png(path, width, height, rgb):
    rows = b"".join(b"\0" + rgb[y * width * 3:(y + 1) * width * 3] for y in range(height))

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n"
                + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(rows, 6)) + chunk(b"IEND", b""))


def write_wav(path, samples):
    with wave.open(path, "wb") as f:
        f.setnchannels(2)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(samples)


DARKER = bytes(value // 4 for value in range(256))


def side_by_side(before, after):
    """Before, after, and the pixels that changed: magenta on the darkened
    picture of after."""
    gap = 4
    width, line = 3 * WIDTH + 2 * gap, WIDTH * 3
    out = bytearray(b"\x40" * (width * HEIGHT * 3))
    for y in range(HEIGHT):
        a, b = before[y * line:(y + 1) * line], after[y * line:(y + 1) * line]
        changes = bytearray(b.translate(DARKER))
        if a != b:
            for x in range(0, line, 3):
                if a[x:x + 3] != b[x:x + 3]:
                    changes[x:x + 3] = b"\xff\x00\xff"
        row = y * width * 3
        out[row:row + line] = a
        out[row + (WIDTH + gap) * 3:row + (2 * WIDTH + gap) * 3] = b
        out[row + (2 * WIDTH + 2 * gap) * 3:row + width * 3] = changes
    return width, bytes(out)


def show(name, before, after, frames_text):
    test = select(read_tests(), [name])[0]
    if "frames" not in test:
        raise Failure(f"{name} has no picture")
    test = dict(test, kind="game")  # every frame, not only its pages
    total = int(test["frames"])
    with tempfile.TemporaryDirectory() as out:
        path, why = test_file(test, out)
        if path is None:
            raise Failure(why)
        versions = []
        for version in ([before] if before else []) + [after]:
            folder = os.path.join(out, str(len(versions)))
            os.makedirs(folder)
            if version is None:
                core, drivers, label = CORE, HERE, "current"
            else:
                core, drivers, label = extract(version, os.path.join(folder, "tree"))
            if any(label == other for other, _ in versions):
                raise Failure("these are the same version twice")
            versions.append((label, build(core, drivers, folder, ("play",))[0]))
        runs = [play(program, test, path) for _, program in versions]
        changed = changed_frames(runs[0], runs[-1], 1) if before else []
        frames = frame_list(frames_text, total) if frames_text else chosen_frames(total, changed)

        target = os.path.join(SHOW, name)
        shutil.rmtree(target, ignore_errors=True)
        digits = max(4, len(str(total)))
        pictures = {}
        for label, program in versions:
            folder = os.path.join(target, label)
            os.makedirs(folder)
            raw, pcm = os.path.join(out, label + ".rgb"), os.path.join(out, label + ".pcm")
            play(program, test, path, raw, frames, pcm)
            with open(raw, "rb") as f:
                data = f.read()
            size = WIDTH * HEIGHT * 3
            pictures[label] = [data[i * size:(i + 1) * size] for i in range(len(frames))]
            for frame, rgb in zip(frames, pictures[label]):
                write_png(os.path.join(folder, f"{frame:0{digits}}.png"), WIDTH, HEIGHT, rgb)
            with open(pcm, "rb") as f:
                write_wav(os.path.join(folder, "sound.wav"), f.read())
        compared = 0
        if before:
            (first, _), (second, _) = versions
            folder = os.path.join(target, f"{first}-{second}")
            for frame, a, b in zip(frames, pictures[first], pictures[second]):
                if a != b:
                    os.makedirs(folder, exist_ok=True)
                    width, rgb = side_by_side(a, b)
                    write_png(os.path.join(folder, f"{frame:0{digits}}.png"), width, HEIGHT, rgb)
                    compared += 1

    print(f"{name}, {count(total, 'frame')}.")
    if before:
        print(f"{versions[0][0]}, then {versions[1][0]}: "
              f"{differences(test, runs[0], runs[1]) or 'the same pictures and sounds'}.")
    print(f"In {target}:")
    for label, _ in versions:
        print(f"  {label}/  {count(len(frames), 'picture')}, and sound.wav")
    if compared:
        print(f"  {versions[0][0]}-{versions[1][0]}/  {count(compared, 'picture')} that changed: "
              f"before, after, and the pixels that changed, in magenta")
    return 0


def main():
    parser = argparse.ArgumentParser(prog="bench.py", description=__doc__.split("\n\n")[0],
                                     epilog=__doc__.split("\n\n", 1)[1],
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    command = commands.add_parser("check", help="compare the tests with their references")
    command.add_argument("names", nargs="*", metavar="NAME")
    command = commands.add_parser("record", help="write the references of the tests")
    command.add_argument("names", nargs="*", metavar="NAME")
    command = commands.add_parser("show", help="write pictures and sound of a game")
    command.add_argument("name", metavar="NAME")
    command.add_argument("before", nargs="?", metavar="BEFORE")
    command.add_argument("after", nargs="?", metavar="AFTER")
    command.add_argument("--frames", metavar="LIST")
    arguments = parser.parse_args()
    try:
        if arguments.command == "check":
            return check(arguments.names)
        if arguments.command == "record":
            return record(arguments.names)
        return show(arguments.name, arguments.before, arguments.after, arguments.frames)
    except Failure as failure:
        print(f"bench: {failure}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
