"""The CI capture workers must partition the full suite and fail closed."""

import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from smoke import ci


class CaptureTests(unittest.TestCase):
    def test_isolated_workers_cover_every_scenario_and_batch_once(self):
        def popup(scenarios, output, args, capture):
            return [{"scenario": name, "passed": True} for name in scenarios]

        def batch(output, theme, count, vertical):
            return [(theme, count, vertical)]

        with patch.object(ci.popup, "run_scenarios", popup), patch.object(ci.panel, "capture_batch", batch):
            groups = [ci.capture(worker, Path(".")) for worker in ci.WORKERS]
        names = [row["scenario"] for group in groups[:ci.POPUP_WORKERS] for row in group]
        self.assertCountEqual(names, ci.popup.SCENARIOS)
        self.assertEqual(len(names), len(set(names)))
        self.assertEqual([row for group in groups[ci.POPUP_WORKERS:] for row in group],
                         [("light", 1, False), ("light", 4, False), ("dark", 1, False), ("dark", 4, False)])

    def worker_rows(self, fault):
        rows = [[{"scenario": name, "passed": True} for name in ci.popup.SCENARIOS[i::ci.POPUP_WORKERS]]
                for i in range(ci.POPUP_WORKERS)]
        rows.extend([{"batch": i}] for i in range(4))
        if fault == "failed":
            rows[0][0]["passed"] = False
        if fault == "duplicate":
            rows[0].append(rows[0][0])
        if fault == "panel":
            rows[ci.POPUP_WORKERS] = []
        return rows

    def test_worker_failure_cannot_pass_or_hide_other_diagnostics(self):
        for fault in ("none", "exit", "failed", "missing", "duplicate", "panel"):
            groups = self.worker_rows(fault)

            def worker(index, result):
                if fault != "missing" or index != 0:
                    result.write_text(json.dumps(groups[index]))
                return int(fault == "exit" and index == 0)

            with self.subTest(fault=fault), tempfile.TemporaryDirectory() as directory, \
                    patch.object(ci, "run_worker", worker), patch.object(ci.panel, "write_report") as report:
                output = Path(directory)
                with patch.object(ci, "ROOT", output):
                    self.assertEqual(ci.run(), 0 if fault == "none" else 1)
                rows = json.loads((output / "ci/results.json").read_text())
                self.assertIn(ci.popup.SCENARIOS[1], [row["scenario"] for row in rows])
                if fault == "none":
                    self.assertEqual(tuple(row["scenario"] for row in rows), ci.popup.SCENARIOS)
                self.assertEqual(len(report.call_args.args[1]), 3 if fault == "panel" else 4)
