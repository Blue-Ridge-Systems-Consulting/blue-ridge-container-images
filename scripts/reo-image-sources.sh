#!/usr/bin/env bash
set -euo pipefail

# Output the registry package name and local source reference for each selection.
[[ "${SOURCE_IMAGES:-}" != *$'\n'* ]] || { echo 'Image selections must be on one line.' >&2; exit 1; }
IFS=',' read -r -a images <<< "${SOURCE_IMAGES:?Select at least one image}"
(("${#images[@]}" > 0)) || { echo 'No images were selected.' >&2; exit 1; }

declare -A seen=()
for source in "${images[@]}"; do
    source="${source//[[:space:]]/}"
    [[ "$source" =~ ^localhost/(reo-ai|ray-tools|olmoai|apertusai):[A-Za-z0-9._-]+$ ]] || {
        echo "Unsupported source image: $source" >&2
        exit 1
    }
    name="${BASH_REMATCH[1]}"
    if [[ "$name" == ray-tools ]]; then name=reo-tools; fi
    [[ -z "${seen[$name]:-}" ]] || { echo "Duplicate image: $name" >&2; exit 1; }
    seen[$name]=1
    printf '%s\t%s\n' "$name" "$source"
done
