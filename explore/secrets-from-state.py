#!/usr/bin/env python3
"""Lists the secret values of a sign-in: one per line, for scrub.py.

    secrets-from-state.py <storage state json> [token file]

Takes every cookie value and every local storage value of a Playwright storage state, and the
whole content of the token file.
"""
import json
import os
import sys


def main() -> int:
    values = set()
    state, token = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else ""
    if os.path.exists(state):
        with open(state, encoding="utf-8") as handle:
            data = json.load(handle)
        values.update(c.get("value", "") for c in data.get("cookies", []))
        for origin in data.get("origins", []):
            values.update(item.get("value", "") for item in origin.get("localStorage", []))
    if token and os.path.exists(token):
        with open(token, encoding="utf-8") as handle:
            values.add(handle.read().strip())
    for value in sorted(v for v in values if len(v) >= 6 and "\n" not in v):
        print(value)
    return 0


if __name__ == "__main__":
    sys.exit(main())
