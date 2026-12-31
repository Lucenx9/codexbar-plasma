"""Track Linux test processes across wrapper exits and PID reuse."""
import os
from pathlib import Path
import signal
import time


def start_time(pid):
    try:
        fields = Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()
    except (FileNotFoundError, ProcessLookupError):
        return None
    return None if fields[0] in ("Z", "X") else fields[19]


def record_process(marker, pid):
    # Publish a complete identity before the test can interrupt the wrapper.
    temporary = marker.with_suffix(".tmp")
    started = start_time(pid)
    if started is None:
        raise AssertionError(f"{marker.name} exited before registration")
    temporary.write_text(f"{pid} {started}")
    temporary.replace(marker)


def assert_stopped(marker, *, timeout=2):
    pid, started = marker.read_text().split()
    deadline = time.monotonic() + timeout
    while start_time(int(pid)) == started:
        if time.monotonic() >= deadline:
            raise AssertionError(f"{marker.name} is still running")
        time.sleep(.01)
    marker.unlink()


def stop_process(pid, started):
    """Recheck identity through a pinned process handle before signaling."""
    if start_time(pid) != started:
        return
    try:
        descriptor = os.pidfd_open(pid)
        try:
            if start_time(pid) == started:
                signal.pidfd_send_signal(descriptor, signal.SIGKILL)
        finally:
            os.close(descriptor)
    except ProcessLookupError:
        pass


def stop_fixtures(directory):
    for marker in directory.glob("*.pid"):
        pid, started = marker.read_text().split()
        stop_process(int(pid), started)
        marker.unlink()
