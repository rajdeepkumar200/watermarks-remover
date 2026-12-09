#!/bin/sh
# Install (or check) the PDF tools the watermarks-remover service shells out
# to for a full PDF strip: qpdf (structural rewrite) + exiftool (metadata).
#
# Docker already bundles both (see service/Dockerfile). This script is for
# local `make serve` runs, where the strip is otherwise best-effort: without
# exiftool the PDF metadata edit is skipped, and without qpdf the original
# metadata bytes stay recoverable in the file.
#
# Usage:
#   ./service/scripts/setup_pdf_tools.sh           # install missing tools
#   ./service/scripts/setup_pdf_tools.sh --check   # report only, exit 1 if any missing
#
# Linux: apt (Debian/Ubuntu) — installs qpdf + libimage-exiftool-perl.
# macOS: Homebrew — installs qpdf + exiftool.
# Uses sudo when not root and sudo exists.
set -eu

CHECK_ONLY=0
if [ "${1:-}" = "--check" ]; then
    CHECK_ONLY=1
fi

missing=""
for tool in qpdf exiftool; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        missing="$missing $tool"
    fi
done

if [ -z "$missing" ]; then
    echo "PDF tools present: $(qpdf --version | head -1) | $(exiftool -ver)"
    exit 0
fi

echo "Missing PDF tools:$missing"
if [ "$CHECK_ONLY" -eq 1 ]; then
    echo "Install them with: ./service/scripts/setup_pdf_tools.sh  (or: make pdf-tools)"
    exit 1
fi

SUDO=""
if [ "$(id -u)" -ne 0 ] && command -v sudo >/dev/null 2>&1; then
    SUDO="sudo"
fi

if command -v apt-get >/dev/null 2>&1; then
    echo "Installing via apt: qpdf libimage-exiftool-perl"
    $SUDO apt-get update
    $SUDO apt-get install -y qpdf libimage-exiftool-perl
elif command -v brew >/dev/null 2>&1; then
    echo "Installing via Homebrew: qpdf exiftool"
    brew install qpdf exiftool
else
    echo "No supported installer found (need apt-get or Homebrew)." >&2
    echo "Install qpdf and exiftool with your system package manager, then re-run --check." >&2
    exit 1
fi

for tool in qpdf exiftool; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "FAILED: $tool still not found after install." >&2
        exit 1
    fi
done
echo "PDF tools installed: $(qpdf --version | head -1) | exiftool $(exiftool -ver)"
