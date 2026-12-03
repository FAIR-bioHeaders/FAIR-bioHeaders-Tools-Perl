# Perl Packaging Preparation (Tools-Perl #2)

**Status:** bounded packaging-preparation artifact for [FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl#2](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/2).  
**Agent:** Iceman Contributor Free (iceman-contributor-free, opencode-go) | **Family:** Iceman  
**Date:** 2026-12-02

This document is **preparation only**. It does not create a production Perl module scaffold, claim CPAN/PAUSE availability, upload anything, claim namespace ownership, create accounts, release, or push images. Production binding implementation remains **G1/exact-ABI gated**.

## Evidence / label legend

| Label | Meaning |
|---|---|
| **OBSERVED** | Measured in this run with recorded command/receipt/artifact identity. |
| **PROPOSED / unverified** | Planned; not executed and not a support claim. |
| **NOT_RUN** | Identified but not executed; never a pass. |
| **BLOCKED** | Cannot be completed before named gate/dependency. |

## Scope and gates

- **Delivered evidence reused (not rerun):** Perl #1/#2 FFI::Platypus qualification probe, 7/7 subtests pass, exact `libfhcore` from Tools `831eaf700f4018d4a6fe38ed58e0971a22acf4f6` (ABI 0.3, engine 0.2.0), arm64 darwin Perl 5.34.1 ithreads ivsize=8. Receipt: `issue-review/perl-ffi-platypus-probe-20261201/receipt.txt`.
- **New executable qualification:** `scripts/ffi_loader_qualification.pl` (this PR) — discovery/loading/ABI identity/refusal/lifecycle-cleanup smoke through Perl-native FFI::Platypus. Offline executable against the exact local artifact; see receipt below.
- **G1/exact-ABI gate:** Perl #1 records production gate “after G1 and a stable C ABI; ABI 0.x uses exact matching”. No authoritative G1-complete declaration was located in checked issue bodies during this run; this work is bounded preparation/qualification, not production implementation.
- **No XS:** No speculative XS fallback. XS is only a fallback if executed FFI failure demonstrates need and explicit design disposition is recorded (accepted direction in #2).

## 1. Exact-library discovery, loading, and ABI verification

The distribution MUST identify, locate, and verify the intended library/ABI before using it. It MUST refuse missing, incompatible, or ambiguous candidates. It MUST NOT load an arbitrary system library by plain name search.

### Candidate identification contract (PROPOSED packaging contract; loader controls OBSERVED)

| Step | Requirement | Refusal condition |
|---|---|---|
| 1. Explicit source | Candidate comes from an explicit absolute path configured by the installed distribution (private share/vendor dir) or an explicit operator-supplied path for qualification. No default `FFI::Platypus->lib('fhcore')` name search. | Plain name/ambiguous relative name refused before load. |
| 2. Filesystem identity | Resolve to absolute path; must be regular readable file; filename must match recognized `libfhcore.(dylib|so|dll...)` pattern for the target. | Missing, unreadable, directory, symlink-to-missing, or non-matching filename refused. |
| 3. Content identity | Record SHA-256 and size of the exact artifact. For packaged releases, compare against pinned expected identity/provenance (checksums/SBOM/provenance as applicable). | Checksum/provenance mismatch refused. |
| 4. Load | Load only by explicit absolute path via FFI::Platypus. | Load failure reported as structured/actionable incompatible/missing-library failure. |
| 5. ABI handshake | Call `fh_abi_major`, `fh_abi_minor`, `fh_engine_version`; compare to pinned expected values. ABI 0.x requires exact major/minor match per accepted #1 decision. | Any mismatch refused as structured incompatible-library error; no fallback to another engine. |
| 6. Runtime smoke | Minimal lifecycle smoke (`fh_options_new`/`fh_engine_new`/free, NULL free no-op) before claiming qualification. | Smoke failure refused; cleanup attempted. |

### OBSERVED qualification (this run)

Command (offline, exact local artifact):

```sh
PERL5LIB=/private/var/folders/8h/k60h1ytj1h1b_l_gz71g2w1j228r20/T/opencode/perl-ffi-probe/local/lib/perl5 \
  perl scripts/ffi_loader_qualification.pl \
  --lib /private/var/folders/8h/k60h1ytj1h1b_l_gz71g2w1j228r20/T/opencode/cargo-target-831eaf7/debug/libfhcore.dylib \
  --expect-abi-major 0 --expect-abi-minor 3 --expect-engine 0.2.0 \
  --receipt /tmp/perl-ffi-loader-qualification-receipt.json
```

Result: **PASS 9/9 top-level TAP tests**; **22/22 required named check identities** recorded as successful in receipt (no missing, duplicate, skipped, or TODO required checks). Receipt (refreshed at this head): `issue-review/perl-issue2-packaging-prep-20261202/ffi-loader-qualification-receipt-refreshed.json`.

Count semantics: top-level TAP tests are the Test::More plan/subtests visible in TAP output; required named check identities are the fail-closed receipt manifest entries (exact names) that must each be present exactly once with `ok=1`. These counts are related but not identical; both must pass.

Key observed controls:

- Discovery refused: missing path, ambiguous system name `libfhcore.dylib`, ambiguous short name `fhcore`, relative path with slash, empty path, directory, non-matching filename.
- Loaded explicit absolute path only; ABI 0.3 / engine 0.2.0 matched expected.
- Lifecycle smoke passed: options/engine new/free; NULL frees no-op.
- Non-zero checks executed guard present.
- Required-check manifest present/unique/successful; TAP skip/todo rejected fail-closed.

## 2. Loader failures, byte/length/error/lifetime behavior, and cleanup

### OBSERVED in this run (loader/discovery/lifecycle)

- Missing/incompatible/ambiguous candidates refused before use (see receipt checks).
- ABI/engine mismatch is a refusal condition (contract enforced by comparison; negative mismatch case is a contract check in script, not a separate bad binary build).
- Lifecycle cleanup smoke: `fh_engine_free`/`fh_options_free` on success path; `fh_error_free(NULL)`, `fh_engine_free(NULL)`, `fh_options_free(NULL)` no-op.

### OBSERVED in prior delivered probe (reused, not rerun)

From `issue-review/perl-ffi-platypus-probe-20261201/receipt.txt` (7/7 pass, 2026-12-01):

- Byte pointer+length with embedded NUL/non-UTF8 octets through `fh_verify_bytes`; no crash; structured outcome.
- Invalid inputs/structured errors: NULL engine rc=1/code=1; NULL data len>0 rc=1/code=1; invalid op rc=3/code=3; NULL free no-op.
- Handle release exactly once on success and Perl exception paths (engine/result DESTROY discipline; probe bug fixed before final receipt).
- CLONE_SKIP/refusal for unsupported interpreter/thread sharing in ithreads env.
- Exact integers via IV/UV/pack-unpack q and Math::BigInt exact-text path; no lossy NV.

### NOT_RUN / limitations

- No Windows loader behavior measured.
- No musl/Alpine dlopen-able shared-library qualification executed here. **The Alpine static archive is not automatically a dlopen-able FFI::Platypus provider**; shared-library qualification must be distinguished from static archive packaging proposals (Tools #259 blanket musl limitation was disproved for specific cases, but this does not qualify static archives as FFI providers).
- No 32-bit IV Perl measured.
- No cross-interpreter/thread actual handle sharing tested beyond CLONE_SKIP/refusal control in measured env.
- No production Perl binding module behavior claimed.

## 3. Reproducible dependency/build handling and offline qualification

### Accepted direction (from #2 decisions; PROPOSED until implemented/evidenced)

- Primary mechanism: FFI::Platypus, with `FFI::Build::File::Cargo` building vendored engine cdylib offline at install time into distribution private share directory, loaded by absolute path. No default binary download.
- Fallback: XS staticlib linked into XS object only if executed FFI failure demonstrates need and explicit design disposition is recorded.
- ABI handshake runs on load; mismatch is a structured error.

### Offline qualification (OBSERVED where feasible)

| Item | Status | Evidence |
|---|---|---|
| Exact C ABI artifact build from pinned commit | OBSERVED | Tools `831eaf700f4018d4a6fe38ed58e0971a22acf4f6`, `cargo build -p fair-bioheaders-tools-capi --lib`, isolated `CARGO_TARGET_DIR`, debug libfhcore.dylib sha256 `4b0b6ffa...a624`. |
| FFI::Platypus available in isolated Perl local lib | OBSERVED | FFI::Platypus 2.12 installed by cpanm into `/private/var/folders/.../opencode/perl-ffi-probe/local`; no system Perl modification. |
| Loader qualification against exact artifact | OBSERVED | `scripts/ffi_loader_qualification.pl` PASS 9/9 top-level TAP tests, 22/22 required named check identities; refreshed receipt in issue-review. |
| Full offline vendored Cargo build inside Perl dist install flow (`FFI::Build::File::Cargo`) | NOT_RUN | Requires production packaging scaffold and build integration; G1/exact-ABI gated. |
| Clean installed-distribution acceptance across promised matrix | NOT_RUN | No production dist/install yet. |

### Reproducible dependency/build handling (PROPOSED)

- Pin engine source by reviewed commit/tag and record SHA-256/SBOM/provenance as applicable.
- Pin Perl tool deps (`FFI::Platypus`, `FFI::CheckLib` only where safe/explicit - but no arbitrary system fhcore search; build deps as required) with versions in lock/metadata.
- Build in isolated environment; record `perl -V`, OS/CPU/libc, cargo/rustc versions, target triple, artifact hash.
- No network fetch at install time for engine binary by default; vendored/pinned source inputs required for offline build path.
- Do not silently build or download a different core when the supported artifact is absent.

## 4. Environment and artifact identities (measured; not generalized)

| Field | Measured value |
|---|---|
| Date | 2026-12-02 (loader qualification refresh + negative controls), 2026-12-01 (FFI probe) |
| OS | darwin 26.0 |
| CPU/archname | darwin-thread-multi-2level / arm64 (Mach-O arm64 dylib) |
| Perl | 5.034001 |
| ivsize / uvsize | 8 / 8 |
| use64bitint | define |
| usethreads / useithreads | define / define |
| ccname (Config) | gcc |
| libc | not reported by Perl Config on this platform (recorded as unknown in probe) |
| FFI::Platypus | 2.12 (isolated local lib) |
| Tools commit | `831eaf700f4018d4a6fe38ed58e0971a22acf4f6` |
| C ABI | 0.3 (observed) |
| Engine version | 0.2.0 (observed) |
| libfhcore.dylib sha256 | `4b0b6ffa4839c683161098d558e88a4501c8dc0b63819d4c97b8c66d211fa624` |
| libfhcore.dylib size | 21976048 bytes |

**Artifact identity note:** this qualification is against the exact debug `libfhcore` built from Tools `831eaf700f4018d4a6fe38ed58e0971a22acf4f6` (ABI 0.3, engine 0.2.0). It is **not** qualification of the released engine 0.3.0 or any other artifact. Future qualification against engine 0.3.x/release artifacts must record new exact identities and receipts; do not silently reuse this receipt.

Unmeasured targets remain **PROPOSED/NOT_RUN**: linux x86_64 glibc, linux aarch64 glibc, macOS x86_64, Windows, Alpine/musl, 32-bit IV, non-threaded Perl, other Perl versions, release-built artifacts, installed-distribution layout.

## 5. Candidate contents, notices, provenance, upgrade/rollback

### Candidate distribution contents (PROPOSED; no scaffold created)

- `lib/` Perl modules (thin FFI wrapper only) — **NOT CREATED** (G1/exact-ABI gated).
- `ffi/` or vendored engine source/build metadata pinned to reviewed Tools commit/tag.
- `share/` or private lib location for built `libfhcore` artifact; loaded by absolute path.
- `scripts/` qualification/tooling (non-production) as appropriate.
- `t/` Perl-native tests: loader refusal, ABI handshake, byte/length/NUL/non-UTF8, invalid/structured errors, cleanup/DESTROY/exception paths, CLONE_SKIP/thread refusal, exact integer no-lossy-NV, installed-package smoke.
- `LICENSE` / `COPYING` / `NOTICE` preserving MPL-2.0 and historical/third-party provenance; do not relicense upstream.
- `META.json`/`META.yml`, `Makefile.PL`/`Build.PL`/`Dist::Zilla` config as decided - **NOT CREATED**.
- `README`, POD, `Changes`.
- `provenance/` or release metadata: engine commit/tag, ABI version, artifact checksums, SBOM/provenance references, build environment.

### Notices / provenance (PROPOSED requirements)

- Preserve MPL-2.0 for applicable project-owned contributions; preserve historical USDA public-domain and third-party notices as applicable.
- Record exact engine source revision, ABI major/minor, engine version, artifact hashes, and build tool versions.
- Do not claim CPAN availability, namespace ownership, or published support without evidence.
- Candidate release artifacts must distinguish source checkout, built artifact, prepared dist tarball, PAUSE upload, CPAN index, MetaCPAN rendering, and installed-package acceptance.

### Upgrade / rollback (PROPOSED)

- **Upgrade:** only to a distribution whose pinned engine/ABI/contract identity is documented compatible; ABI 0.x requires exact match. Run installed-package qualification before relying on new release.
- **Rollback:** retain prior known-good dist/artifact identity and checksums. Reinstall prior exact version; verify ABI handshake and smoke tests. Rollback complete only when Perl wrapper + native artifact + metadata are consistent; never mix new wrapper with old incompatible native artifact.
- **Refusal behavior:** incompatible ABI/engine/checksum => structured error, no silent fallback, no arbitrary system library load.

## 6. Negative controls and fail-closed qualification evidence

- `scripts/ffi_loader_qualification.pl` enforces a required named-check manifest: missing, duplicated, skipped, or TODO required checks fail closed; top-level TAP skip/todo is rejected. Receipt includes `required_checks`, `checks`, `required_check_failures`, and `tests.required_checks_ok`.
- `scripts/ffi_loader_negative_controls.t` provides executable negative controls (OBSERVED when run with exact artifact): injected lifecycle `skip_all` fails closed with nonzero exit and FAIL receipt; missing required check fails closed; duplicate required check fails closed; ABI mismatch fails closed; engine version mismatch fails closed; unwritable receipt fails closed.
- The 2026-12-02 reviewed-head finding (lifecycle skip_all reported PASS) is covered by the negative control and no longer reproduces on the fixed script.

## 7. CI reconciliation (explicit)

- **Previous state (before PR #15):** no CI workflows configured on default branch; check collection empty. An empty check collection is **not** a green gate and **not** an automatic N/A.
- **Bounded loader-qualification check (PR #15, merged):** `.github/workflows/perl-qualification.yml` runs on ubuntu-24.04, builds the exact pinned Tools C ABI source (`831eaf700f4018d4a6fe38ed58e0971a22acf4f6`, ABI 0.3 / engine 0.2.0), runs Perl syntax checks, runs loader qualification, and runs fail-closed negative controls. It is a bounded loader-qualification check only.
- **Bounded cargo dist fixture qualification (this PR, #2 follow-up):** `.github/workflows/perl-cargo-dist-qualification.yml` exercises the disposable `FFI::Build::File::Cargo` dist-fixture qualification on an explicit pinned identity (Tools `8156dde789668648e0731381b5b9ccef7277ecfa`, ABI 0.3 / engine 0.3.0). It is a bounded packaging qualification check only; not production module acceptance, not G1 completion, not CPAN acceptance.
- **Remaining gates / not covered by bounded CI:** full production-binding acceptance across promised matrix with exact compatible ABI artifact; clean installed-distribution acceptance across other OS/CPU/libc/Perl-version/IV-width/threading targets; release-built engine artifacts matching production binding identity; OS-level network denial for stronger isolation claims; CPAN packaging/release gates; G1/exact-ABI production-binding gate. Missing/unexecuted gates remain NOT_RUN/BLOCKED, not pass.

## 8. CPAN #4 handoff

This preparation does **not** perform #4. Handoff to [#4](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/4) requires:

- G1/exact-ABI gate disposition recorded; production binding implementation authorized/appropriate.
- Finalized module/namespace/distribution name and PAUSE permissions/ownership (human-controlled; no account creation/claim here).
- Clean installed-distribution acceptance across promised matrix with Perl-native evidence.
- Candidate dist contents/licenses/notices/provenance complete; META/Changes/POD accurate.
- Offline/restricted-network build/install path evidenced as claimed.
- Human PAUSE upload decision, exact artifact identity, checksums/signatures/provenance, and rollback owner recorded.
- No CPAN availability/indexing claim before actual upload/index/install evidence.

## 9. Non-claims

- No production Perl module scaffold.
- No CPAN upload, namespace claim, account creation, release, or image push.
- No XS fallback introduced.
- No arbitrary system library substituted.
- No unmeasured platform/support claim.
- No G1 gate closure claimed.
- No full offline source-build/installed-distribution qualification claimed by this bounded loader qualification.
