"""Run CI captures on independent X displays and publish the usual reports."""

import argparse
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import signal
import subprocess
import sys
import tempfile

import panel_matrix as panel
import smoke_popup
from smoke import popup_runner as popup
from smoke.panel_source import prepare_output

POPUP_WORKERS = 4
WORKERS = range(POPUP_WORKERS + len(panel.BATCHES))
ROOT = smoke_popup.ROOT / "dist/smoke"


def capture(worker, output):
    if worker < POPUP_WORKERS:
        scenarios = popup.SCENARIOS[worker::POPUP_WORKERS]
        args = popup.argument_parser().parse_args([])
        return popup.run_scenarios(scenarios, output / "ci", args, smoke_popup.capture_scenario)
    theme, count = panel.BATCHES[worker - POPUP_WORKERS]
    return panel.capture_batch(output / "panel-matrix", theme, count, False)


def run_worker(worker, result):
    command = ["xvfb-run", "-n", str(99 + worker), "-s", "-screen 0 1280x1024x24",
               sys.executable, "-m", "smoke.ci", "--worker", str(worker), "--result", str(result)]
    return subprocess.run(command, cwd=smoke_popup.ROOT / "scripts").returncode


def popup_passed(rows):
    return (tuple(row["scenario"] for row in rows) == popup.SCENARIOS
            and all(row["passed"] for row in rows))


def report(output, results):
    rows = [row for shard in results[:POPUP_WORKERS] for row in shard]
    order = {scenario: index for index, scenario in enumerate(popup.SCENARIOS)}
    rows.sort(key=lambda row: order[row["scenario"]])
    (output / "ci/results.json").write_text(json.dumps(rows, indent=2) + "\n")
    panels = [row for shard in results[POPUP_WORKERS:] for row in shard]
    panel.write_report(output / "panel-matrix", panels)
    print(f"Captured {len(rows)} popup scenarios and {len(panels)} panel cases.", flush=True)
    return popup_passed(rows) and all(results[POPUP_WORKERS:])


def run():
    output = ROOT
    (output / "ci").mkdir(parents=True)
    prepare_output(output / "panel-matrix", False, smoke_popup.ROOT)
    with tempfile.TemporaryDirectory() as temporary:
        files = [Path(temporary) / f"{worker}.json" for worker in WORKERS]
        with ThreadPoolExecutor(max_workers=len(WORKERS)) as pool:
            statuses = list(pool.map(run_worker, WORKERS, files))
        results = [json.loads(path.read_text()) if path.is_file() else [] for path in files]
        complete = report(output, results)
        return 0 if complete and not any(statuses) else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--worker", type=int, choices=WORKERS)
    parser.add_argument("--result", type=Path)
    args = parser.parse_args()
    if args.worker is None:
        return run()
    signal.signal(signal.SIGTERM, lambda signum, frame: sys.exit(128 + signum))
    if args.result is None:
        parser.error("--worker requires --result")
    rows = capture(args.worker, ROOT)
    with args.result.open("x") as stream:
        json.dump(rows, stream)
    return 0


if __name__ == "__main__":
    sys.exit(main())
