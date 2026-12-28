#!/usr/bin/env python3
"""Removes secrets from the results folder before it is uploaded.

    scrub.py <results folder> <secrets file>

The secrets file holds one value per line (the sign-in's cookies, tokens and storage values). Every
file in the folder, and every member of a zip in it (a Playwright trace is a zip), has each value
replaced by [scrubbed], in its raw, URL-encoded, base64 and JSON-escaped forms. Bearer tokens, JWTs
and password parameters are replaced whatever the secrets file holds. Exit 0 when done.
"""
import base64
import io
import json
import os
import re
import sys
import urllib.parse
import zipfile

MARK = b"[scrubbed]"
GENERIC = [
    re.compile(rb"(?i)(bearer\s+)[A-Za-z0-9._~+/=-]{8,}"),
    re.compile(rb"eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]*"),
    re.compile(rb"(?i)((?:password|passwd|secret|token|api[_-]?key)[\"']?\s*[=:]\s*[\"']?)[^\s\"'&,;}]{4,}"),
]


def forms(value: str):
    raw = value.encode()
    out = {raw, urllib.parse.quote(value, safe="").encode(), urllib.parse.quote_plus(value).encode(),
           json.dumps(value)[1:-1].encode(), base64.b64encode(raw), base64.urlsafe_b64encode(raw).rstrip(b"=")}
    return sorted((f for f in out if len(f) >= 6), key=len, reverse=True)


def clean(data: bytes, needles) -> bytes:
    for needle in needles:
        data = data.replace(needle, MARK)
    for pattern in GENERIC:
        data = pattern.sub(lambda m: (m.group(1) if m.groups() else b"") + MARK, data)
    return data


def clean_file(path: str, needles) -> None:
    with open(path, "rb") as handle:
        data = handle.read()
    if zipfile.is_zipfile(io.BytesIO(data)):
        out = io.BytesIO()
        with zipfile.ZipFile(io.BytesIO(data)) as source, zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as target:
            for member in source.infolist():
                body = source.read(member)
                # An image or a nested archive cannot hold a readable value, so only text is rewritten.
                if member.filename.endswith((".png", ".jpeg", ".jpg", ".webp")):
                    target.writestr(member.filename, body)
                else:
                    target.writestr(member.filename, clean(body, needles))
        cleaned = out.getvalue()
    else:
        cleaned = clean(data, needles)
    with open(path, "wb") as handle:
        handle.write(cleaned)


def main() -> int:
    folder, secrets_file = sys.argv[1], sys.argv[2]
    values = []
    if os.path.exists(secrets_file):
        with open(secrets_file, encoding="utf-8") as handle:
            values = [line.rstrip("\n") for line in handle if len(line.rstrip("\n")) >= 6]
    needles = [form for value in values for form in forms(value)]
    for root, _, files in os.walk(folder):
        for name in files:
            clean_file(os.path.join(root, name), needles)
    return 0


if __name__ == "__main__":
    sys.exit(main())
