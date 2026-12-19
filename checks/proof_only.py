#!/usr/bin/env python3
"""Refuse a release build that carries a proof flag or a test ad id.

Rule 5 allows Google's test units in exactly one place: a proof build that sets
ADMOB_PROOF=true at build time. That path is compiled out of a release build
(AdConfig.proofMode ANDs the flag with !kReleaseMode), and this check is the
second lock: a release job that sets the flag, or passes a test-publisher id,
fails here instead of shipping.

Usage: python3 checks/proof_only.py <build-kind>   (build-kind: release|debug)
Reads the ADMOB_* environment the build was given.
"""
import os
import sys

TEST = 'ca-app-pub-3940256099942544'


def main() -> int:
    kind = (sys.argv[1] if len(sys.argv) > 1 else 'release').lower()
    problems = []
    proof = os.environ.get('ADMOB_PROOF', '').strip().lower() in ('1', 'true', 'yes')
    if kind == 'release' and proof:
        problems.append('ADMOB_PROOF is set on a release build: the proof path is release-only-forbidden')
    if kind == 'release':
        for key, value in sorted(os.environ.items()):
            if key.startswith('ADMOB_') and value.strip().startswith(TEST):
                problems.append(f'{key} carries Google test id {value.strip()[:32]} on a release build')
    if problems:
        print('proof_only: FAIL')
        for p in problems:
            print('  ' + p)
        return 1
    print('proof_only: ok (%s build)' % kind)
    return 0


if __name__ == '__main__':
    sys.exit(main())
