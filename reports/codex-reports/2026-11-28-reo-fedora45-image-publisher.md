# Fedora 45 laptop image publisher

The Fedora 45 organization runner is online in the laptop's existing `runner-reo-fedora45` migration pod. This proposal routes the existing publisher through pinned SSH and a forced host command that accepts only its supported image operations and the existing repository and tag allowlists. The gateway does not mount the host Podman socket in the runner, grant a general shell, or reuse the fleet SSH key.

Before merging, install the reviewed gateway on reo-laptop and authorize its dedicated public key with a forced command and forwarding disabled. Store the corresponding private credential in the repository's `REO_IMAGE_HOST_SSH_KEY` secret. Test the credential with a read-only inventory dispatch and leave the old runner available until the replacement is verified. The gateway and credential were not installed as part of this PR. No images were pushed for validation.

## Keyless signing for the existing publisher

The signing change retains the Fedora 45 image gateway for local selection,
run-specific pushes, and anonymous public pull checks. A GitHub-hosted job
signs and verifies each selected GHCR digest using the `main` workflow's
Sigstore identity. Only verified digests may be promoted to
`blue-ridge-public`. The public-repo laptop runner has no signing key or OIDC
permission.

Local configuration checks passed. Fixtures verified promotion ordering and
rejection of invalid signatures, mismatched digests, and untrusted refs.
Repository review and the first live signed publication remain pending.

## 2026-12-15 — Check host gateway and Podman helper syntax on pull requests

Added both helper paths to validation. Python compilation, shell syntax and existing publication configuration tests passed locally. No image publication or host invocation.

The pull request carries the signed change and hosted check results. Revert the merged change to restore the previous behavior.

## Bound publication validation and discard checkout credentials · December 18, 2026

Set a ten-minute limit for configuration validation. Preserve full history and disable persisted credentials. The publication validation script passed locally. No publication job changed.

Actionlint and diff checks passed. Revert through a reviewed change if validation regresses.
