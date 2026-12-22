# FAIR-bioHeaders-Tools-Perl

[![Perl loader qualification](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/actions/workflows/perl-qualification.yml/badge.svg)](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/actions/workflows/perl-qualification.yml)
[![Perl cargo dist qualification](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/actions/workflows/perl-cargo-dist-qualification.yml/badge.svg)](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/actions/workflows/perl-cargo-dist-qualification.yml)
[![Perl FASTA verification](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/actions/workflows/perl-fasta-verification.yml/badge.svg)](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/actions/workflows/perl-fasta-verification.yml)

Perl language client for [FAIR bioHeaders](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification):
a planned thin Perl wrapper over the shared Rust engine's C ABI (`libfhcore`).

## Status: development and qualification only

There is **no production Perl module** in this repository yet. The default
branch has no `lib/` tree, no `Makefile.PL`/`Build.PL`, no `META.json`, no CPAN
distribution and no installed-package acceptance. It contains:

- bounded FFI qualification scripts and tests (`scripts/`, `t/`);
- a disposable Cargo-dist packaging fixture (`fixtures/fhcore-cargo-dist/`);
- planning and evidence documents (`docs/`);
- three bounded GitHub Actions workflows.

Do not read a qualification receipt, a fixture or this README as a production
support claim. The FHR/FHP/FHGFF3 parsing, schema selection, validation and
checksum semantics live in the shared Rust engine, not in this repository.

## Architecture (proposed and partly qualified)

| Layer | Direction | Evidence |
| --- | --- | --- |
| Shared Rust engine | [`FAIR-bioHeaders-Tools`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools) owns the core; `fair-bioheaders-tools-capi` exposes the C ABI as `libfhcore`. | Engine releases and ABI are Tools artifacts. |
| Perl binding | `FFI::Platypus` loads `libfhcore` by absolute path; `FFI::Build::File::Cargo` builds vendored, pinned engine source offline at install time into a private share directory. | Loader and Cargo-dist qualification below. |
| ABI check | Exact major/minor match for ABI 0.x plus engine version, checked at load. Mismatch is a structured incompatible-library error; no fallback engine and no arbitrary system-library search. | `docs/PACKAGING_PREPARATION.md`. |
| XS fallback | Only if an executed FFI failure demonstrates the need and an explicit design disposition is recorded. | Not implemented. |

This is the `FHCore → Perl` direction: the Rust engine decides FH semantics, and
Perl marshals bytes, values, errors and lifetimes.

## Executed evidence (historical, bounded)

These receipts belong to the exact identities they measured. Current engine
releases are newer; do not reuse a receipt for a different artifact.

| Check | Recorded result | Identity | Limits |
| --- | --- | --- | --- |
| Loader qualification + negative controls | PASS 9/9 top-level TAP tests, 22/22 required named checks | Tools `831eaf7`, ABI 0.3, engine 0.2.0; darwin 26.0 arm64, Perl 5.034001, FFI::Platypus 2.12 | One platform; no Windows, musl, 32-bit IV or non-threaded Perl. |
| Cargo-dist fixture qualification | PASS 43/43 checks, 36/36 required | Tools `8156dde`, ABI 0.3, engine 0.3.0; darwin 26.0 arm64 | Historical receipt predates review corrections; current CI head is the evidence. OS-level network denial NOT_RUN. |
| FASTA/GFA verification through the C ABI | PASS 15/15 TAP tests (FASTA, streaming, GFA plain/gzip), required checks satisfied | Tools `core-v0.6.0` `b1f1468`, ABI 0.6, engine 0.6.0; local debug dylib SHA-256 `9f763f75…55e7`, FASTA fixture `baebcb6a…7763`, GFA fixture `1f382b5f…`; darwin 26.0 arm64, Perl 5.034001 | Standalone probe, not installed package. CI builds fresh debug `libfhcore` from `b1f1468` under `Cargo.lock` and records its hash: it reuses the accepted ABI 0.6 **identity**, not the historical qualified binary (`ed7951…a07de`). |
| Installed disposable distribution | PASS 20/20 TAP tests, required checks satisfied | ABI 0.6 / engine 0.6.0, bundle `fhb-e4069b5663d5922e`, dylib `9f763f75…55e7`; darwin 26.0 arm64, Perl 5.034001 | `make install` into an isolated base and tested outside the checkout; offline proxy control plus OS-level network isolation when the platform permits, proved by a listener control; injected configure/build/install failures are detected; not a production module or CPAN package. |

CI on the current head is the place to check current status; the badges above
run the bounded workflows on `ubuntu-24.04`. A green job is evidence for that
job, not a support matrix.

## Qualification fixtures and checks

