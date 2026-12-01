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

- **Target boundary (mandatory target constraint, not yet implemented):** FH parsing, selection, validation, and checksums must run in Rust; Perl must remain a thin wrapper over the actual binding. Do not document a Rust/C ABI boundary or Rust-backed client as existing until the implementation and evidence exist.
- **Data handling to document once implemented (carry accepted Perl #1 mapping):**
  - Exact bytes versus decoded UTF-8 strings; explicit lengths and embedded NUL handling; UTF8-flagged/octet handling as accepted.
  - Numeric representation: exact-text `Math::BigInt` fallback without NV coercion; exact decimal mode as accepted; do not silently coerce large integers through NV.
  - `undef`/null and boolean representation, including boolean differences below Perl 5.36, per accepted mapping.
  - Lifetime/release rules: result release before croak; exactly-once `DESTROY`/`CLONE_SKIP` behavior for any foreign-allocated memory/handles.
  - Record the accepted FFI::Platypus/C-ABI version requirements when implementation lands; link precisely to Perl #1 accepted design comments/rules rather than generic placeholders.

## 3. Error Handling and Outcomes (planned)

Documentation must separate verification verdicts from call failures and unchecked work, per accepted Perl #1 design:

- **Result values (verification verdicts):** invalid/unsupported/limit outcomes are returned as structured result values, not conflated with successful validation.
- **Structured exceptions (call failures):** IO/cancellation/incompatible-library/internal call failures raise structured exceptions as implemented; document the exact exception classes/fields.
- **Separated layers:** schema, integrity, parent, model, and biology results must be reported separately; a successful call does not imply every layer passed.
- **NOT_RUN/unchecked:** unknown or unexecuted checks are never reported as successful checks. Unsupported JSON-LD/microdata or other unsupported layers must be explicit NOT_RUN/unsupported, not pass.
- **Resource safety:** any result/handle release rules before croak must be documented and tested.

## 4. Examples and Testing (planned, after implementation)

- **Installed-package examples:** run against installed Perl package and actual binding; no fabricated commands/checksums.
- **Scenario coverage:** valid, one-byte tampering, unsupported core/contract, structured errors/verdicts, NOT_RUN/unchecked layers, and safe resource cleanup.
- **Native checks (fail-closed):**
  - POD syntax/link/coverage: `Pod::Checker`, `Test::Pod`, coverage tooling as adopted.
  - Executable examples: `Test::More`/`Test2` or equivalent Perl-native tests.
  - Primary pass/fail, assertions, count/provenance/receipt accounting remain Perl-native. Perl must enforce fixture identity/provenance pins and expected assertion/test counts.
  - Zero/missing/skipped required suites, missing fixtures, or no executed assertions are failures, not passes.
  - Reference/foreign differentials are supplementary only, separately labeled, and never primary acceptance oracles.
- **Fixtures:** use pinned conformance vectors/fixtures from `FAIR-bioHeaders-Specification` with recorded provenance.

## 5. Distribution and Rendering (planned)

- **MetaCPAN:** structure POD for MetaCPAN rendering once distribution exists.
- **README:** concise README pointing to detailed POD; do not duplicate normative specifications.
- **CPAN:** perldoc/install behavior documented only after actual CPAN/package evidence exists.

## 6. Evidence and Handoff

This plan provides prerequisite documentation planning for [#4](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/4) (CPAN release planning) but is not implementation or release evidence.

- [ ] Implementation prerequisite (#1/#2) landed with evidence and actual module/API surface.
- [ ] POD coverage mapped to public API.
- [ ] Technical boundary documented as implemented (not assumed), including accepted Perl #1 value/ownership mapping and FFI/ABI requirements.
- [ ] Result/exception/NOT_RUN mapping documented per §3, with separated layers.
- [ ] Native Perl POD/example checks pass in required environment with fail-closed fixture/count/provenance guards.
- [ ] Installed-package examples and provenance recorded.

## 7. #3 Criterion-to-section checklist

| #3 acceptance criterion | Plan section | Planned evidence / artifact |
| --- | --- | --- |
| POD coverage for NAME/SYNOPSIS/installation/supported Perl/platform/core/ABI/contracts/API/diagnostics/limits/examples/troubleshooting/upgrade/rollback/licensing/support ownership. | §1, §2, §6 | POD sections mapped to public API once modules exist. |
| Thin-wrapper boundary; exact-byte vs decoded-text, lengths, embedded NULs, UTF8-flagged values, numeric/undef/boolean representation and lifetime/release rules. | §0, §2 | Accepted Perl #1 mapping referenced/implemented in docs; no assumed C ABI. |
| Structured invalid/unsupported/limit/internal outcomes and separate schema/integrity/parent/model/biology results; unknown/unexecuted checks not successful. | §3 | Result/exception/NOT_RUN mapping docs and tests. |
| Examples through installed Perl package and actual binding: valid, one-byte tampering, unsupported core/contract, structured errors, safe resource cleanup. | §4 | Installed-package examples with provenance; proposed until tested. |
| Perl-native POD syntax/link/coverage and executable-example checks; primary pass/fail, assertions and count/provenance/receipt accounting remain Perl-native. | §4 | Pod::Checker/Test::Pod/Test2 receipts, fail-closed guards. |
| Coordinate README/MetaCPAN rendering and CPAN-installed perldoc availability without duplicating normative specs; document current support from one reviewed capability source. | §5 | README/POD/MetaCPAN coordination once implementation exists. |
| Record source/versioned examples and acceptance evidence required before POD claimed complete and before CPAN release. No module scaffold/generated docs/implementation now. | §0, §6, §7 | Planning artifact only; evidence checklist. |

No runtime, CPAN, or support claims are made by completing this planning artifact.
