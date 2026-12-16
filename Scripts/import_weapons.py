#!/usr/bin/env python3
"""Generate the gun list (weapons.json) for the damage engine from div2hub/game-data.

The dataset (https://github.com/div2hub/game-data, CC BY 4.0) has one CSV per weapon class in
its `weapons/` folder. Only the base stats the calculator fills in are kept: rate of fire,
magazine size and reload time, plus whether a gun is named or exotic.

Usage:
    python3 -I Scripts/import_weapons.py <path to game-data/weapons> --date YYYY-MM-DD

`--date` is the date of the dataset snapshot and is recorded in the JSON. Any row that cannot be
read stops the import with an error; nothing is skipped silently.
"""

import argparse
import csv
import json
import math
import re
import sys
from pathlib import Path

OUTPUT = Path(__file__).resolve().parent.parent / "Packages/DamageEngine/Sources/DamageEngine/Resources/weapons.json"

# CSV file name -> WeaponClass raw value in the engine.
CLASS_FILES = {
    "assault_rifles.csv": "assaultRifle",
    "smgs.csv": "submachineGun",
    "lmgs.csv": "lightMachineGun",
    "rifles.csv": "rifle",
    "mmrs.csv": "marksmanRifle",
    "shotguns.csv": "shotgun",
    "pistols.csv": "pistol",
}
REQUIRED_COLUMNS = {"name", "is_named", "is_exotic", "base_rpm", "base_mag_size", "base_reload_time"}
SOURCE = {"title": "div2hub/game-data (CC BY 4.0)", "url": "https://github.com/div2hub/game-data"}


class DatasetError(Exception):
    pass


def parse_flag(value, column, where):
    if value == "TRUE":
        return True
    if value == "FALSE":
        return False
    raise DatasetError(f"{where}: {column} is {value!r}, expected TRUE or FALSE")


def parse_number(value, column, where):
    try:
        number = float(value)
    except ValueError:
        raise DatasetError(f"{where}: {column} is {value!r}, not a number") from None
    if not math.isfinite(number):
        raise DatasetError(f"{where}: {column} is {value!r}, not a finite number")
    return int(number) if number.is_integer() else number


def read_class(path, weapon_class):
    with path.open(newline="", encoding="utf-8") as handle:
        reader = csv.DictReader(handle)
        missing = REQUIRED_COLUMNS - set(reader.fieldnames or [])
        if missing:
            raise DatasetError(f"{path.name}: missing columns {sorted(missing)}")
        weapons = []
        for line, row in enumerate(reader, start=2):
            name = row["name"].strip()
            where = f"{path.name}:{line} ({name or 'no name'})"
            if not name:
                raise DatasetError(f"{where}: empty name")
            is_named = parse_flag(row["is_named"], "is_named", where)
            is_exotic = parse_flag(row["is_exotic"], "is_exotic", where)
            if is_named and is_exotic:
                raise DatasetError(f"{where}: both named and exotic")
            rpm = parse_number(row["base_rpm"], "base_rpm", where)
            magazine = parse_number(row["base_mag_size"], "base_mag_size", where)
            reload_seconds = parse_number(row["base_reload_time"], "base_reload_time", where)
            if rpm <= 0 or magazine <= 0 or reload_seconds < 0:
                raise DatasetError(f"{where}: rpm {rpm}, magazine {magazine}, reload {reload_seconds} out of range")
            weapons.append({
                "name": name,
                "weaponClass": weapon_class,
                "rarity": "exotic" if is_exotic else "named" if is_named else "regular",
                "rpm": rpm,
                "magazineSize": magazine,
                "reloadSeconds": reload_seconds,
            })
    if not weapons:
        raise DatasetError(f"{path.name}: no weapons")
    names = [weapon["name"] for weapon in weapons]
    duplicates = sorted({name for name in names if names.count(name) > 1})
    if duplicates:
        raise DatasetError(f"{path.name}: duplicate names {duplicates}")
    return sorted(weapons, key=lambda weapon: weapon["name"].casefold())


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("folder", type=Path, help="the dataset's weapons folder with one CSV per class")
    parser.add_argument("--date", required=True, help="date of the dataset snapshot, YYYY-MM-DD")
    arguments = parser.parse_args()
    if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", arguments.date):
        parser.error(f"--date {arguments.date!r} is not YYYY-MM-DD")

    try:
        weapons = []
        for file_name, weapon_class in CLASS_FILES.items():
            path = arguments.folder / file_name
            if not path.is_file():
                raise DatasetError(f"{path} not found")
            weapons += read_class(path, weapon_class)
    except DatasetError as error:
        print(f"error: {error}", file=sys.stderr)
        return 1

    catalog = {"dataDate": arguments.date, "source": SOURCE, "weapons": weapons}
    OUTPUT.write_text(json.dumps(catalog, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Wrote {len(weapons)} weapons to {OUTPUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
