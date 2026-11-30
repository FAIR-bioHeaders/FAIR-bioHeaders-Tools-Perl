# Perl Documentation Plan: FAIR BioHeaders Toolkit

This document outlines the plan for the POD (Plain Old Documentation) and API examples for the Rust-backed Perl client.

## 1. Documentation Scope and POD Coverage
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

## 2. Technical Boundary: The Rust Wrapper
- **Rust Ownership**: All FH parsing, validation, and checksum logic reside in the Rust core. Perl is a thin wrapper using the C ABI.
- **Data Handling**:
    - **Inputs**: Distinction between raw bytes (binary) and decoded UTF-8 strings.
    - **Strings**: Handling of embedded NULs and explicit length requirements.
    - **Numerics**: Mapping of Rust numeric types to Perl scalars.
    - **Lifetimes**: Documentation of when Rust-allocated memory is freed.

## 3. Error Handling and Outcomes
Documentation will specify how the wrapper handles different result categories:
- **Integrity Errors**: Checksum mismatches.
- **Schema Errors**: Violation of the JSON Schema contracts.
- **Parent/Model Errors**: Issues with parent links or model-specific constraints.
- **Unsupported Forms**: Explicitly documenting which serializations are not yet supported.

## 4. Examples and Testing
- **Installed Package Examples**: Examples will be designed to run against the installed Perl package and actual binding.
- **Scenario-based Examples**:
    - **Valid**: Successful read/verify of compliant headers.
    - **Tampered**: Detecting single-byte mutations.
    - **Unsupported**: Behavior when encountering unsupported core versions.
- **Native Checks**:
    - **POD Syntax**: Use `Pod::Checker` and `Test::Pod` to ensure documentation validity.
    - **Example Execution**: Use `Test::More` or `Test2` to verify that examples are executable and correct.
- **Fixtures**: Examples will use the pinned conformance vectors from the `FAIR-bioHeaders-Specification` repository.

## 5. Distribution and Rendering
- **MetaCPAN**: Coordinate POD structure for optimal rendering on MetaCPAN.
- **README**: Maintain a concise README that points to the detailed POD documentation.
- **Consistency**: Ensure documentation does not duplicate the normative specifications but refers to them for schema details.

## 6. Evidence and Handoff
Completion of this plan provides the basis for the CPAN release (#4).
- [ ] POD coverage mapped to API.
- [ ] Technical boundary for Rust wrapper defined.
