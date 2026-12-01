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
    - **Inputs**: Documentation will explicitly distinguish between raw octets (binary) and decoded UTF-8 strings.
    - **Strings**: Handling of embedded NULs, explicit length requirements, and Perl's internal UTF8 flags.
    - **Numerics, null and booleans**: Follow the accepted [Perl #1 mapping](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/1#issuecomment-7172957531): IV/UV when representable, otherwise Math::BigInt from exact text without NV coercion; decimals use NV by default and Math::BigFloat from exact text in exact mode; null maps to undef; booleans use !!1/!!0, which are native booleans only on Perl 5.36 and later.
    - **Lifetimes**: Explicit rules for the allocation and release of memory returned from the Rust core to avoid leaks.

## 4. Error Handling and Outcomes
Documentation must separate verification verdicts from call failures and unchecked work, per the accepted [Perl #1 design](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/1). A successful call, or a successful schema/call result, is never documented as broader validation: each layer stands on its own.

- **Result values (verification verdicts)**: `valid`, `invalid`, `unsupported` and `limit` are distinct structured result values, not conflated with successful validation. `unsupported` and `limit` are outcomes in their own right, not failures of the same kind as `invalid`.
- **Structured exceptions (call failures)**: IO, cancellation, incompatible-library and internal call failures raise structured exception objects per the accepted Perl #1 mapping; document their exact classes and fields. Abort, double panic, OOM and stack overflow are outside panic containment and are not promised to become recoverable Perl exceptions.
- **Separated layers**: schema, integrity, parent, model and biology results are reported separately. A successful call does not imply every layer passed, and a pass in one layer (for example a valid schema) must not be described as validation of the others.
- **NOT_RUN / unchecked**: unknown or unexecuted checks are never reported as successful checks. Unsupported JSON-LD/microdata or any other unsupported layer is an explicit `NOT_RUN`/`unsupported`, never a pass.
- **Resource safety**: any result/handle release rules before `croak` must be documented and tested.

## 5. Examples and Testing
- **Installed Package Examples**: Examples will be designed to run against the installed Perl package and actual binding.
- **Scenario-based Examples**:
    - **Valid**: Successful read/verify of compliant headers.
    - **Tampered**: Detecting single-byte mutations.
    - **Unsupported**: Behavior when encountering unsupported core versions.
- **Native Checks**:
    - **POD Syntax**: Use `Pod::Checker` and `Test::Pod` to ensure documentation validity.
    - **Example Execution**: Use `Test::More` or `Test2` to verify that examples are executable and correct.
- **Fail-Closed Accounting**: Perl-native checks must verify pinned fixture identities/provenance, exact expected vector and assertion counts, and execution receipts. Missing fixtures, zero required vectors, zero executed assertions, and missing or skipped required suites are failures. Primary pass/fail and example assertions remain Perl-native; foreign/reference differentials run only as separately labelled supplemental jobs and are never prerequisites for primary acceptance.
- **Fixtures**: Examples will use the pinned conformance vectors from the `FAIR-bioHeaders-Specification` repository.

## 6. Distribution and Rendering
- **MetaCPAN**: Coordinate POD structure for optimal and consistent rendering on MetaCPAN.
- **README**: Maintain a concise README that points to the detailed POD documentation.
- **Consistency**: Ensure documentation does not duplicate the normative specifications but refers to them for schema details.

## 7. Evidence and Handoff
Completion of this plan provides the basis for the CPAN release (#4).
- [ ] POD coverage mapped to API.
- [ ] Technical boundary for Rust wrapper defined.
- [ ] Native acceptance and fail-closed accounting strategy specified.
