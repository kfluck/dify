#!/usr/bin/env python3
"""Generate a local API Dockerfile that tolerates proxied or unstable networks.

NLTK data can be downloaded behind fake-ip DNS or an HTTP proxy, and tiktoken
encodings reuse a local cache or are downloaded with timeouts and retries.
"""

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

PRODUCTION_STAGE = "FROM base AS production"
# An empty stage keeps the Dockerfile buildable (e.g. by Compose) when no cache context is given.
TIKTOKEN_CACHE_STAGE = """# Overridden by `docker build --build-context tiktoken-cache=<dir>` in build.sh.
FROM scratch AS tiktoken-cache

"""
TIKTOKEN_RUN_START = "RUN python -c \"import tiktoken;"
TIKTOKEN_RUN = (
    "RUN python -c \"import tiktoken; tiktoken.encoding_for_model('gpt2')\" \\\n"
    "    && chown -R dify:dify ${TIKTOKEN_CACHE_DIR}\n"
)
# A bind mount is used because BuildKit can reuse a stale layer for COPY from an overridden scratch stage.
# tiktoken calls requests.get without a timeout or retries; the outer timeout bounds a stalled transfer.
TIKTOKEN_CACHED_RUN = r"""RUN --mount=type=bind,from=tiktoken-cache,target=/mnt/tiktoken-cache \
    mkdir -p "${TIKTOKEN_CACHE_DIR}" \
    && find /mnt/tiktoken-cache -maxdepth 1 -type f -exec cp {} "${TIKTOKEN_CACHE_DIR}/" \; \
    && for attempt in 1 2 3 4 5; do \
        if timeout 300 python -c "import functools, requests, tiktoken; requests.get = functools.partial(requests.get, timeout=(20, 60)); tiktoken.encoding_for_model('gpt2')"; then \
            break; \
        fi; \
        find "${TIKTOKEN_CACHE_DIR}" -name '*.tmp' -delete; \
        if [ "$attempt" = 5 ]; then \
            echo "failed to load tiktoken encodings after $attempt attempts" >&2; \
            exit 1; \
        fi; \
        echo "tiktoken download failed (attempt $attempt/5), retrying" >&2; \
        sleep $((attempt * 5)); \
    done \
    && chown -R dify:dify ${TIKTOKEN_CACHE_DIR}
"""


def find_line(lines: list[str], prefix: str, label: str) -> int:
    index = next((i for i, line in enumerate(lines) if line.startswith(prefix)), -1)
    if index < 0:
        raise SystemExit(f"api/Dockerfile no longer contains the {label}")
    return index


def find_run_block(lines: list[str], prefix: str, label: str) -> tuple[int, int]:
    start = find_line(lines, prefix, label)
    end = start
    while end < len(lines) and lines[end].rstrip().endswith("\\"):
        end += 1
    if end >= len(lines):
        raise SystemExit(f"api/Dockerfile {label} is truncated")
    return start, end


def enable_proxied_nltk_download(block: list[str]) -> list[str]:
    rewritten = [line.replace(NLTK_DOWNLOAD, NLTK_DOWNLOAD_PROXIED) for line in block]
    if rewritten == block:
        raise SystemExit("api/Dockerfile NLTK download command was not found")
    return rewritten


def patch_nltk_download(lines: list[str]) -> list[str]:
    start, end = find_run_block(lines, NLTK_RUN_START, "NLTK download RUN")
    nltk_block = enable_proxied_nltk_download(lines[start : end + 1])
    return lines[:start] + [PATCH_RUN] + nltk_block + [RESTORE_RUN] + lines[end + 1 :]


def patch_tiktoken_download(lines: list[str]) -> list[str]:
    start, end = find_run_block(lines, TIKTOKEN_RUN_START, "tiktoken download RUN")
    if "".join(lines[start : end + 1]) != TIKTOKEN_RUN:
        raise SystemExit("api/Dockerfile tiktoken download command has changed")
    stage = find_line(lines, PRODUCTION_STAGE, "production stage")
    if stage > start:
        raise SystemExit("api/Dockerfile tiktoken download RUN is outside the production stage")
    return (
        lines[:stage]
        + TIKTOKEN_CACHE_STAGE.splitlines(keepends=True)
        + lines[stage:start]
        + TIKTOKEN_CACHED_RUN.splitlines(keepends=True)
        + lines[end + 1 :]
    )


def main() -> None:
    if len(sys.argv) != 3:
        raise SystemExit("usage: prepare-api-dockerfile.py <src> <dst>")
    src = Path(sys.argv[1])
    dst = Path(sys.argv[2])
    lines = src.read_text().splitlines(keepends=True)
    generated = patch_tiktoken_download(patch_nltk_download(lines))
    dst.write_text("".join(generated))


if __name__ == "__main__":
    main()
