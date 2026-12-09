# Security Policy

## Supported Versions
Security fixes are applied to the latest release on the `main` branch.

## Reporting a Vulnerability
Please report security issues privately through **GitHub Security Advisories** on the repository (`https://github.com/incrediblesy/Meloplay/security/advisories/new`). Do not open public issues for unpatched security vulnerabilities.

## Privacy & Network Contract
- **Offline-first playback**: Local library scanning, playback, embedded lyrics, ReplayGain normalization, equalizer, playlists, and listening statistics operate entirely offline with zero trackers or analytics SDKs.
- **Optional network traffic**:
  - **Update checks**: Manual or user-triggered HTTPS requests to `api.github.com/repos/incrediblesy/Meloplay/releases/latest`, restricted to official repository release URLs with SemVer validation and a 512 KiB response limit. Incompatible split APKs are never recommended.
  - **Online lyrics**: Optional lookups to `lrclib.net` only when local `.lrc`, embedded lyrics, and cached lyrics are unavailable or when explicitly refetched.
- **Diagnostics**: Exported error logs redact local storage paths, `content://` / `file://` URIs, embedded URL credentials, and Bearer tokens.

## Verifying Official Release APKs
Official release artifacts published via GitHub Releases are accompanied by `SHA256SUMS` and verified in CI against the repository's expected release signing certificate fingerprint (`ANDROID_SIGNING_CERT_SHA256`).
