# Cargo dist fixture qualification (disposable)

Agent: Iceman Contributor Free (iceman-contributor-free, opencode-go) | Family: Iceman


## Purpose

Disposable packaging qualification fixture for [#2](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/2). It exercises the proposed `FFI::Build::File::Cargo` source-build/install mechanism and tests the installed Perl loader outside the source tree.

This is **not** a production module, not a CPAN namespace claim, not G1 completion, not a release, and not a support claim.

## Pinned identity (explicit, recorded)

| Field | Value |
|---|---|
| Tools repo | `FAIR-bioHeaders/FAIR-bioHeaders-Tools` |
| Tools commit | `8156dde789668648e0731381b5b9ccef7277ecfa` (pinned; not "latest main" at read time) |
| ABI | 0.3 (parsed from pinned `crates/fair-bioheaders-tools/src/engine.rs` `ABI_VERSION`) |
| Engine version | 0.3.0 (parsed from pinned workspace `Cargo.toml`) |
| C API crate | `fair-bioheaders-tools-capi` (cdylib, `libfhcore`) |

**No ABI 0.4 chase:** ABI 0.4 in-flight transition is not used. This fixture qualifies the explicit ABI 0.3 / engine 0.3.0 identity above. Older engine 0.2.0 qualification receipts remain historical and are not described as current release qualification.

## What it does

1. Resolves and verifies the pinned Tools commit and parses ABI/engine identity from source.
2. Stages exact Rust source for `fair-bioheaders-tools-capi`, `fair-bioheaders-tools`, `fair-bioheaders-tools-bundles` from the pinned commit into a disposable fixture workspace.
3. Vendors dependencies with `cargo vendor` (network allowed for this staging step; recorded). Writes `.cargo/config.toml` with `net.offline=true` for build.
4. Records staging modifications explicitly (build wiring only): staged layout uses `crates/` paths; retains original capi crate-type (rlib needed for cargo test link, shared lib for FFI); removes upstream `header_smoke.rs` C staticlib-ancestor-layout test that breaks under isolated CARGO_TARGET_DIR (not Perl FFI qualification target); stages `examples/` and `tests/` for upstream capi tests resolving `{REPO}/...`. No semantic C API source changes; all modifications recorded in receipt.
5. Creates a fresh distribution tarball and extracts it.
6. Provides pinned spec corpora (v0.6.0, 34bbe21a) required by upstream capi tests invoked by `FFI::Build::File::Cargo`; recorded in receipt.
7. Builds/installs via `FFI::Build::File::Cargo` (Makefile.PL/make/make install) in an isolated environment with `CARGO_NET_OFFLINE=true`, isolated `CARGO_HOME`, and isolated `CARGO_TARGET_DIR` (no inherited Cargo target/cache state).
8. Tests installed Perl loader outside the source tree: module load, ABI major/minor, engine version, options/engine lifecycle, ownership/cleanup, null frees no-op, error controls, required-check manifest, no skip/todo.
9. Runs fail-closed negative controls: missing vendor input, corrupt vendor checksum/input, wrong ABI expected, wrong engine expected, missing installed library/no arbitrary system-library fallback.

## Isolation / network claims

| Claim | Status |
|---|---|
| Cargo-offline build after vendoring (`net.offline=true`, `CARGO_NET_OFFLINE=true`) | Enforced by fixture config/env; receipt records it |
| Isolated CARGO_HOME/CARGO_TARGET_DIR (no inherited target/cache) | Enforced |
| Fresh dist extraction tested outside source tree | Enforced |
| OS-level network denial | NOT_RUN unless explicitly enforced and recorded; cargo-offline is not OS-level denial |
| cpanm build-dep install network | May use network; recorded separately from cargo-offline build |

## Required checks / fail-closed

Qualification script requires exact named checks; missing, duplicate, or not-ok required checks fail. TAP skip/todo is rejected in the installed loader test. Negative controls must fail closed.

## Historical run (2026-12-02, local)

This receipt predates the PR review corrections below. Its PASS records the old
harness result and does not qualify the corrected controls.

- Status: **PASS** (43/43 checks ok, 36/36 required checks satisfied)
- Identity: Tools `8156dde789668648e0731381b5b9ccef7277ecfa`, ABI 0.3, engine 0.3.0
- Platform (measured, not generalized): darwin 26.0 arm64, Perl 5.034001 darwin-thread-multi-2level, use64bitint/useithreads define, ivsize=8
- Isolation: fresh extraction, isolated CARGO_HOME, no inherited Cargo target/cache, `CARGO_NET_OFFLINE=true`+`net.offline=true` for build; OS-level network denial NOT_RUN
- Vendored crates: 209; dist tarball sha256 `1a8aecc72247846e309282473f03d8ff7fd5a030a7905d7dd4daf4df443b56be`
- Installed lib sha256 `7f766544e7661fc5b5af6ff456f10f2fbf224d53378c48498f3d35fcc9cc727c` (10773984 bytes)

## Review corrections (2026-12-03)

The fixture explicitly selects `ffi/Cargo.toml` through its `.fbx` build control.
The runner clears inherited `CARGO_TARGET_DIR` unless a control supplies one and
reports signal termination as failure. Both supplied and cached specification
corpora must have the exact pinned HEAD and clean tracked/untracked content;
the receipt records the verified identities.

Installed tests stop before further native operations on ABI or engine mismatch.
Vendor controls run from the directory containing Cargo's source replacement
configuration, first resolve intact inputs, then require a missing-dependency or
checksum diagnostic after mutation. The missing-library control keeps the Perl
module installed and removes only its native libraries. Eleven native regression
assertions cover runner isolation, signal status, mismatch call ordering and typed JSON success/failure values.
Current CI evidence belongs to the reviewed PR head; the historical receipt above
is preserved without relabelling its result.

## Evidence

- Qualification script: `scripts/ffi_cargo_dist_qualification.pl`
- Disposable fixture: `fixtures/fhcore-cargo-dist/`
- Receipt: `issue-review/perl-issue2-cargo-dist-fixture-20261202/cargo-dist-qualification-receipt.json`
- CI workflow: `.github/workflows/perl-cargo-dist-qualification.yml` (bounded; immutable action refs)

## NOT_RUN / boundaries

- Full production-binding acceptance (G1/exact-ABI production gate separate).
- Platform matrix beyond the measured environment/CI job.
- CPAN packaging, PAUSE upload, release, publication.
- XS fallback.
- Arbitrary system-library fallback.
