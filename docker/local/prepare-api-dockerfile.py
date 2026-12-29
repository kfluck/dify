#!/usr/bin/env python3
"""Generate a local API Dockerfile that can download NLTK data behind fake-ip DNS or an HTTP proxy."""

from __future__ import annotations

import sys
from pathlib import Path

NLTK_RUN_START = "RUN mkdir -p /usr/local/share/nltk_data"
PATCH_RUN = r"""# Local fake-ip DNS (198.18.0.0/15) is rejected by nltk.pathsec; allow it only for the download.
RUN python -c 'import ipaddress, pathlib, nltk.pathsec as ps; p = pathlib.Path(ps.__file__); orig = p.with_suffix(".py.orig"); text = p.read_text(); orig.write_text(text); old = "    return ip.is_multicast or not ip.is_global\n"; new = "    if isinstance(ip, ipaddress.IPv4Address) and ip in ipaddress.ip_network(\"198.18.0.0/15\"):\n        return False\n    return ip.is_multicast or not ip.is_global\n"; assert old in text, "nltk.pathsec filter signature changed"; p.write_text(text.replace(old, new, 1)); cache = p.parent / "__pycache__"; [f.unlink() for f in cache.glob("pathsec*.pyc")] if cache.exists() else None'
"""
RESTORE_RUN = r"""RUN python -c 'import pathlib, nltk.pathsec as ps; p = pathlib.Path(ps.__file__); orig = p.with_suffix(".py.orig"); assert orig.is_file(), "missing nltk.pathsec backup"; p.write_text(orig.read_text()); orig.unlink(); cache = p.parent / "__pycache__"; [f.unlink() for f in cache.glob("pathsec*.pyc")] if cache.exists() else None'
"""
NLTK_DOWNLOAD = "NLTK_DATA=/usr/local/share/nltk_data python -m nltk.downloader"
NLTK_DOWNLOAD_PROXIED = (
    "NLTK_ALLOW_PROXIED_URLOPEN=1 NLTK_DATA=/usr/local/share/nltk_data python -m nltk.downloader"
)


def find_nltk_block(lines: list[str]) -> tuple[int, int]:
    start = next((i for i, line in enumerate(lines) if line.startswith(NLTK_RUN_START)), -1)
    if start < 0:
        raise SystemExit("api/Dockerfile no longer contains the NLTK download RUN")
    end = start
    while end < len(lines) and lines[end].rstrip().endswith("\\"):
        end += 1
    if end >= len(lines):
        raise SystemExit("api/Dockerfile NLTK download RUN is truncated")
    return start, end


def enable_proxied_nltk_download(block: list[str]) -> list[str]:
    rewritten = [line.replace(NLTK_DOWNLOAD, NLTK_DOWNLOAD_PROXIED) for line in block]
    if rewritten == block:
        raise SystemExit("api/Dockerfile NLTK download command was not found")
    return rewritten


def main() -> None:
    if len(sys.argv) != 3:
        raise SystemExit("usage: prepare-api-dockerfile.py <src> <dst>")
    src = Path(sys.argv[1])
    dst = Path(sys.argv[2])
    lines = src.read_text().splitlines(keepends=True)
    start, end = find_nltk_block(lines)
    nltk_block = enable_proxied_nltk_download(lines[start : end + 1])
    generated = lines[:start] + [PATCH_RUN] + nltk_block + [RESTORE_RUN] + lines[end + 1 :]
    dst.write_text("".join(generated))


if __name__ == "__main__":
    main()
