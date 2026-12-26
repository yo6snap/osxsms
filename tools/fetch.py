#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Olivier Parra
# SPDX-FileContributor: Claude (Anthropic)
# SPDX-License-Identifier: MIT
"""Fetches the files of the bench, listed in bench/tests.txt: the test programs
and the homebrew games. They go to ~/Library/Caches/osxsms/test-files, outside
the repository, and each one must have its SHA-256. The programs of our own join
them, made from the repository, ready for the emulator or for a console.

  python3 tools/fetch.py                downloads the files that are missing
  python3 tools/fetch.py --covers DIR   does the same for the covers that their
                                        authors let us show, in tools/covers.txt
  python3 tools/fetch.py --from DIR...  takes the files from these folders

A file that is already there, with its SHA-256, is kept. A busy server gets two
more tries, ten seconds apart. What still fails can be fetched later, by running
the script again, or downloaded with a browser and taken with --from: a file
can have its name in the list, or the name that its url gives it.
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

HERE = os.path.dirname(os.path.abspath(__file__))
BENCH = os.path.join(os.path.dirname(HERE), "bench", "bench.py")
COVERS = os.path.join(HERE, "covers.txt")


def load_bench():
    spec = importlib.util.spec_from_file_location("bench", BENCH)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def read_covers():
    """The covers of covers.txt, as dictionaries of their keys."""
    covers = []
    with open(COVERS, encoding="utf-8") as f:
        for line in f:
            if line.strip() and not line.startswith("#"):
                key, _, value = line.strip().partition(" ")
                if key == "cover":
                    covers.append({})
                covers[-1][key] = value.strip()
    return covers


def names(item):
    """The name of the file in the list, then the one that its url gives it."""
    from_url = unquote(os.path.basename(urlsplit(item["url"]).path))
    return [item["file"]] + ([from_url] if from_url != item["file"] else [])


def main():
    sys.stdout.reconfigure(line_buffering=True)  # in order with stderr, even in a file
    parser = argparse.ArgumentParser(prog="fetch.py", description=__doc__.split("\n\n")[0],
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--covers", metavar="DIR",
                        help="fetch the covers of tools/covers.txt instead, to this folder")
    parser.add_argument("--from", dest="folders", nargs="+", metavar="DIR",
                        help="take the files from these folders instead of downloading them")
    arguments = parser.parse_args()
    bench = load_bench()
    try:
        if arguments.covers:
            listed, items = "tools/covers.txt", read_covers()
            target_folder = os.path.expanduser(arguments.covers)
        else:
            listed, items = "bench/tests.txt", bench.read_tests()
            target_folder = bench.FILES
        os.makedirs(target_folder, exist_ok=True)
    except (bench.Failure, OSError) as failure:
        print(f"fetch: {failure}", file=sys.stderr)
        return 2
    failed = downloads = gave_up = 0
    for item in items:
        name = item["file"]
        target = os.path.join(target_folder, name)
        if os.path.isfile(target) and bench.sha256(target) == item["sha256"]:
            print(f"kept        {name}")
            continue
        if arguments.covers and os.path.exists(target):  # in a folder of the player
            print(f"FAILED      {name}: another file has this name, and it stays", file=sys.stderr)
            failed += 1
            continue
        if "rom" in item:
            with open(target, "wb") as f:
                f.write(item["rom"])
            print(f"made        {name}")
            continue
        handle, partial = tempfile.mkstemp(dir=target_folder, prefix=".partial-")
        os.close(handle)
        try:
            if arguments.folders:
                sources = [os.path.join(folder, each) for folder in arguments.folders
                           for each in names(item)]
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
                                           "--output", partial, item["url"]])
                    if curl.returncode == 0:
                        break
                else:
                    raise subprocess.CalledProcessError(curl.returncode, "curl")
                how = "downloaded"
            if bench.sha256(partial) != item["sha256"]:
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
    print(f"In {target_folder}.")
    if gave_up:
        print("Run fetch.py again later: it keeps the files that are there. Or download the "
              f"missing ones with a browser, from their url in {listed}, and give "
              "their folder to --from.", file=sys.stderr)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
