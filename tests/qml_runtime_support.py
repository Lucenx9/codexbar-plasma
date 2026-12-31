"""Run controller fixtures and distinguish known Qt diagnostics from applet warnings."""

from concurrent.futures import ThreadPoolExecutor
import os
import subprocess


def run_controller_fixtures(directory, controller, fixtures, *, timeout):
    """Overlap the real two-minute deadline with cases using separate synthetic commands."""
    def run(name, source):
        fixture = directory / f"tst_{name}.qml"
        fixture.write_text(source.replace("CONTROLLER_URL", controller.as_uri())
                           .replace("FIXTURE_PATH", str(directory)))
        return subprocess.run(
            [os.environ.get("QMLTESTRUNNER", "/usr/lib/qt6/bin/qmltestrunner"), "-input", str(fixture)],
            env={**os.environ, "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software"},
            capture_output=True, text=True, timeout=timeout)

    with ThreadPoolExecutor(max_workers=2) as pool:
        pending = {name: pool.submit(run, name, source)
                   for name, source in fixtures.items()}
        return {name: task.result() for name, task in pending.items()}


def runtime_warnings(output):
    warnings = [line for line in output.splitlines() if "QWARN" in line]
    # Even an empty WorkerScript makes QtObject connect to a null QJSEngine.
    if any(f"Config: Using QtTest library {version}, Qt {version} (" in output
           for version in ("6.10.2", "6.11.1", "6.12.0")):
        worker_warning = (
            "qt.core.qobject.connect: QObject::connect(QJSEngine, QtObject): invalid nullptr parameter")
        warnings = [line for line in warnings if not line.endswith(worker_warning)]
    return warnings
