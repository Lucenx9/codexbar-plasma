"""Write the Makefile's package manifest with checkout-relative member names."""

from pathlib import Path
import sys
from zipfile import ZIP_DEFLATED, ZipFile


def add_path(archive, path):
    if path.is_symlink():
        raise ValueError(f"refusing to package symlink: {path}")
    if path.is_dir():
        for child in sorted(path.iterdir()):
            add_path(archive, child)
    else:
        archive.write(path)


if __name__ == "__main__":
    with ZipFile(sys.argv[1], "w", compression=ZIP_DEFLATED) as package:
        for name in sys.argv[2:]:
            add_path(package, Path(name))
