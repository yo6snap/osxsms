#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Olivier Parra
# SPDX-FileContributor: Claude (Anthropic)
# SPDX-License-Identifier: MIT
"""Fetches the files of the bench, listed in bench/tests.txt: the test programs
and the homebrew games. They go to ~/Library/Caches/osxsms/test-files, outside
the repository, and each one must have its SHA-256. The programs of our own join
them, made from the repository, ready for the emulator or for a console.

  python3 tools/fetch.py                downloads the files that are missing
  python3 tools/fetch.py --from DIR...  takes them from these folders instead

A file that is already there, with its SHA-256, is kept. A busy server gets two
more tries, ten seconds apart. What still fails can be fetched later, by running
the script again, or downloaded with a browser and taken with --from: a file
can have its name in tests.txt, or the name that its url gives it.
"""

import argparse
import importlib.util
import os
import shutil
import subprocess
import sys
import tempfile
import time
from urllib.parse import unquote, urlsplit

BENCH = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "bench", "bench.py")


def load_bench():
    spec = importlib.util.spec_from_file_location("bench", BENCH)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def names(test):
    """The name of the file in tests.txt, then the one that its url gives it."""
    from_url = unquote(os.path.basename(urlsplit(test["url"]).path))
    return [test["file"]] + ([from_url] if from_url != test["file"] else [])


def main():
    sys.stdout.reconfigure(line_buffering=True)  # in order with stderr, even in a file
    parser = argparse.ArgumentParser(prog="fetch.py", description=__doc__.split("\n\n")[0],
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--from", dest="folders", nargs="+", metavar="DIR",
                        help="take the files from these folders instead of downloading them")
    arguments = parser.parse_args()
    bench = load_bench()
    try:
        tests = bench.read_tests()
    except bench.Failure as failure:
        print(f"fetch: {failure}", file=sys.stderr)
        return 2
    os.makedirs(bench.FILES, exist_ok=True)
    failed = downloads = gave_up = 0
    for test in tests:
        name = test["file"]
        target = os.path.join(bench.FILES, name)
        if os.path.isfile(target) and bench.sha256(target) == test["sha256"]:
            print(f"kept        {name}")
            continue
        if "rom" in test:
            with open(target, "wb") as f:
                f.write(test["rom"])
            print(f"made        {name}")
            continue
        handle, partial = tempfile.mkstemp(dir=bench.FILES, prefix=".partial-")
        os.close(handle)
        try:
            if arguments.folders:
                sources = [os.path.join(folder, each) for folder in arguments.folders
                           for each in names(test)]
                found = [source for source in sources if os.path.isfile(source)]
                if not found:
                    raise OSError(f"not in {', '.join(arguments.folders)}")
                shutil.copyfile(found[0], partial)
                how = "copied"
            else:
                # Three tries. Not curl --retry: over HTTP/2, curl 8.7 ends a 503 with
                # code 56 instead of 22, and then --retry does not try again.
                for attempt in range(3):
                    if downloads:
                        time.sleep(10 if attempt else 2)  # one request at a time, gently
                    downloads += 1
                    curl = subprocess.run(["curl", "--silent", "--show-error", "--fail",
                                           "--location", "--max-time", "60",
                                           "--output", partial, test["url"]])
                    if curl.returncode == 0:
                        break
                else:
                    raise subprocess.CalledProcessError(curl.returncode, "curl")
                how = "downloaded"
            if bench.sha256(partial) != test["sha256"]:
                raise ValueError("it is not the expected file: its SHA-256 differs")
            os.replace(partial, target)
            print(f"{how:11} {name}")
        except subprocess.CalledProcessError as error:
            print(f"FAILED      {name}: three tries, the last with code {error.returncode}",
                  file=sys.stderr)
            failed += 1
            gave_up += 1
        except (OSError, ValueError) as error:
            print(f"FAILED      {name}: {error}", file=sys.stderr)
            failed += 1
        finally:
            if os.path.exists(partial):
                os.remove(partial)
    print(f"In {bench.FILES}.")
    if gave_up:
        print("Run fetch.py again later: it keeps the files that are there. Or download the "
              "missing ones with a browser, from their url in bench/tests.txt, and give "
              "their folder to --from.", file=sys.stderr)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
