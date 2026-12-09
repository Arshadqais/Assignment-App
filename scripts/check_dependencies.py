"""Check prerequisites without requiring optional services to run the site."""

import shutil
import subprocess
import sys


def check(command):
    if not shutil.which(command[0]):
        return False
    try:
        return subprocess.run(command, capture_output=True, timeout=8).returncode == 0
    except (OSError, subprocess.TimeoutExpired):
        return False


def main():
    required = sys.version_info >= (3, 10)
    print(f"Python 3.10+ · {'ready' if required else 'upgrade required'}")
    print(f"Flutter CLI · {'ready' if shutil.which('flutter') else 'install Flutter 3.38.9 to build'}")
    for label, available in (
        ("Poppler PDF import", all(shutil.which(tool) for tool in ("pdftotext", "pdftoppm", "pdfinfo"))),
        ("Tesseract OCR", check(["tesseract", "--version"])),
        ("Docker daemon", check(["docker", "info"])),
        ("Python runner image", check(["docker", "image", "inspect", "python:3.12-alpine"])),
    ):
        print(f"{label} · {'ready' if available else 'optional dependency unavailable'}")
    return 0 if required else 1


if __name__ == "__main__":
    sys.exit(main())
