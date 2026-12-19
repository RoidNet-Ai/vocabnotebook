#!/usr/bin/env python3
"""Fail the build when a store listing breaks a limit or promises "free".

Run from the app root, like the ads guard: it reads assets/spec.json, which is
what the build just wrote. Naming the field, the length and the limit is the
point, because a limit that fails silently is a limit nobody learns.

Limits, both stores: title 30 characters in either language, short description
80, full description 4000. The word "free" is refused in listing text: it dates
the moment the app charges for anything, and both stores police it.
"""
import json
import pathlib
import re
import sys

TITLE = 30
SHORT = 80
FULL = 4000

FIELDS = [
    ('nameEn', TITLE, 'title'),
    ('nameAr', TITLE, 'title'),
    ('taglineEn', SHORT, 'short description'),
    ('taglineAr', SHORT, 'short description'),
    ('descriptionEn', FULL, 'full description'),
    ('descriptionAr', FULL, 'full description'),
]

# "free trial" is a subscription term, not a price claim on the app, so it is
# allowed; a bare "free" is what both stores police.
# A price in listing text goes stale the moment pricing changes, and it is the one
# thing a store reviewer can hold against the listing. Describe plans, not numbers.
PRICE = re.compile(r'(\d+[.,]\d{2}|\$\s?\d|£|€|\d+\s?(?:USD|EUR|TRY|SAR|AED))')

FREE = re.compile(r'\bfree\b(?!\s+trials?\b)', re.IGNORECASE)


def main() -> int:
    root = pathlib.Path.cwd()
    path = root / 'assets' / 'spec.json'
    if not path.exists():
        print(f'listing: no {path}, nothing to check')
        return 0
    spec = json.loads(path.read_text(encoding='utf-8'))
    failures = []
    for field, limit, what in FIELDS:
        value = spec.get(field)
        if not value:
            if field.endswith('Ar'):
                failures.append(f'listing: {field} is missing; the {what} needs both languages')
            continue
        if len(value) > limit:
            failures.append(
                f'listing: {field} is {len(value)} characters, the {what} limit is {limit}: '
                f'{value[:40]}...')
        for match in PRICE.finditer(value):
            start = max(0, match.start() - 30)
            failures.append(
                f'listing: {field} contains a price ({what}): '
                f'...{value[start:match.end() + 20]}...')
        for match in FREE.finditer(value):
            start = max(0, match.start() - 30)
            failures.append(
                f'listing: {field} uses the word "free" ({what}): '
                f'...{value[start:match.end() + 30]}...')
    if failures:
        for line in failures:
            print(line)
        print(f'listing: {len(failures)} problem(s); the build stops here')
        return 1
    print('listing: ok (titles <= 30, short <= 80, full <= 4000, no "free")')
    return 0


if __name__ == '__main__':
    sys.exit(main())
