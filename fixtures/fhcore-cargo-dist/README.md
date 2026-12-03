# FHCore Cargo dist fixture (disposable)

**Disposable packaging qualification fixture.** Not a production module, not a
CPAN namespace claim, not G1 completion, not a release.

This fixture exercises the proposed `FFI::Build::File::Cargo` source-build/install
mechanism for the FAIR-bioHeaders C ABI (`libfhcore`) as a bounded qualification.
It is materialized and run by `scripts/ffi_cargo_dist_qualification.pl`.

The actual Rust source and vendored dependency inputs are staged at qualification
time from an explicit pinned Tools commit; they are not committed as vendored blobs
in this repository.
