"""Rebuild data/holidays.json with python3 scripts/generate-holidays.py.

Only the generator needs holidays and pycountry. Use a current tzdata zone.tab
to map local time zones to countries when the system locale has no territory.
"""
import json
from collections import defaultdict
from importlib.metadata import distribution
from pathlib import Path
from zoneinfo import TZPATH

import holidays
import pycountry

YEARS = range(2026, 2036)
ROOT = Path(__file__).resolve().parents[1]


def calendar(country, subdivision):
    # Keep the occasion itself when a substitute workday is also a holiday.
    days = holidays.country_holidays(
        country, subdiv=subdivision, years=YEARS, observed=False, language="en_US"
    )
    occurrences = defaultdict(dict)
    for day, name in sorted(days.items()):
        if day.year not in YEARS:
            continue
        # Some lunar holidays can occur twice in one Gregorian year.
        occurrence = 0
        while day.year in occurrences[name, occurrence]:
            occurrence += 1
        occurrences[name, occurrence][day.year] = day.strftime("%m-%d")

    for (name, _), dates in occurrences.items():
        if len(dates) == len(YEARS) and len(set(dates.values())) == 1:
            yield name, next(iter(dates.values()))
        elif len(dates) == 1:
            year, date = next(iter(dates.items()))
            yield name, f"{year}-{date}"
        else:
            yield name, {"years": dates}


def zone_countries():
    table = next(Path(path) / "zone.tab" for path in TZPATH if (Path(path) / "zone.tab").exists())
    for line in table.read_text(encoding="utf-8").splitlines():
        if line and not line.startswith("#"):
            country, _, zone, *_ = line.split("\t")
            yield zone, country


def encode(value):
    return json.dumps(value, ensure_ascii=False, separators=(",", ":"))


def main():
    # Reuse identical occasions across calendars, including their moving dates.
    events = {}
    regions = {}
    for country, subdivisions in sorted(holidays.list_supported_countries(include_aliases=False).items()):
        info = pycountry.countries.get(alpha_2=country)
        name = getattr(info, "common_name", None) or (info.name if info else country)
        for subdivision in [None, *sorted(subdivisions)]:
            code = f"{country}-{subdivision}" if subdivision else country
            label = name
            if subdivision:
                area = pycountry.subdivisions.get(code=code)
                label += " · " + (area.name if area else subdivision)
            ids = [events.setdefault(encode(event), len(events)) for event in calendar(country, subdivision)]
            if ids:
                regions[code] = (label, ids)

    package = distribution("holidays")
    license_file = next(path for path in package.files if path.name == "LICENSE")
    metadata = {
        "source": "https://github.com/vacanza/holidays",
        "version": package.version,
        "years": [YEARS.start, YEARS.stop - 1],
        "license": package.locate_file(license_file).read_text(encoding="utf-8"),
    }
    lines = [
        "{",
        '"metadata":' + encode(metadata) + ",",
        '"zones":' + encode(dict(sorted(zone_countries()))) + ",",
        '"regions":{',
        ",\n".join(encode(code) + ":" + encode(row) for code, row in regions.items()),
        '},',
        '"events":[',
        ",\n".join(events),
        "]}",
    ]
    (ROOT / "data/holidays.json").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"{len(regions)} calendars, {len(events)} distinct holiday schedules")


if __name__ == "__main__":
    main()
