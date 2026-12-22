# CPAN readiness checklist (Tools-Perl #4)

**Status: preparation only.** No CPAN upload, PAUSE action, namespace claim or release is
performed or authorised by this document. It records what is decided, what is proposed and
what is still blocked, so the eventual #4 handoff is reviewable.

Pinned context: default branch `licensing-guidance-perl`; repository has no production
module yet. See [`AGENTS.md`](../AGENTS.md), [`PACKAGING_PREPARATION.md`](PACKAGING_PREPARATION.md)
and [`PLANNING_DOCS.md`](PLANNING_DOCS.md).

## 1. Gates before any CPAN action

| Gate | State | Owner |
| --- | --- | --- |
| G1 / exact-ABI production binding disposition | **Blocked.** Bounded G1 pair accepted; no production Perl API accepted. | #1, #2, Specification #296 |
| Production Perl module and POD | **Not present.** No `lib/`, no `Makefile.PL`/`Build.PL`, no `META.json`. | #1 |
| Distribution name and CPAN namespace | **Unresolved.** Do not invent one. | #4 + maintainers |
| PAUSE account, permissions and ownership | **Human-controlled.** No account creation or claim here. | Maintainers |
| Installed-package acceptance across the promised matrix | **Partial.** [Perl #24](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/pull/24) merged as [`6874f2320`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/commit/6874f232073fc0c1fc24741ce1ebe6f4369d0aeb). It exercises install-managed native placement, per-step gating, upgrade, rollback, corruption and refusal in a disposable distribution. No production package exists. | #2, #24 |
| Offline/restricted-network install evidence | **Partial.** The disposable harness verified OS-level network denial on Darwin. The separate Cargo-dist fixture has Cargo-offline evidence only. Production offline installation remains **NOT_RUN**. | #2, #210 |
| Checksums, provenance and rollback owner for a release | **Not defined** for a real release. | #4 |
| Licence and third-party notices in the distribution | **Prepared.** MPL-2.0 `LICENSE`; third-party inputs are fetched, not distributed here. | #4 |

CPAN publication remains blocked until the production-binding rows are satisfied.

## 2. Distribution identity (unresolved)

Not decided here: distribution name, module name(s), CPAN namespace, abstract, author
identity and PAUSE owner. The disposable fixture uses `Local::FHCoreInstalled` only to
qualify installation; it is **not** a proposed CPAN name. Any name proposal belongs in #4
and needs maintainer confirmation before metadata is written.

## 3. Proposed distribution contents

Based on the accepted packaging direction, not on an existing release:

| Path | Purpose | State |
| --- | --- | --- |
| `lib/.../*.pm` | Thin Perl wrapper over the C ABI | Not created (G1/ABI gated) |
| `share/` or vendor path | Private `libfhcore` built from pinned engine source | Mechanism qualified in the Cargo-dist fixture |
| `ffi/` or vendored source | Pinned engine source + vendored crate inputs for offline build | Proposed by #210 baseline |
| `t/*.t` | Perl-native installed-package tests | Partial (disposable distribution) |
| `README`, `LICENSE`, `Changes`, POD | User documentation and provenance | `README`/`LICENSE` exist; `Changes`/POD do not |
| `META.json`/`META.yml`, `MANIFEST` | Generated release metadata | Not created |

Must **not** ship: qualification receipts with machine-specific paths, temporary worktrees,
secrets, or a second engine implementation.

## 4. Dependency provenance

| Dependency | Use | Provenance / state |
| --- | --- | --- |
| `FFI::Platypus` (>= 2.00; measured 2.12) | Runtime FFI loader | CPAN; not vendored. Needed by the installed module. |
| `FFI::Build::MM` (1.00), `FFI::Build::File::Cargo` (0.17) | Configure/build of the vendored Rust engine | CPAN; build-time only. |
| `ExtUtils::MakeMaker` | Distribution build | Perl core. |
| Rust toolchain `1.100.0` | Builds `libfhcore` from pinned source | `rust-toolchain.toml` in the Tools checkout; not a Perl dependency. |
| `JSON::PP`, `Digest::SHA`, `IO::Compress::Gzip`, `Test::More`, `File::Temp`, `File::Path`, `Getopt::Long` | Qualification harness only | Perl core; not necessarily shipped. |

No dependency is vendored in this repository today. A release must record exact Perl dependency versions and the engine commit/ABI/bundle identity.

## 5. Reproducible build and install checks

Already qualified or specified:

- `cargo build --locked` from the pinned engine commit (the Linux qualification job).
- Cargo-offline build with vendored inputs in the Cargo-dist fixture; isolated `CARGO_HOME` and `CARGO_TARGET_DIR`.
- The [disposable harness](../scripts/ffi_installed_verify_qualification.pl) at [`f02f198`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/commit/f02f1986d1677fdcd276fffa826701f281304060) exercised exact-path discovery, ABI handshake, missing/corrupt-library refusal, install-managed library placement, separate configure/build/install gating, upgrade and rollback. The [ABI 0.6 run](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/actions/runs/51106614429) and [ABI 0.7 candidate](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/actions/runs/51106594412) are separate. ABI 0.6 remains the qualification pin. Production installation remains **NOT_RUN**.
- `MANIFEST`/`make disttest` and `cpanm` install of the real distribution: **NOT_RUN** (no release distribution).

Still missing for a real CPAN candidate: `make disttest`, `cpanm --installdeps` / offline install of the release tarball, `META` validation, POD coverage, and a reproducible tarball digest.

## 6. Release sequence (proposed, not executed)

1. Merge the production binding only after G1/exact-ABI disposition.
2. Confirm the distribution name, namespace and PAUSE permissions with maintainers.
3. Build the tarball, run `make disttest` and installed-package acceptance.
4. Record checksums, provenance, SBOM and the rollback artifact.
5. Human PAUSE upload; then verify CPAN indexing and MetaCPAN rendering separately.
6. Only then describe the package as published.

## 7. Non-claims

No CPAN availability, namespace ownership, package identity, release date, DOI, support
matrix or production compatibility is claimed. A disposable installed fixture is not a
CPAN candidate.
