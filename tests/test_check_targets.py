"""Verify what make schedules, including the expanded Python module list."""

from pathlib import Path
import re
import subprocess
import unittest


ROOT = Path(__file__).resolve().parents[1]


class CheckTargetTests(unittest.TestCase):
    def test_every_defined_check_target_is_scheduled(self):
        makefile = (ROOT / "Makefile").read_text(encoding="utf-8")
        defined = set(re.findall(r"^(check-[a-z0-9-]+):", makefile, re.M))
        targets = re.search(r"^CHECK_TARGETS :=((?:[^\n]*\\\n)*[^\n]*)$", makefile, re.M)
        self.assertIsNotNone(targets)
        self.assertFalse(defined.difference(targets[1].split()), "unscheduled check target")

    def test_each_suite_runs_once(self):
        plan = subprocess.check_output(["make", "-n", "check"], cwd=ROOT, text=True)
        for directory, pattern in (("tests", "test_*.py"), ("scripts", "test_*.sh")):
            for path in (ROOT / directory).glob(pattern):
                with self.subTest(suite=path.name):
                    self.assertEqual(plan.count(path.name), 1)


if __name__ == "__main__":
    unittest.main()
