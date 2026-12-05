#!/usr/bin/env python3
"""Makes the OrderBook(); showcase film from YOUR engine.

    python3 showcase/make.py --name "Labern"                  measures mine/, writes showcase/OrderBook.mp4
    python3 showcase/make.py --dir reference --draft           a draft from the finished reference

Every number in the film is measured here, from the engine being shown: its line
count, its tests, its speed, the attacks it survived. A claim that cannot be
measured is not made, and a check that fails is shown as failing.

Takes about ten minutes: it builds the engine twice (once with the memory and
arithmetic checkers), runs every test and attack, records the trading page running
on it, then films the scenes.
"""

from __future__ import annotations

import argparse
import datetime
import json
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
WIDTH, HEIGHT = 1920, 1080


def say(text: str) -> None:
    print(f"\033[1m·\033[0m {text}", flush=True)


def run(command: list, **options) -> subprocess.CompletedProcess:
    return subprocess.run([str(c) for c in command], capture_output=True, text=True, **options)


def build(engine: Path, folder: Path, sanitize: bool) -> Path:
    """Builds the engine in `engine` with the reference's CMake file. Returns the build folder."""
    flags = ["-DCMAKE_BUILD_TYPE=Debug", "-DOB_SANITIZE=ON"] if sanitize else ["-DCMAKE_BUILD_TYPE=Release"]
    configure = run(["cmake", "-S", ROOT / "reference", "-B", folder, "-G", "Ninja",
                     f"-DOB_ENGINE_DIR={engine.resolve()}", *flags])
    if configure.returncode != 0:
        sys.exit("cmake could not configure the build:\n" + configure.stderr[-2000:])
    made = run(["cmake", "--build", folder])
    if made.returncode != 0:
        sys.exit("the engine does not build cleanly with warnings as errors:\n" + made.stdout[-3000:])
    return folder


def code_lines(engine: Path) -> tuple[int, int]:
    files = sorted((engine / "include" / "ob").glob("*.h")) + sorted((engine / "src").glob("*.cpp"))
    code = sum(1 for f in files for line in f.read_text().splitlines()
               if line.strip() and not line.strip().startswith("//"))
    return len(files), code


def measure(engine: Path, work: Path) -> dict:
    data: dict = {}
    data["files"], data["code_lines"] = code_lines(engine)

    say("checking every file in writing order")
    checked = run([sys.executable, ROOT / "check.py", engine.relative_to(ROOT)], cwd=ROOT)
    found = re.search(r"(\d+) of (\d+) files", checked.stdout)
    data["files_passing"] = int(found.group(1)) if found else 0
    if data["files_passing"] != 23:
        sys.exit(f"check.py says {data['files_passing']} of 23 files pass. Finish those first.\n{checked.stdout[-1500:]}")

    say("building with warnings as errors")
    release = build(engine, work / "release", sanitize=False)
    data["warnings_clean"] = True
    version = run(["c++", "--version"]).stdout
    number = re.search(r"(\d+)\.\d+(\.\d+)?", version)
    major = number.group(1) if number else ""
    data["compiler"] = ("Apple Clang " if "Apple" in version else "Clang " if "clang" in version else "GCC ") + major

    say("running the tests")
    tests = run([release / "ob_tests"])
    passed = re.search(r"All tests passed \(([\d,]+) assertions? in (\d+) test cases?\)", tests.stdout)
    data["tests_pass"] = bool(passed)
    data["assertions"] = int(passed.group(1).replace(",", "")) if passed else 0
    data["tests"] = int(passed.group(2)) if passed else int((re.search(r"test cases:\s*(\d+)", tests.stdout) or [0, 0])[1])

    say("running the tests again under the memory and arithmetic checkers")
    checked_build = build(engine, work / "sanitize", sanitize=True)
    sanitized = run([checked_build / "ob_tests"])
    data["sanitizers_clean"] = sanitized.returncode == 0 and "runtime error" not in sanitized.stderr

    say("timing it")
    bench = run([release / "ob_bench"]).stdout
    ops = re.search(r"exchange \(in process\)\s+(\d+) operations\s+[\d.]+ s\s+([\d.]+) million/s", bench)
    median = re.search(r"median (\d+) ns", bench)
    data["ops_millions"] = f"{float(ops.group(2)):.1f}" if ops else "?"
    data["median_ns"] = int(median.group(1)) if median else 0
    # the comparisons anyone can feel: a blink lasts about a third of a second;
    # light covers 0.2998 metres in a nanosecond
    data["per_blink"] = f"{round(float(ops.group(2)) * 1e6 * 0.3 / 1e5) * 1e5:,.0f}" if ops else "?"
    data["light_metres"] = f"{round(data['median_ns'] * 0.2998)} m"

    say("attacking it (a few minutes)")
    attacks = run([sys.executable, ROOT / "attacks" / "attack_engine.py", release / "orderbook"], timeout=1800).stdout
    score = re.search(r"(\d+) held, (\d+) weak, (\d+) broken", attacks)
    data["attacks_held"], data["attacks_weak"], data["attacks_broken"] = (int(x) for x in score.groups()) if score else (0, 0, 99)

    # every order in the storm tests is followed by a full audit of the exchange
    storm = (ROOT / "reference" / "tests" / "test_storm.cpp").read_text()
    data["audits"] = sum(int(n.replace("'", "")) for n in re.findall(r"run_storm\(exchange, id, ([\d']+),", storm)) + 20_000
    data["audits_fmt"] = f"{data['audits']:,}"
    data["stocks"] = len(json.loads((ROOT / "platform" / "config.json").read_text())["symbols"])
    data["engine_binary"] = str(release / "orderbook")
    return data


