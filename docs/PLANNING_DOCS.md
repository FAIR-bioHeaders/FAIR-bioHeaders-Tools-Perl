# Perl Documentation Plan: FAIR BioHeaders Toolkit

**Status:** planning artifact for [FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl#3](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/3).
**Scope:** planning only. No source files, module scaffold, bindings, workflows, POD, artifacts, CPAN submissions, or releases are created by this plan.

## 0. Current repository state and prerequisites

As of this plan, the repository contains only `.github/FUNDING.yml`, `AGENTS.md`, and this planning document on the default branch `licensing-guidance-perl` (PR base is `licensing-guidance-perl`; the repo has no `main`). There is **no Perl implementation** (`lib/`, `.pm` modules, tests, `dist.ini`/`Makefile.PL`/`Build.PL`) in the tree yet.

This plan is therefore prerequisite-aware: it defines the POD/documentation work to be executed after the Perl client and its binding/runtime boundary are scaffolded and implemented. It does **not** assert that a Rust-backed Perl client, C ABI, or specific module layout already exists. Architecture statements below are target constraints to be confirmed by implementation issues [#1](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/1) and [#2](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/2) before being documented as implemented behavior.

## 1. Documentation Scope and POD Coverage (planned)

When modules exist, all public modules should follow standard CPAN POD structure.

- **Required sections**:
  - `NAME`: module name and one-line description.
  - `SYNOPSIS`: executable examples of common use cases (tested before claimed).
  - `DESCRIPTION`: module purpose and the actual implemented architecture/binding boundary (only as evidenced).
  - `INSTALLATION`: Perl version/platform prerequisites, build/runtime dependencies, and source/install paths as actually supported.
  - `API REFERENCE`: every public method/function, with arguments (types, required/optional), return values (scalar/array/hash/ref), diagnostics/exceptions (`die`/croak/structured return as actually implemented), and side effects/resource cleanup.
  - `LIMITS`: supported FH types/contracts/serializations and explicit unsupported forms.
  - `LICENSE`: MPL-2.0 for new project-owned code and historical provenance notes per `AGENTS.md`/`LICENSE` once present.
- **Coverage control:** map POD sections to public API symbols; no undocumented public method once implementation lands.

## 2. Technical Boundary (target, to be confirmed by implementation)

- **Target boundary:** FH parsing, selection, validation, and checksums are intended to follow the FAIR-bioHeaders Rust-core/wrapper direction where adopted; Perl should remain a thin wrapper over the actual binding. Do not document a Rust/C ABI boundary as existing until the implementation and evidence exist.
- **Data handling to document once implemented:**
  - Exact bytes versus decoded UTF-8 strings.
  - Explicit lengths and embedded NUL handling.
  - UTF8-flagged values and encoding behavior.
  - Numeric/undef/boolean representation and precision/round-trip limits.
  - Lifetime/release rules for any foreign-allocated memory/handles.

## 3. Error Handling and Outcomes (planned)

Documentation must specify how the actual implementation reports:
- **Integrity errors:** checksum mismatches/tampering.
- **Schema/contract errors:** JSON Schema/contract violations.
- **Parent/model/biology results:** where applicable; separate from header schema/integrity checks.
- **Unsupported/limit/internal outcomes:** explicit, not silent success.
- **Unknown or unexecuted checks:** never reported as successful checks.

## 4. Examples and Testing (planned, after implementation)

- **Installed-package examples:** run against installed Perl package and actual binding; no fabricated commands/checksums.
- **Scenario coverage:** valid, one-byte tampering, unsupported core/contract, structured errors, and safe resource cleanup.
- **Native checks:**
  - POD syntax/link/coverage: `Pod::Checker`, `Test::Pod`, coverage tooling as adopted.
  - Executable examples: `Test::More`/`Test2` or equivalent Perl-native tests.
  - Primary pass/fail, assertions, count/provenance/receipt accounting remain Perl-native; foreign/Rust-only drivers are supplemental only if separately labeled.
- **Fixtures:** use pinned conformance vectors/fixtures from `FAIR-bioHeaders-Specification` with recorded provenance.

## 5. Distribution and Rendering (planned)

- **MetaCPAN:** structure POD for MetaCPAN rendering once distribution exists.
- **README:** concise README pointing to detailed POD; do not duplicate normative specifications.
- **CPAN:** perldoc/install behavior documented only after actual CPAN/package evidence exists.

## 6. Evidence and Handoff

This plan provides prerequisite documentation planning for [#4](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/4) (CPAN release planning) but is not implementation or release evidence.

- [ ] Implementation prerequisite (#1/#2) landed with evidence and actual module/API surface.
- [ ] POD coverage mapped to public API.
- [ ] Technical boundary documented as implemented (not assumed).
- [ ] Native Perl POD/example checks pass in required environment.
- [ ] Installed-package examples and provenance recorded.

No runtime, CPAN, or support claims are made by completing this planning artifact.
