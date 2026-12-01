# Perl Documentation Plan: FAIR BioHeaders Toolkit

This document outlines the plan for the POD (Plain Old Documentation) and API examples for the Rust-backed Perl client.

## 1. Implementation Premise and Prerequisites
**Important**: This is a planning document for a client that is not yet implemented. The existence of this plan is a prerequisite for development, but the plan itself is unblocked by the following prerequisites:
- **Prerequisite #1**: Implementation of the Rust-backed Perl wrapper.
- **Prerequisite #2**: Finalization of the Perl packaging and distribution strategy.
This plan describes the documentation layer that will be applied once the implementation is available. This PR targets the default branch `licensing-guidance-perl`.

## 2. Documentation Scope and POD Coverage
All modules will follow standard CPAN POD structure.
- **Required Sections**:
    - `NAME`: Module name and a one-line description.
    - `SYNOPSIS`: Clear, executable examples of the most common use cases.
    - `DESCRIPTION`: Detailed explanation of the module's purpose and the Rust-backed architecture.
    - `INSTALLATION`: Requirements for the Rust toolchain and CPAN installation.
    - `API REFERENCE`: Detailed documentation of every public method/function.
        - Arguments (types, required/optional).
        - Return values (scalar, array, hash).
        - Diagnostics (how errors are reported, e.g., `die` vs returning `undef`).
    - `LIMITS`: Documentation of resource limits and supported FH types.
    - `LICENSE`: Explicit reference to the MPL-2.0 license and historical provenance.

## 3. Technical Boundary: The Rust Wrapper
- **Rust Ownership**: All FH parsing, validation, and checksum logic reside in the Rust core. Perl is a thin wrapper using the C ABI.
- **Data Handling**:
    - **Inputs and output text**: Carry the accepted [Perl #1 mapping](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/1#issuecomment-7172957531) into POD: downgrade a copy without transcoding, reject wide characters, pass explicit pointer-plus-octet lengths, preserve embedded NULs and use raw filehandle input. Document decoded output text separately.
    - **Values**: Document native IV/UV bounds, lossless `Math::BigInt` construction from exact text without NV coercion, default NV decimals and `exact => 1` mapping to `Math::BigFloat`, null as `undef`, and `!!1`/`!!0` boolean behavior before and from Perl 5.36.
    - **Lifetimes**: Document caller-owned versus Rust-owned data, Rust-provided release functions, result release before return or croak, exactly-once `DESTROY` cleanup, borrowed lifetimes and interpreter/thread boundaries, including `CLONE_SKIP`. Never free Rust allocations with Perl/libc allocators.

## 4. Error Handling and Outcomes
Documentation will specify the accepted [Perl #1 result/exception mapping](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/1#issuecomment-7172957531):
- **Verdicts**: valid, invalid, unsupported and limit are structured returned values; unsupported or unexecuted checks are not passes.
- **Exceptions**: Invalid-argument, IO, cancelled, incompatible-library and contained internal failures croak with structured exception objects carrying `code`, `fh_rc` and `message`. Contained Rust panics become internal errors; abort, double panic, OOM and stack overflow are outside containment and are not promised to produce catchable Perl exceptions.
- **NOT_RUN**: Explicitly documenting cases where a check is skipped (e.g., due to a missing parent).
- **Validation Layers**: Documentation will cover all five validation layers (integrity, schema, parent, model, biology).
- **Categories**:
    - **Integrity Errors**: Checksum mismatches.
    - **Schema Errors**: Violation of the JSON Schema contracts.
    - **Parent/Model Errors**: Issues with parent links or model-specific constraints.

## 5. Examples and Testing
- **Installed Package Examples**: Examples will be designed to run against the installed Perl package and actual binding.
- **Scenario-based Examples**:
    - **Valid**: Successful read/verify of compliant headers.
    - **Tampered**: Detecting single-byte mutations.
    - **Unsupported**: Behavior when encountering unsupported core versions.
- **Native Checks**:
    - **POD Syntax**: Use `Pod::Checker` and `Test::Pod` to ensure documentation validity.
    - **Example Execution**: Use `Test::More` or `Test2` to verify that examples are executable and correct.
- **Fail-Closed Accounting**: Primary pass/fail, example assertions and count/provenance/receipt accounting must remain Perl-native. Require the exact expected counts of executed vectors and assertions, verify vector outcomes, and check pinned fixture identity/provenance hashes before use. Fail on zero executed vectors or assertions, missing or skipped required suites/assertions, missing fixtures or provenance mismatches. Record fixture revisions, validator versions and environment limitations. Foreign/reference differentials must be separately labelled supplemental jobs, never primary acceptance oracles or prerequisites for Perl-native acceptance.
- **Fixtures**: Examples will use the pinned conformance vectors from the `FAIR-bioHeaders-Specification` repository.

## 6. Distribution and Rendering
- **MetaCPAN**: Coordinate POD structure for optimal rendering on MetaCPAN.
- **README**: Maintain a concise README that points to the detailed POD documentation.
- **Consistency**: Ensure documentation does not duplicate the normative specifications but refers to them for schema details.

## 7. Evidence and Handooff
Completion of this plan provides the basis for the CPAN release (#4).
- [ ] POD coverage mapped to API.
- [ ] Technical boundary for Rust wrapper defined.
- [ ] Native acceptance and fail-closed accounting strategy specified.
