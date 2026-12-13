# CI artifact retention

The checked-out channel's [Checks workflow](../.github/workflows/checks.yml) is
authoritative for artifact lifetime. Current workflows retain:

| Artifact | Retention |
| --- | ---: |
| Test/release diagnostics; Stable dependency-audit reports | 90 days |
| Unsigned Android APK | 30 days |

CI success alone does not publish an app. Retain compact hashes, source pins and
qualification evidence with the release/PR before temporary CI artifacts expire.
Preview/Dev manual Android builds also produce
`channel-provenance-<channel>-<sha>`: only `apk.json`,
`build-environment.txt` and `chess-upstream-review.json`. Preview publication
requires its exact original ZIP, downloaded through the artifact API and
checked against GitHub's official digest. Extracting and repacking changes
that digest. See [Preview/Dev publication](PREVIEW_RELEASING.md) for binding it
to the actual unsigned APK hash/channel/version and the sealed local record.
Existing Stable artifact names and gates remain in place.

Clean task-owned bulk according to [Build workspace](BUILD_WORKSPACE.md); do not
keep local APK archives merely because a CI artifact will expire.