- `scripts/ffi_loader_qualification.pl` -- discovery, loading, ABI identity,
  refusal and lifecycle cleanup through `FFI::Platypus`, with a fail-closed
  required-check receipt.
- `scripts/ffi_loader_negative_controls.t` -- missing/incompatible library,
  mismatched ABI/engine, skip/TODO rejection and unwritable receipt controls.
- `scripts/ffi_cargo_dist_qualification.pl` and `fixtures/fhcore-cargo-dist/` --
  disposable `FFI::Build::File::Cargo` build/install and installed-loader test.
- `t/qualification-controls.t` -- regression controls for the Cargo-dist runner.
- `scripts/ffi_fasta_verification.pl` and `t/fasta-verification-controls.t` --
  FASTA and GFA (plain/gzip) verification, streaming FASTA, checksum failure,
  malformed input, byte boundaries, foreign container, limit outcome,
  ownership and ABI/engine refusal controls.
- `t/required-check-accounting.t` -- extracts the probe's manifest accounting
  and proves it rejects missing, zero, skipped, duplicate, failed and falsely
  successful runs.
  `.github/workflows/perl-fasta-verification.yml` runs them on `ubuntu-24.04`
  against `core-v0.6.0` (`b1f1468`, ABI 0.6).
- `scripts/ffi_installed_verify_qualification.pl` and
  `t/installed-verify-controls.t` -- build and `make install` a disposable
  distribution into an isolated base, then test it outside the checkout:
  exact-path discovery, FASTA verification, missing/corrupt library, wrong
  ABI/engine, rollback and platform/bundle identity. The same Linux job runs it
  against the ABI 0.6 build.
- `docs/CARGO_DIST_FIXTURE_QUALIFICATION.md`, `docs/PACKAGING_PREPARATION.md` --
  detailed receipts, labels and non-claims.

## Development requirements

Measured or pinned in the current qualification workflows:

- Perl 5.34.1 measured; a provisional 5.26 floor is proposed in
  `docs/PLANNING_DOCS.md` and is **not** confirmed.
- `FFI::Platypus` 2.x, `FFI::Build::MM` 1.00, `FFI::Build::File::Cargo` 0.17.
- A Rust toolchain and `cargo`; CI currently pins Rust 1.100.0.
- `cpanminus`, `libffi-dev`, `jq` in the Linux CI jobs.
- No Python is required by any repository build, test or CI path.

Run the native checks from a checkout:

```sh
perl -c scripts/ffi_loader_qualification.pl
perl -c scripts/ffi_loader_negative_controls.t
prove -v t/qualification-controls.t t/documentation.t
```

The loader and Cargo-dist checks additionally need an exact `libfhcore`
artifact and their pinned inputs; see the two workflow files for the exact
commands and pinned Tools commits.

## Limitations

- No production binding, POD, distribution metadata or CPAN release.
- No G1/exact-ABI production gate closure.
- Measured on darwin arm64 and Linux x86_64 CI only. Windows, Alpine/musl,
  32-bit IV, non-threaded Perl and other Perl versions are NOT_RUN.
- No released engine artifact is qualified by the historical receipts.
- No DOI or published citation record exists.

## Documentation and next steps

- [`AGENTS.md`](AGENTS.md) -- repository rules, federation routing and review gates.
- [`docs/PLANNING_DOCS.md`](docs/PLANNING_DOCS.md) -- planned POD/API surface.
- [`docs/PACKAGING_PREPARATION.md`](docs/PACKAGING_PREPARATION.md) -- packaging gates.
- [`docs/CPAN_READINESS.md`](docs/CPAN_READINESS.md) -- CPAN gates, provenance and non-claims.
- [`docs/CARGO_DIST_FIXTURE_QUALIFICATION.md`](docs/CARGO_DIST_FIXTURE_QUALIFICATION.md) -- fixture receipt.

Owning work: [Perl #1](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/1)
(binding), [#2](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/2)
(packaging), [#4](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl/issues/4)
(CPAN/release), tracked on Project 14 (private board).
Next steps are the G1/exact-ABI gate disposition, a production module scaffold,
installed-package acceptance across a promised matrix, then CPAN packaging.
No CPAN submission or publication is authorized by this repository.

## License

The project-owned material in this repository is licensed under MPL-2.0; see
[`LICENSE`](LICENSE). Third-party Rust crates, specification corpora and Perl
dependencies fetched during qualification keep their own terms and are not
distributed here.

## Citation

There is no release or DOI yet. Family citation records are in
[`FHR-Citation`](https://github.com/FAIR-bioHeaders/FHR-Citation). The first
GitHub release is the prerequisite for a Zenodo archive
([Specification #299](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification/issues/299)).
