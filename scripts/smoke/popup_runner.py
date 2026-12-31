"""Select popup scenarios and collect their results for local and CI runs."""

import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time

from smoke.fixture_cli import MAX_SCENARIO_TIMEOUT_SECONDS, SCENARIOS

ROOT = Path(__file__).resolve().parents[2]
LOCALES = {"it": "it_IT.UTF-8", "fr": "fr_FR.UTF-8", "de": "de_DE.UTF-8", "es": "es_ES.UTF-8",
           "pt_BR": "pt_BR.UTF-8"}


def attach_capture(main_path, scenario, image_path, language):
    main = main_path.read_text().rstrip()
    if scenario.startswith("panel-vertical"):
        # plasmawindowed has no panel containment. Supply its form-factor input
        # while exercising the unchanged compact renderer and applet adapters.
        expression = "Plasmoid.formFactor === PlasmaCore.Types.Vertical"
        if expression not in main:
            raise RuntimeError("Missing vertical panel adapter")
        main = main.replace(expression, "true")
    if not main.endswith("}"):
        raise RuntimeError("Cannot attach capture to the applet root")
    # The capture alone follows private lifecycle state for synthetic clock probes;
    # the production controller and its read-only API stay unchanged.
    main_path.write_text(main[:-1] + "\n    SmokeCapture {\n        applet: root\n"
                        + "        usageLifecycle: usageController.children[0]\n"
                        + "        cacheRestart: false\n"
                        + (f'        expectedLanguage: {json.dumps(language.replace("_", "-"))}\n'
                           if language and scenario.startswith("ai-insights") else "")
                        + "        scenario: " + json.dumps(scenario) + "\n"
                        + "        imagePath: " + json.dumps(str(image_path)) + "\n    }\n}\n")


def argument_parser():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--scenario", choices=("all",) + SCENARIOS, default="all")
    parser.add_argument("--output", type=Path, help="New artifact directory; default: dist/smoke/run-*")
    parser.add_argument("--timeout", type=int, default=30,
                        help=f"Seconds per scenario, 1–{MAX_SCENARIO_TIMEOUT_SECONDS}")
    parser.add_argument("--renderer", choices=("software", "opengl"), default="software",
                        help="Use opengl for visual review of masked provider icons")
    parser.add_argument("--theme", choices=("light", "dark"),
                        help="Apply a Breeze color scheme; default: the toolkit palette")
    parser.add_argument("--language", choices=tuple(LOCALES),
                        help="Run every selected scenario in this translation")
    return parser


def main(capture):
    parser = argument_parser()
    args = parser.parse_args()
    if not 1 <= args.timeout <= MAX_SCENARIO_TIMEOUT_SECONDS:
        parser.error(f"--timeout must be between 1 and {MAX_SCENARIO_TIMEOUT_SECONDS}")
    if not os.environ.get("DISPLAY") and not os.environ.get("WAYLAND_DISPLAY"):
        parser.error("A graphical Plasma session is required (DISPLAY or WAYLAND_DISPLAY).")
    for tool in ("plasmawindowed", "dbus-run-session"):
        if not shutil.which(tool):
            parser.error(f"Required command not found: {tool}")
    output = output_directory(parser, args)
    scenarios = SCENARIOS if args.scenario == "all" else (args.scenario,)
    print(f"Smoke artifacts: {output}", flush=True)
    results = run_scenarios(scenarios, output, args, capture)
    (output / "results.json").write_text(json.dumps(results, indent=2) + "\n")
    return 0 if all(result["passed"] for result in results) else 1


def output_directory(parser, args):
    if args.output:
        output = args.output.resolve()
        if output.exists():
            parser.error("--output must name a new directory; existing artifacts are never overwritten")
        output.mkdir(parents=True, exist_ok=False)
    else:
        parent = ROOT / "dist/smoke"
        parent.mkdir(parents=True, exist_ok=True)
        output = Path(tempfile.mkdtemp(prefix="run-", dir=parent))
    return output


def run_scenarios(scenarios, output, args, capture):
    results = []
    for scenario in scenarios:
        started = time.monotonic()
        try:
            capture(scenario, output, args)
            elapsed = round(time.monotonic() - started, 3)
            results.append({"scenario": scenario, "passed": True, "seconds": elapsed})
            print(f"PASS {scenario} ({elapsed:.3f}s)", flush=True)
        except (OSError, RuntimeError, ValueError, subprocess.CalledProcessError) as error:
            results.append({"scenario": scenario, "passed": False, "error": str(error),
                            "seconds": round(time.monotonic() - started, 3)})
            print(f"FAIL {scenario}: {error}", file=sys.stderr, flush=True)
    return results
