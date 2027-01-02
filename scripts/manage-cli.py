#!/usr/bin/env python3
"""Install or update only the widget's explicitly selected private CLI copy."""
import argparse
import http.client
import json
import signal
import subprocess
import tarfile
from lib.managed_cli import failure_status, run


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--action", choices=("status", "select", "install", "update", "automatic", "rollback"), required=True)
    parser.add_argument("--command", default="")
    parser.add_argument("--expected-previous", default="", help="Displayed stable version required for rollback")
    args = parser.parse_args()
    signal.alarm(600)
    try:
        result = run(args.action, args.command, args.expected_previous)
    except (OSError, ValueError, http.client.HTTPException, tarfile.TarError,
            subprocess.SubprocessError) as error:
        result = {"status": failure_status(error)}
    print(json.dumps(result))


if __name__ == "__main__":
    main()
