# SPDX-License-Identifier: GPL-3.0-or-later
"""Command line use, without writing any Python:

    python -m zutsumi summary /path/to/data
    python -m zutsumi export /path/to/data /path/to/export-folder
    python -m zutsumi share-foods /path/to/data /path/to/shared-foods-folder
"""

import argparse

from .data import load
from .shared_foods import write_shared_foods


def main():
    """Runs the command given on the command line."""
    parser = argparse.ArgumentParser(prog="python -m zutsumi", description="Read a Zutsumi data folder.")
    commands = parser.add_subparsers(dest="command", required=True)
    summary = commands.add_parser("summary", help="show what the folder holds")
    summary.add_argument("folder", help="the data folder (the one holding events/)")
    export = commands.add_parser(
        "export",
        help="write every table as CSV (and Parquet, if pyarrow is installed), "
        "with datapackage.json and codebook.csv describing every column",
    )
    export.add_argument("folder", help="the data folder (the one holding events/)")
    export.add_argument("out", help="the folder to write the files into")
    export.add_argument("--no-parquet", action="store_true", help="write CSV only")
    share = commands.add_parser(
        "share-foods",
        help="write your food list to share: foods.csv and datapackage.json (a "
        "Frictionless Data Package), without device names, ids or times",
    )
    share.add_argument("folder", help="the data folder (the one holding events/)")
    share.add_argument("out", help="the folder to write the files into")
    arguments = parser.parse_args()

    data = load(arguments.folder)
    print(data.summary())
    if arguments.command == "share-foods":
        count = write_shared_foods(data.events, arguments.out, data.food_table)
        print(f"wrote {count} foods to {arguments.out}")
    if arguments.command == "export":
        parquet = False if arguments.no_parquet else None
        for path in data.export(arguments.out, parquet=parquet):
            print(f"wrote {path}")


if __name__ == "__main__":
    main()
