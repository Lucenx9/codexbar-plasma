"""Compile the synthetic applet translation domain once per capture process."""

from functools import cache
from pathlib import Path
import shutil
import tempfile

from compile_translations import compile_catalogs


@cache
def preview_catalogs(applet_id):
    """Validate the checkout once per smoke process and keep only immutable MO data."""
    with tempfile.TemporaryDirectory(prefix="codexbar-catalogs-") as temporary:
        output = Path(temporary) / "locale"
        compile_catalogs(output, applet_id=applet_id)
        return tuple((path.relative_to(output), path.read_bytes()) for path in output.rglob("*.mo"))


def stage_catalogs(locale, applet_id):
    # A previous make package may have left production catalogs in the source tree.
    if locale.exists():
        shutil.rmtree(locale)
    for relative, data in preview_catalogs(applet_id):
        catalog = locale / relative
        catalog.parent.mkdir(parents=True, exist_ok=True)
        catalog.write_bytes(data)
