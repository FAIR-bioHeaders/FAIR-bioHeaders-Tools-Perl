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
    - **Inputs**: Documentation will explicitly distinguish between raw octets (binary) and decoded UTF-8 strings, including explicit length requirements and Perl's internal UTF8 flags.
    - **Numerics**: Mapping of Rust numeric types to Perl scalars, including exact-number precision boundaries and lossless data mappings.
    - **Lifetimes**: Explicit rules for the allocation and release of memory returned from the Rust core to avoid leaks.

## 4. Error Handling and Outcomes
Documentation will specify a structured mapping of results, distinguishing between recoverable verdicts and non-recoverable exceptions:
- **Verdicts**: Positive/negative validation outcomes (e.g., "Valid", "Invalid") returned as values.
- **Exceptions**: Non-recoverable failures (e.g., OOM, internal Rust panic, memory exhaustion) that trigger `die`.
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
- **Fail-Closed Accounting**: CI must implement fail-closed guards: a test run is only successful if the exact count of expected vectors is processed and verified, and each fixture's identity/provenance is checked via hash before use. Any missing vector or provenance mismatch results in a failure.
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
