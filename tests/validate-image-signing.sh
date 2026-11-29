#!/usr/bin/env bash
set -euo pipefail

fixture="$(mktemp -d)"
trap 'find "$fixture" -depth -delete' EXIT
export PATH="$fixture:$PATH"
export LOG="$fixture/commands"
export GITHUB_REPOSITORY=Blue-Ridge-Systems-Consulting/blue-ridge-container-images
export GITHUB_REF=refs/heads/main GITHUB_RUN_ID=123 GITHUB_ACTOR=fixture GHCR_TOKEN=mock-token
export GITHUB_STEP_SUMMARY="$fixture/summary"
export SOURCE_IMAGES='localhost/reo-ai:test, localhost/ray-tools:test'
export DIGEST="sha256:$(printf '%064d' 1)"
export OTHER_DIGEST="sha256:$(printf '%064d' 2)"
sign_script=scripts/sign-reo-images.sh

cat > "$fixture/skopeo" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf 'skopeo %s\n' "$*" >> "$LOG"
case "$1" in
  inspect)
    if [[ "${MODE:-}" == bad-digest && "${!#}" == *:blue-ridge-public ]]; then
      printf '%s\n' "$OTHER_DIGEST"
    else
      printf '%s\n' "$DIGEST"
    fi
    ;;
  login)
    [[ "$2" == --authfile ]]
    cat >/dev/null
    printf '{}\n' > "$3"
    ;;
  copy)
    [[ "$2 $3" == '--all --preserve-digests' ]]
    [[ "${*: -2:1}" == *@sha256:* && "${!#}" == *:blue-ridge-public ]]
    ;;
  logout)
    unlink "$3"
    ;;
  *) exit 1 ;;
esac
MOCK

cat > "$fixture/cosign" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf 'cosign %s\n' "$*" >> "$LOG"
[[ "${!#}" =~ @sha256:[0-9a-f]{64}$ ]]
if [[ "$1" == verify ]]; then
  [[ "$2" == --certificate-identity && "$3" == https://github.com/Blue-Ridge-Systems-Consulting/blue-ridge-container-images/.github/workflows/publish-reo-laptop-containers.yml@refs/heads/main ]]
  [[ "$4" == --certificate-oidc-issuer && "$5" == https://token.actions.githubusercontent.com ]]
  [[ "${MODE:-}" != bad-signature || "${!#}" != */reo-tools@* ]]
fi
MOCK
chmod +x "$fixture/skopeo" "$fixture/cosign"

expect_failure() {
    if "$@"; then
        echo "Expected command to fail: $*" >&2
        exit 1
    fi
}

: > "$LOG"
bash "$sign_script"
awk '/^cosign verify/{seen++} /^skopeo copy/{if(seen<2) exit 1; copies++} END{if(copies!=2 || seen!=4) exit 1}' "$LOG"
grep -Fq "ghcr.io/blue-ridge-systems-consulting/reo-tools@$DIGEST" "$GITHUB_STEP_SUMMARY"

: > "$LOG"
expect_failure env MODE=bad-signature bash "$sign_script"
! grep -q '^skopeo copy' "$LOG"

expect_failure env MODE=bad-digest bash "$sign_script"

: > "$LOG"
expect_failure env GITHUB_REF=refs/heads/untrusted bash "$sign_script"
expect_failure env SOURCE_IMAGES='localhost/ray-tools:a,localhost/ray-tools:b' bash "$sign_script"
expect_failure env SOURCE_IMAGES='docker.io/other/image:latest' bash "$sign_script"
test ! -s "$LOG"
