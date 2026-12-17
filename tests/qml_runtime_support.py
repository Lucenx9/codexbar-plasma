"""Keep known Qt runtime diagnostics separate from applet warnings."""


def runtime_warnings(output):
    warnings = [line for line in output.splitlines() if "QWARN" in line]
    # Even an empty WorkerScript makes QtObject connect to a null QJSEngine.
    if any(f"Config: Using QtTest library {version}, Qt {version} (" in output
           for version in ("6.10.2", "6.11.1", "6.12.0")):
        worker_warning = (
            "qt.core.qobject.connect: QObject::connect(QJSEngine, QtObject): invalid nullptr parameter")
        warnings = [line for line in warnings if not line.endswith(worker_warning)]
    return warnings
