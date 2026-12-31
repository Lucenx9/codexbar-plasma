"""Record the source of a panel gallery once, before any capture workers start."""

import hashlib
import json
import subprocess


def prepare_output(output, vertical, root):
    output.mkdir(parents=True)
    digest = hashlib.sha256()
    for source in sorted((root / "contents").rglob("*")):
        if source.is_file():
            digest.update(str(source.relative_to(root)).encode() + b"\0" + source.read_bytes())
    metadata = {"contents_sha256": digest.hexdigest(), "renderer": "opengl", "vertical": vertical}
    try:
        metadata["commit"] = subprocess.check_output(["git", "rev-parse", "HEAD"],
            cwd=root, text=True, stderr=subprocess.DEVNULL).strip()
        metadata["changes"] = subprocess.check_output(["git", "status", "--short"],
            cwd=root, text=True, stderr=subprocess.DEVNULL)
    except (OSError, subprocess.CalledProcessError):
        metadata["commit"] = None  # Archives and mounted worktrees may have no Git metadata.
    (output / "source.json").write_text(json.dumps(metadata, indent=2) + "\n")
