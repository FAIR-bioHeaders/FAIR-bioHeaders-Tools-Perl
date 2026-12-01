# Perl Documentation Plan: FAIR BioHeaders Toolkit (Tools-Perl #3)

**Status:** planning artifact for [FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl#3](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/3).
**Agent:** Veronica (Iceman Contributor Free, opencode-go) | **Family:** Iceman
**Date:** 2026-12-01 (completion pass; reconciles original criteria and reopen audits #issuecomment-7322568759 / #issuecomment-7327689556)

This document is **planning only**. It does not implement bindings/modules/workflows, build artifacts, upload to CPAN, or claim executed installed-package evidence. Proposed examples are PROPOSED/unverified until executed against an installed package and actual binding with recorded evidence.

## Evidence / label legend

| Label | Meaning |
|---|---|
| **CURRENT (observed)** | Observed in current repository state/evidence on cited revision. |
| **PROPOSED / unverified** | Planned future behavior/documentation/test; not executed and not a support claim. |
| **NOT_RUN** | Identified but not executed; never a pass. |
| **BLOCKED** | Cannot be completed until named dependency/gate is satisfied. |

This document outlines the plan for the POD (Plain Old Documentation) and API examples for the Rust-backed Perl client.

## 1. Implementation Premise and Prerequisites
**Important**: This is a planning document for a client that is not yet implemented. The existence of this plan is a prerequisite for development, but the plan itself is unblocked by the following prerequisites:
- **Prerequisite #1**: Implementation of the Rust-backed Perl wrapper. See [Perl #1](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/1).
- **Prerequisite #2**: Finalization of the Perl packaging and distribution strategy. See [Perl #2](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/2).

This plan describes the documentation layer that will be applied once the implementation is available. This PR targets the default branch `licensing-guidance-perl`. No module scaffold, binding implementation, CPAN upload, or release is created by this planning work.

## 2. Documentation Scope and POD Coverage
All modules will follow standard CPAN POD structure. POD is planned for MetaCPAN rendering and CPAN-installed `perldoc` availability without duplicating normative specifications; normative schema/contract details are referenced by pinned versioned identifiers.

- **Required POD sections** (planned coverage per module/distribution as applicable):
    - `NAME`: Module name and a one-line description.
    - `SYNOPSIS`: Clear, executable examples of the most common use cases. Examples remain **proposed/unverified** until implemented and tested against the installed package and actual binding.
    - `DESCRIPTION`: Detailed explanation of the module's purpose and the Rust-backed architecture.
    - `INSTALLATION`: Requirements for the Rust toolchain, Perl toolchain, build prerequisites, and CPAN/installed-package installation paths. Document compiler-free versus source-build-requiring-Rust paths only when actually supported and evidenced.
    - `SUPPORTED TARGETS / COMPATIBILITY`: The proposed documentation matrix (Section 3 of this plan), including Perl/platform/core/ABI/contracts, with explicit supported/proposed/unverified/Tier 3 labels and evidence requirements.
    - `API REFERENCE`: Detailed documentation of every public method/function.
        - Arguments (types, required/optional).
        - Return values (scalar, array, hash, object).
        - Diagnostics (structured exceptions and returned verdicts; see Section 5).
    - `LIMITS`: Documentation of resource limits, supported FH types/contracts, and consumer-profile behavior.
    - `TROUBLESHOOTING`: Installation and native-library discovery failures, unavailable/incompatible native artifacts, ABI mismatch, missing Rust toolchain, unsupported target, and integrity/provenance mismatch diagnostics.
    - `UPGRADE / ROLLBACK`: Compatibility/version distinctions, upgrade expectations, rollback procedure, and evidence required before claiming a supported release.
    - `LICENSE`: Explicit reference to the MPL-2.0 license and historical provenance.
    - `SUPPORT / MAINTENANCE`: Support ownership, documentation source/versioning, issue reporting path, and candidate-release handoff responsibilities.

## 3. Proposed Supported Matrix and Compatibility Distinctions
This matrix is **proposed/unverified planning documentation** unless a specific cell is later backed by installed-package acceptance evidence. Do not read it as a current support claim. Targets not listed as supported by evidence remain unverified, unsupported, or Tier 3 as stated.

| Dimension | Proposed documentation target | Status / evidence requirement | Source |
| --- | --- | --- | --- |
| Perl interpreter | Provisional floor Perl 5.26; confirm through installed-package work. Document boolean behavior: `!!1`/`!!0` are real booleans only on Perl 5.36+; on 5.26–5.34 they are ordinary true/false values. | Proposed; requires installed-package confirmation and POD note. | [Perl #1 7173763919](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/1#issuecomment-7173763919), [Perl #2 7173764762](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/2#issuecomment-7173764762) |
| OS / CPU / libc | Initial tested matrix targets the Tier 1 native entries claimed by the project after evidence: linux x86_64 glibc, linux aarch64 glibc, macOS arm64. macOS x86_64 may be documented as Tier 2 only while native runners/equivalent native evidence exist. Windows is Tier 3 for Perl until promoted with required C ABI/path decisions and evidence. Alpine/musl coverage for Perl is unresolved/Tier 3 until native installed-package runtime evidence exists. | Proposed/unverified. No target is supported by cross-build success alone. | [Tools #210 addendum/matrix](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools/issues/210), [Perl #2 7284781482](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/2#issuecomment-7284781482) |
| Threading / integer width | Threaded and unthreaded 64-bit-IV Perl builds are both exercised for the initial supported profile. 32-bit IV remains Tier 3 (allowed, untested/unsupported) until Perl-native CI/runtime evidence exists. Lossless `Math::BigInt` covers narrow integers; exact text decides, never NV/IV coercion. `ivsize < 8` is not an NA refusal by itself; missing Rust toolchain or unsupported OS are NA/unsupported install outcomes as applicable. | Proposed; requires installed-package matrix evidence. | [Perl #1 7173763919](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/1#issuecomment-7173763919), [Tools #210 addendum item 3](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools/issues/210) |
| Core engine | Pinned `fair-bioheaders-tools` engine source/tag identified by reviewed release artifact (e.g., `core-v*` tag + checksums/SBOM/provenance as applicable). No floating/unreviewed engine fetch. | Proposed until implementation pins and verifies. | [Tools #210](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools/issues/210), [Tools #206](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools/issues/206) |
| ABI | C ABI provided by `fh-ffi`/Tools#207 contract. ABI 0.x requires exact match; ABI 1.0 compatibility rules apply at first published wrapper using C ABI per maintainer decision. Load-time handshake failure is a structured incompatible-library error; no arbitrary system library load and no fallback to another engine. | Proposed/decision-recorded; implementation evidence required. | [Perl #1 7173763919](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/1#issuecomment-7173763919), [Tools #207](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools/issues/207) |
| Contracts / FH profile | Initial Perl profile covers four sequence formats and released v0.3.0–v0.6.0 contracts. JSON-LD and microdata reported `NOT_RUN`; draft support requires later decision. | Proposed/decision-recorded; implementation evidence required. | [Perl #1 7173763919](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/1#issuecomment-7173763919) |
| Binding mechanism | Primary: FFI::Platypus over C ABI, with `FFI::Build::File::Cargo` building vendored engine cdylib offline at install time into distribution private share directory, loaded by absolute path. Fallback: XS (staticlib linked into XS object) if FFI dependency/delivery risk makes it necessary. | Proposed/decision-recorded; final mechanism evidenced by implementation/packaging. | [Perl #1 7173763919](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/1#issuecomment-7173763919), [Perl #2 7173764762](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/2#issuecomment-7173764762) |

**Compatibility/version distinctions to document**:
- **Engine version** (pinned `core-v*`/crate source), **ABI major/minor**, **Perl distribution version**, **contract/schema bundle versions**, and **registry/release artifact identity** are distinct. A compatible combination must be documented; equality must not be assumed.
- **Source/development state** is not a supported release. **Prepared archive**, **human PAUSE upload**, **CPAN indexing**, **MetaCPAN rendering**, and **installed-package acceptance evidence** are separate gates.
- **Native installed acceptance** is required before claiming runtime support. Cross-builds, source checkouts, or another language's passing tests are not Perl support evidence.

## 4. Technical Boundary: The Rust Wrapper
- **Rust Ownership**: All FH parsing, selection, validation, and checksums run in Rust. Perl is a thin wrapper using the C ABI; it must not duplicate semantic implementation.
- **Data Handling**:
    - **Inputs and output text**: Carry the accepted [Perl #1 mapping](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/1#issuecomment-7172957531) into POD: downgrade a copy without transcoding, reject wide characters, pass explicit pointer-plus-octet lengths, preserve embedded NULs and use raw filehandle input. Document decoded output text separately.
    - **Values**: Document native IV/UV bounds, lossless `Math::BigInt` construction from exact text without NV coercion, default NV decimals and `exact => 1` mapping to `Math::BigFloat`, null as `undef`, and `!!1`/`!!0` boolean behavior before and from Perl 5.36.
    - **Lifetimes**: Document caller-owned versus Rust-owned data, Rust-provided release functions, result release before return or croak, exactly-once `DESTROY` cleanup, borrowed lifetimes and interpreter/thread boundaries, including `CLONE_SKIP`. Never free Rust allocations with Perl/libc allocators.

## 5. Error Handling and Outcomes
Documentation will specify the accepted [Perl #1 result/exception mapping](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/1#issuecomment-7172957531):
- **Verdicts**: `valid`, `invalid`, `unsupported`, and `limit` are structured returned values; unsupported or unexecuted checks are not passes.
- **Exceptions**: Invalid-argument, IO, cancelled, incompatible-library, and contained internal failures croak with structured exception objects carrying `code`, `fh_rc`, and `message`. Contained Rust panics become internal errors; abort, double panic, OOM, and stack overflow are outside containment and are not promised to produce catchable Perl exceptions.
- **NOT_RUN**: Explicitly documenting cases where a check is skipped (e.g., due to a missing parent, unsupported format/profile, or draft-lane exclusion).
- **Validation Layers**: Documentation will cover all five validation layers (integrity, schema, parent, model, biology).
- **Categories**:
    - **Integrity Errors**: Checksum mismatches.
    - **Schema Errors**: Violation of the JSON Schema contracts.
    - **Parent/Model Errors**: Issues with parent links or model-specific constraints.

## 6. Installation, Native Discovery, and Troubleshooting (Planned POD)
The POD will include installation and troubleshooting guidance tied to the actual binding/packaging design. Commands and package names below are **proposed documentation targets** and must be verified before release; do not treat them as currently working.

- **Installation prerequisites (proposed)**:
    - Supported Perl version and build configuration for the target matrix cell.
    - Rust toolchain/cargo/rustc when source build is required; C toolchain/make headers as required by FFI::Platypus/XS path.
    - Network-isolated/offline build expectation: install from a distribution that contains vendored/pinned engine inputs as designed; no default binary download.
- **Native-library discovery (proposed)**:
    - FFI::Platypus path loads the built cdylib from the distribution's private share directory by absolute path.
    - XS fallback links a staticlib into the XS object.
    - No arbitrary system-library search fallback. The ABI handshake runs at load; mismatch is a structured incompatible-library error.
- **Troubleshooting matrix (proposed POD content)**:

| Symptom | Planned diagnosis | Planned user action | Not a support claim |
| --- | --- | --- | --- |
| Missing Rust/cargo/rustc or unsupported OS | Install/build exits with missing-prerequisite/OS-unsupported diagnostic (CPAN Testers NA semantics where applicable). | Install required toolchain or use a supported target; report target details. | Does not mean runtime support exists on that target. |
| Native artifact unavailable/incompatible | Structured incompatible-library/ABI mismatch error; no fallback engine loaded. | Reinstall matching distribution build; verify engine/ABI versions; do not copy random system libs. | Does not authorize loading unreviewed binaries. |
| 32-bit IV / unusual numeric build | May be Tier 3/unverified. Exact numeric mapping still follows exact-text rules where supported. | Use tested 64-bit IV build for supported profile; treat 32-bit as unverified unless evidence exists. | Not a supported-profile claim. |
| UTF8/wide-character input error | Invalid-argument before Rust call when downgraded copy cannot represent octets. | Pass octets/raw bytes or explicitly encode before calling; use raw filehandles. | Not a data-repair guarantee. |
| Missing fixture/provenance mismatch in tests/examples | Fail closed; do not report pass. | Re-pin fixtures/provenance; record revisions and environment. | Not a passing conformance result. |

## 7. Upgrade, Rollback, and Version Distinctions (Planned POD)
- **Upgrade guidance (proposed)**:
    - Upgrade only to a distribution whose engine tag, ABI, contract bundle, and Perl-distribution version are documented as compatible.
    - Read release notes/POD changelog for supported-matrix changes, ABI bumps, contract-profile changes, and deprecations.
    - Re-run installed-package smoke/conformance checks appropriate to the claimed profile before relying on a new release.
- **Rollback guidance (proposed)**:
    - Keep the previously installed known-good distribution and its pinned engine/ABI identity recorded.
    - Roll back by reinstalling the prior exact distribution version/artifact set; verify with installed-package checks and record the rollback in operational evidence.
    - A rollback is complete only when the installed package, native artifact, and compatibility matrix are again consistent; do not mix new Perl wrapper files with old native artifacts.
- **Version distinctions to make explicit in POD**:
    - Perl distribution version != engine/core version != ABI version != contract/schema version != CPAN/MetaCPAN availability state.
    - `core-v*` source tag/release is not the same as a CPAN release. CPAN/PAUSE upload is human-controlled and separately evidenced.

## 8. Examples and Testing
- **Installed Package Examples**: Examples will be designed to run against the installed Perl package and actual binding, including valid input, one-byte tampering, unsupported core/contract, structured errors, and safe resource cleanup. Keep examples **proposed/unverified** until future implementation is tested; do not invent working commands or checksums.
- **Scenario-based Examples**:
    - **Valid**: Successful read/verify of compliant headers.
    - **Tampered**: Detecting single-byte mutations.
    - **Unsupported**: Behavior when encountering unsupported core/contract/profile.
- **Native Checks**:
    - **POD Syntax**: Use `Pod::Checker` and `Test::Pod` to ensure documentation validity.
    - **Example Execution**: Use `Test::More` or `Test2` to verify that examples are executable and correct.
- **Fail-Closed Accounting**: Primary pass/fail, example assertions and count/provenance/receipt accounting must remain Perl-native. Require the exact expected counts of executed vectors and assertions, verify vector outcomes, and check pinned fixture identity/provenance hashes before use. Fail on zero executed vectors or assertions, missing or skipped required suites/assertions, missing fixtures or provenance mismatches. Record fixture revisions, validator versions and environment limitations. Foreign/reference differentials must be separately labelled supplemental jobs, never primary acceptance oracles or prerequisites for Perl-native acceptance.
- **Fixtures**: Examples will use the pinned conformance vectors from the `FAIR-bioHeaders-Specification` repository.

## 9. Distribution, Rendering, and Registry Handoff
- **MetaCPAN/CPAN**: Coordinate POD structure for optimal MetaCPAN rendering and installed `perldoc` availability. CPAN is the primary package publication destination for Tools-Perl; MetaCPAN is a discovery/rendering surface.
- **PAUSE/upload**: PAUSE upload is human-controlled. No CPAN upload, indexing claim, or availability claim is made by this plan.
- **README**: Maintain a concise README that points to the detailed POD documentation.
- **Consistency**: Ensure documentation does not duplicate the normative specifications but refers to them for schema details.
- **Current support statement**: Document current support from one reviewed capability source/matrix only after evidence exists; until then label targets proposed/unverified.

## 10. Support Ownership, Documentation Source/Versioning, and Candidate-Release Handoff
- **Documentation source of truth**: This `docs/PLANNING_DOCS.md` is the planning artifact for issue #3. Implemented POD source files, README, and release notes become authoritative for a release only when they exist in a reviewed versioned commit/tag and match the executed acceptance evidence.
- **Versioning**: Every support/compatibility claim in POD must name the applicable Perl distribution version, pinned engine/core version or tag, ABI version, contract/profile versions, and date/commit of evidence. Documentation updates that change support claims require review and evidence refresh.
- **Maintenance responsibility**: Repository maintainers own planning-document accuracy until implementation lands; after implementation, module/POD maintainers named in the distribution metadata/POD own ongoing doc updates. No individual consenting owner is invented here; owner assignment is a release-handoff item to be recorded explicitly.
- **Candidate-release handoff (before POD claimed complete / before CPAN release)**:
    - [ ] POD coverage maps to implemented public API and required sections in Section 2.
    - [ ] Proposed matrix cells are updated to supported/unverified/unsupported with dated evidence or removed from support claims.
    - [ ] Installation, native discovery, troubleshooting, upgrade, and rollback text validated against actual installer/runtime behavior.
    - [ ] Examples executed against installed package and actual binding; commands/output/checksums recorded from real runs.
    - [ ] Perl-native POD/link/coverage/example checks pass with fail-closed accounting; fixture/provenance pins recorded.
    - [ ] README/MetaCPAN/perldoc rendering checked; no normative duplication.
    - [ ] Version/compatibility distinctions and registry/publication state are accurate (no CPAN availability claim before actual upload/index/install evidence).
    - [ ] Human PAUSE upload/release decision recorded separately with exact artifact identities and rollback owner.

## 11. Evidence and Handoff
Completion of this plan provides the basis for implementation follow-up (#1/#2) and future CPAN release planning (#4), but does not itself claim runtime support or CPAN availability.

- [ ] POD coverage mapped to API and required user-facing sections.
- [ ] Technical boundary for Rust wrapper defined.
- [ ] Native acceptance and fail-closed accounting strategy specified.
- [ ] Proposed Perl/OS/CPU/libc/thread/integer-width/core/ABI/contracts documentation matrix recorded as planning, with evidence requirements.
- [ ] Installation/native discovery troubleshooting and upgrade/rollback guidance planned.
- [ ] Support ownership, documentation source/versioning, and candidate-release handoff recorded.

## 12. Original acceptance criteria verification (#3)

| #3 criterion | Plan coverage | Status |
|---|---|---|
| 1. Specify POD coverage for NAME, SYNOPSIS, installation, supported Perl/platform/core/ABI/contracts, API arguments/return values, diagnostics/exceptions, limits, examples, troubleshooting, upgrade/rollback, licensing and support ownership. | §2, §3, §4, §5, §6, §7, §10 | **Satisfied by plan** (all required POD sections named; support/ownership/versioned handoff explicit). |
| 2. Document the thin-wrapper boundary: all FH parsing, selection, validation and checksums run in Rust. Describe exact-byte versus decoded-text inputs, explicit lengths, embedded NULs, UTF8-flagged values, numeric/undef/boolean representation and lifetime/release rules. | §4, §5 | **Satisfied by plan** (preserves accepted Perl #1 mapping). |
| 3. Describe structured invalid/unsupported/limit/internal outcomes and separate schema/integrity/parent/model/biology results; unknown or unexecuted checks are not successful checks. | §5, §8 | **Satisfied by plan**. |
| 4. Define examples through the installed Perl package and actual binding, including valid input, one-byte tampering, unsupported core/contract, structured errors and safe resource cleanup. Keep examples proposed until future implementation is tested; do not invent working commands or checksums. | §8 | **Satisfied by plan** (PROPOSED/unverified). |
| 5. Plan Perl-native POD syntax/link/coverage and executable-example checks using maintained Perl tooling such as Pod::Checker/Test::Pod and Test::More/Test2. Primary pass/fail, example assertions and count/provenance/receipt accounting must remain Perl-native. | §8 | **Satisfied by plan** (fail-closed zero/missing/skipped/provenance guards preserved). |
| 6. Coordinate README/MetaCPAN rendering and CPAN-installed perldoc availability without duplicating normative specifications; document current support from one reviewed capability source. | §9, §3 | **Satisfied by plan**. |
| 7. Record source/versioned examples and acceptance evidence required before POD is claimed complete and before CPAN release. This issue is documentation planning only; no module scaffold, generated docs or implementation is created now. | §10, §11 | **Satisfied by plan**. |
| 8. Keep foreign/reference differential checks in separately labelled supplemental jobs, never as the primary POD/example oracle or a prerequisite for Perl-native acceptance. Rust binding calls and ordinary build infrastructure remain allowed. | §8, §1 | **Satisfied by plan**. |

## 13. Boundaries / non-claims

- No module scaffold, binding implementation, workflow, package artifact, CPAN upload, or publication performed.
- No supported platform/target claimed without dated installed-package evidence; matrix cells are proposed/unverified unless explicitly evidenced.
- No owner consent invented; maintenance/release owner assignment is recorded as handoff item.
- No executed examples or fabricated checksums/commands.
