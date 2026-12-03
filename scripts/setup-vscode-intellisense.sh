#!/usr/bin/env bash
# Generate compile_commands.json so VS Code Ctrl+click can follow OBMM includes.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="${ROOT}/cmake-build"
OUT="${ROOT}/compile_commands.json"

if ! command -v cmake >/dev/null 2>&1; then
    echo "cmake is required. Install it (e.g. yum install -y cmake) and retry." >&2
    exit 1
fi

mkdir -p "${BUILD}/libobmm" "${BUILD}/libobmm-accel"

kernel_flags=()
if [[ -n "${KERNEL_SRC:-}" && -d "${KERNEL_SRC}/include/uapi" ]]; then
    kernel_flags+=(-DCMAKE_C_FLAGS="-I${KERNEL_SRC}/include/uapi")
elif [[ -d "${ROOT}/../open-Euler-Kernel-SP4/include/uapi" ]]; then
    kernel_flags+=(-DCMAKE_C_FLAGS="-I${ROOT}/../open-Euler-Kernel-SP4/include/uapi")
fi

status=0
cmake -S "${ROOT}/src/libobmm" -B "${BUILD}/libobmm" \
    -DCMAKE_EXPORT_COMPILE_COMMANDS=ON \
    "${kernel_flags[@]}" || status=$?
cmake -S "${ROOT}/src/libobmm-accel" -B "${BUILD}/libobmm-accel" \
    -DCMAKE_EXPORT_COMPILE_COMMANDS=ON || status=$?

python3 - "${OUT}" "${BUILD}/libobmm/compile_commands.json" \
    "${BUILD}/libobmm-accel/compile_commands.json" <<'PY'
import json, os, sys
out = sys.argv[1]
cmds = []
for path in sys.argv[2:]:
    if os.path.isfile(path):
        with open(path, encoding="utf-8") as f:
            cmds.extend(json.load(f))
if not cmds:
    sys.exit(2)
with open(out, "w", encoding="utf-8") as f:
    json.dump(cmds, f, indent=2)
    f.write("\n")
PY
py_status=$?

if [[ ${py_status} -ne 0 ]]; then
    echo "cmake did not write compile_commands.json (exit ${status}/${py_status})." >&2
    echo "VS Code can still jump inside this tree via .vscode include paths." >&2
    echo "Install cmake and gcc, optionally set KERNEL_SRC to a matching kernel tree, and retry." >&2
    exit 1
fi

echo "Wrote ${OUT}"
echo "In VS Code: Ctrl+Shift+P -> Developer: Reload Window"
echo "then Ctrl+Shift+P -> C/C++: Reset IntelliSense Database"
exit "${status}"
