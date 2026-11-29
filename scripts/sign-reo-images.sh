#!/usr/bin/env bash
set -euo pipefail

registry=ghcr.io/blue-ridge-systems-consulting
repo=Blue-Ridge-Systems-Consulting/blue-ridge-container-images
identity="https://github.com/$repo/.github/workflows/publish-reo-laptop-containers.yml@refs/heads/main"
issuer=https://token.actions.githubusercontent.com
[[ "${GITHUB_REPOSITORY:-}" == "$repo" && "${GITHUB_REF:-}" == refs/heads/main ]]
[[ "$GITHUB_RUN_ID" =~ ^[0-9]+$ ]]

sources="$(bash scripts/reo-image-sources.sh)"
export DOCKER_CONFIG
DOCKER_CONFIG="$(mktemp -d)"
authfile="$DOCKER_CONFIG/config.json"
trap 'if [[ -f "$authfile" ]]; then unlink "$authfile"; fi; rmdir "$DOCKER_CONFIG"' EXIT

digest_of() {
    skopeo inspect --no-creds --no-tags --format '{{.Digest}}' "docker://$1"
}

verify_signature() {
    cosign verify --certificate-identity "$identity" --certificate-oidc-issuer "$issuer" "$1" >/dev/null
}

declare -a images=() digests=()
while IFS=$'\t' read -r name _; do
    image="$registry/$name"
    digest="$(digest_of "$image:reo-laptop-$GITHUB_RUN_ID")"
    [[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]]
    images+=("$image")
    digests+=("$digest")
done <<< "$sources"

printf '%s' "$GHCR_TOKEN" | skopeo login --authfile "$authfile" --username "$GITHUB_ACTOR" --password-stdin ghcr.io
unset GHCR_TOKEN
for i in "${!images[@]}"; do
    pinned="${images[i]}@${digests[i]}"
    cosign sign --yes "$pinned"
    verify_signature "$pinned"
done

# Promote only after all selected digests have verified signatures.
for i in "${!images[@]}"; do
    image="${images[i]}"
    skopeo copy --all --preserve-digests --authfile "$authfile" \
        "docker://$image@${digests[i]}" "docker://$image:blue-ridge-public"
done

skopeo logout --authfile "$authfile" ghcr.io
for i in "${!images[@]}"; do
    image="${images[i]}"
    [[ "$(digest_of "$image:blue-ridge-public")" == "${digests[i]}" ]]
    verify_signature "$image@${digests[i]}"
    printf -- '- %s@%s\n' "$image" "${digests[i]}" >> "$GITHUB_STEP_SUMMARY"
done