def record_demo(engine_binary: str, out: Path) -> float:
    """Runs the trading page on this engine and films it. Returns the clip's length in seconds."""
    say("recording the trading page running on this engine")
    port = 8090
    with tempfile.TemporaryDirectory() as folder:
        gateway = subprocess.Popen([sys.executable, ROOT / "platform" / "gateway.py", "--engine", engine_binary,
                                    "--journal", Path(folder) / "journal", "--history", "6", "--port", str(port)],
                                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try:
            for _ in range(120):
                if run(["curl", "-s", "-o", "/dev/null", "-w", "%{http_code}", f"http://127.0.0.1:{port}/api/state"]).stdout == "200":
                    break
                time.sleep(1)
            done = run(["node", HERE / "record-demo.js", f"http://127.0.0.1:{port}/", folder], timeout=600)
            if done.returncode != 0:
                sys.exit("could not record the trading page:\n" + done.stderr[-1500:])
            webm = next(Path(folder).glob("*.webm"))
            run(["ffmpeg", "-loglevel", "error", "-y", "-i", webm, "-vf", f"scale={WIDTH - 220}:-2,fps=30",
                 "-c:v", "libx264", "-preset", "slow", "-crf", "24", "-pix_fmt", "yuv420p", "-an", out])
        finally:
            gateway.terminate()
            gateway.wait(timeout=15)
    length = run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", out]).stdout
    return float(length or 0)


def film(data: dict, work: Path, out: Path) -> None:
    say("filming the scenes")
    page = (HERE / "scenes.html").read_text().replace("/*DATA*/{}", json.dumps(data))
    stage = work / "stage"
    stage.mkdir(exist_ok=True)
    (stage / "index.html").write_text(page)
    shutil.copy(HERE / "dm-sans.woff2", stage)
    shutil.copy(work / "demo.mp4", stage / "demo.mp4")
    done = run(["node", HERE / "record-scenes.js", stage / "index.html", work / "raw"], timeout=900)
    if done.returncode != 0:
        sys.exit("could not film the scenes:\n" + done.stderr[-1500:])
    raw = next((work / "raw").glob("*.webm"))
    run(["ffmpeg", "-loglevel", "error", "-y", "-ss", "0.4", "-i", raw, "-c:v", "libx264", "-preset", "slow",
         "-crf", "20", "-pix_fmt", "yuv420p", "-movflags", "+faststart", "-an", out])


def main() -> None:
    parser = argparse.ArgumentParser(description="Make the OrderBook(); showcase film")
    parser.add_argument("--dir", default="mine", help="the engine to measure and show (default: mine)")
    parser.add_argument("--name", default="Labern")
    parser.add_argument("--out", default=str(HERE / "OrderBook.mp4"))
    parser.add_argument("--draft", action="store_true", help="mark every frame DRAFT")
    arguments = parser.parse_args()

    engine = (ROOT / arguments.dir).resolve()
    with tempfile.TemporaryDirectory() as folder:
        work = Path(folder)
        data = measure(engine, work)
        data.update(name=arguments.name, first=arguments.name.split()[0], draft=arguments.draft,
                    finished=datetime.date.today().strftime("%B %Y"))
        again = ROOT / "again"
        if again.is_dir():
            rebuilt = run([sys.executable, ROOT / "check.py", "again"], cwd=ROOT).stdout
            data["rebuilt"] = "23 of 23 files" in rebuilt
        data["demo_seconds"] = min(24, max(12, round(record_demo(data["engine_binary"], work / "demo.mp4")) - 10))
        data["demo_start"] = 22
        (HERE / "last-measurement.json").write_text(json.dumps(data, indent=2))
        film(data, work, Path(arguments.out))
    say(f"done: {arguments.out}")


if __name__ == "__main__":
    main()
