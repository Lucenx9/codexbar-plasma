"""Every QML runner invocation must preserve failures and strict skip checks."""

import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch


ROOT = Path(__file__).resolve().parents[1]


class QmlRunnerTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="qml runner '")
        self.addCleanup(self.temp.cleanup)
        directory = Path(self.temp.name)
        self.runner = directory / "qmltestrunner"
        self.runner.write_text("""#!/bin/sh
printf '%s\\n' "$*"
case "$*" in
  *tst_plain_text_controls.qml*) suite=label ;;
  *tst_panel_settings_geometry.qml*) suite=geometry ;;
  *tst_popup_notifications_geometry.qml*) suite=settings-geometry ;;
  *) suite=bulk ;;
esac
if [ "$suite" = "$FAKE_SKIP_SUITE" ]; then
  printf 'SKIP   : optional module unavailable\n'
fi
if [ "$suite" = "$FAKE_FAIL_SUITE" ]; then
  printf 'FAIL!  : runner failure\n'
  exit 7
fi
""")
        self.runner.chmod(0o755)
        self.paths = directory / "qtpaths"
        self.paths.write_text('#!/bin/sh\nprintf \'%s\\n\' "$(dirname "$0")/qml"\n')
        self.paths.chmod(0o755)
        metadata = directory / "qml/org/kde/desktop/qmldir"
        metadata.parent.mkdir(parents=True)
        metadata.touch()

    def run_checks(self, strict=True, skipped="", failed="", parallel=False):
        # Parent make options can replace the fake runner or ignore its exit status.
        env = os.environ.copy()
        for key in ("MAKEFLAGS", "GNUMAKEFLAGS", "MFLAGS", "MAKEOVERRIDES"):
            env.pop(key, None)
        return subprocess.run(
            ["make", "--silent", "-j2", "check-qml-logic"] if parallel else
            ["bash", str(ROOT / "scripts/test_qml_logic.sh")], cwd=ROOT,
            env={**env, "QMLTESTRUNNER": str(self.runner),
                 "QT_PATHS_TOOL": str(self.paths),
                 "QML_TEST_REQUIRE_NO_SKIPS": "1" if strict else "0",
                 "FAKE_SKIP_SUITE": skipped, "FAKE_FAIL_SUITE": failed},
            capture_output=True, text=True, timeout=10,
        )

    @patch.dict(os.environ, MAKEFLAGS=" -- QMLTESTRUNNER=/bin/false")
    def test_parallel_targets_run_the_same_invocations_once(self):
        sequential = self.run_checks()
        parallel = self.run_checks(parallel=True)
        self.assertEqual(sequential.returncode, 0, sequential.stderr)
        self.assertEqual(parallel.returncode, 0, parallel.stderr)
        self.assertCountEqual(sequential.stdout.splitlines(), parallel.stdout.splitlines())

    @patch.dict(os.environ, MAKEFLAGS="i")
    def test_parallel_targets_propagate_failures_and_strict_skips(self):
        for suite in ("bulk", "geometry"):
            with self.subTest(suite=suite):
                self.assertNotEqual(self.run_checks(parallel=True, failed=suite).returncode, 0)
                self.assertNotEqual(self.run_checks(parallel=True, skipped=suite).returncode, 0)

    def test_strict_mode_rejects_skips_in_every_invocation(self):
        for suite in ("bulk", "label", "geometry", "settings-geometry"):
            with self.subTest(suite=suite):
                result = self.run_checks(skipped=suite)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("QML tests were skipped", result.stderr)

    def test_optional_mode_allows_skips(self):
        for suite in ("bulk", "label", "geometry", "settings-geometry"):
            with self.subTest(suite=suite):
                result = self.run_checks(strict=False, skipped=suite)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertIn("SKIP", result.stdout)

    def test_runner_failures_propagate(self):
        for suite in ("bulk", "label", "geometry", "settings-geometry"):
            with self.subTest(suite=suite):
                result = self.run_checks(failed=suite)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("FAIL!", result.stdout)

    def test_successful_runs_pass(self):
        result = self.run_checks()
        self.assertEqual(result.returncode, 0, result.stderr)
