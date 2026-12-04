#!/usr/bin/env bash
set -euo pipefail

export CACHED_JAVA=0
export CACHED_APK=0
reconf=0

for arg in "$@"; do
    case "$arg" in
        --cachedJava|--cachedjava) CACHED_JAVA=1 ;;
        --cachedapk)               CACHED_APK=1 ;;
        --reconf)                   reconf=1 ;;
        *) echo "unknown argument: $arg" >&2; exit 1 ;;
    esac
done

if [ "$reconf" = 1 ]; then
    cmake -S . -B build -G Ninja
fi
cmake --build build -j"$(nproc)"