"""Migrate the existing JSON data while Assignment Studio is stopped."""

import argparse
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from storage import migrate


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--store", type=Path, default=Path(".assignment-data/store.json"))
    args = parser.parse_args()
    target, backup = migrate(args.store)
    print(f"SQLite database {target}\nJSON backup {backup}")


if __name__ == "__main__":
    main()
