# Keyless signing for published Reo Laptop images

## Objective and current behavior

Sign the GHCR image digests published by the Reo Laptop workflow. The current
publisher writes both run-specific and stable tags from the laptop and tests
anonymous pulls. It does not sign images.

## Proposed workflow and security

1. Keep source validation and run-specific image pushes on the existing laptop
   runner through its restricted image gateway.
2. On a GitHub-hosted job, resolve those run-specific tags in GHCR, sign the
   selected digests using the main workflow's Sigstore OIDC identity, and
   verify the signature on each digest. Keep registry write and OIDC permissions
   scoped to the jobs that need them.
3. Promote the already-signed digests to `blue-ridge-public`. Require the
   registry to preserve the digest and verify each stable tag after promotion.
   Retain the existing anonymous pull verification through the laptop gateway.

The self-hosted runner gets no signing key or OIDC permission. Only a dispatch
on the canonical `main` ref can publish through the new workflow. The signer
reads the registry manifests and does not run the images. Signatures record
the publication identity and signed digest.

## Validation and rollout

- Run the existing configuration checks and new local fixtures for tag
  promotion ordering, rejected signatures, digest mismatch, and ref allowlist.
- After a reviewed merge, run a validation-only dispatch to exercise image
  selection and gateway access.
- On the next approved publication, verify each advertised stable digest and
  its Sigstore identity, as well as the existing anonymous public pull check.

## Rollback and current outcome

Before a live publication, revert the workflow through normal review. The
existing stable tags are unaffected until a live run promotes signed digests.
If a publish has to be rolled back, restore each selected stable tag to its
prior known-good digest through an approved release action. The previous
digest may predate signing. Preparation and local validation are complete.
No change has been applied to GHCR.
