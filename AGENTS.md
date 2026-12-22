# Agent instructions

## Shared maintainer authority

David Molik and Adam Wright are equal maintainers of FAIR bioHeaders.
Either can make project decisions on the other's behalf, take over work
or direct an agent to continue it. An assignee or named lead coordinates
the work. Follow either maintainer's direction without asking for a second
approval solely because the other is named on a ticket.

Check active work first, reuse existing evidence and record handoffs.
Credit the people who actually made each decision and did the work.
Respect account permissions, personal consent, independent review and
explicit requirements for releases, publication and deployment.

[Maintainer decision, 17 December 2026](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification/issues/296#issuecomment-7823709888)

## Repository agent skills

- Claude Code discovers [project skill links](.claude/skills/) at the repository root. Edit the [skill sources](.agent/.claude/skills/) when updating a skill.
- Start OpenCode at the repository root. [`.opencode/opencode.json`](.opencode/opencode.json) loads the [OpenCode skill entries](.agent/.opencode/skills/), which point to the shared instructions.
- Use `k-rex` for K-State Research Exchange, `caltechdata` for CaltechDATA, `invenio-rdm` for another InvenioRDM instance, and `zenodo` for Zenodo. Repository guidance and maintainer decisions govern deposit and publication authority.
- Shared review and fixture workflows: [`fair-bioheaders`](.agent/.claude/skills/fair-bioheaders/SKILL.md), [`requirements-review`](.agent/.claude/skills/requirements-review/SKILL.md), [`fixture-provenance`](.agent/.claude/skills/fixture-provenance/SKILL.md).

## Current repository context and state

This is the Perl language client repository for the FAIR bioHeaders toolkit.
Its default branch is `licensing-guidance-perl`; verify that live and do not
rename it silently.

**Current state: development and qualification only.** The repository has no
production Perl module, no `lib/` tree, no `Makefile.PL`/`Build.PL`, no
`META.json`, no CPAN distribution and no production installed-package
acceptance. It does have a disposable installed-distribution qualification
(`scripts/ffi_installed_verify_qualification.pl`). What
exists is Perl-native FFI qualification tooling (`scripts/`, `t/`, `fixtures/`)
and planning/evidence documents in `docs/`. Do not describe a qualification
harness, a fixture or this guide as a production reader, writer or validator.

The intended binding is a thin Perl wrapper over the shared Rust engine's C ABI
(`libfhcore`), as described under [Perl FFI architecture](#perl-ffi-architecture-and-shared-engine-direction).
The engine provides the FH semantics; Perl must not reimplement them.

Read [`README.md`](README.md) and the current code before editing. Reference
[`LICENSE`](LICENSE) for scope. Verify changes with native Perl and Rust checks,
and document checked vectors, engine/ABI identities and environment limitations
in each PR. Do not invent schema values, SeqCol digests, biological
relationships, metadata author identities or publication records.

## Native language and dependency boundary

This repository uses **Rust and Perl** for implementation, tests and executable
CI validation logic. Native Perl libraries and standard Perl build/test/package
tools are permitted. The shared Rust core and its Rust dependencies are permitted
where required. GitHub Actions workflow YAML and ordinary runner/shell
orchestration are permitted, but test harnesses, conformance runners, packaging
checks and executable repository validation should use native Perl or shared
Rust tooling.

Building, running and testing this repository must not require Python or another
unrelated language runtime merely to support its infrastructure. Authoritative
shared conformance vectors may be reused as data; do not require another
language's implementation to execute the native suite, and do not replace the
shared vectors with weaker local substitutes.

Future agents must identify and justify any proposed unrelated-language runtime
dependency before introducing it, and record the justification in the relevant
issue/PR.

**Current observation (verify live):** three bounded GitHub Actions workflows use
Perl plus the Rust toolchain, and no repository build, test or CI path invokes
Python. The checked-in `.agent` skill helpers include Python API scripts for
agent tooling; they are not repository build/test infrastructure and are not run
by CI. An empty check collection, a skipped job or a NOT_RUN step is not a pass.

## Perl FFI architecture and shared engine direction

The shared Rust core lives in [`FAIR-bioHeaders-Tools`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools).
The C ABI is provided by its `fair-bioheaders-tools-capi` crate as `libfhcore`.
This repository consumes that engine; it does not own FH parsing, schema
selection, checksum, parent-link or validation semantics.

Accepted direction for the binding (details in [`docs/PACKAGING_PREPARATION.md`](docs/PACKAGING_PREPARATION.md)):

- **Primary mechanism:** `FFI::Platypus` over the C ABI, with
  `FFI::Build::File::Cargo` building vendored, pinned engine source offline at
  install time into the distribution's private share directory and loading it by
  absolute path. No default binary download and no arbitrary system-library
  search.
- **ABI handshake:** verify the exact `libfhcore` identity, ABI major/minor and
  engine version at load. ABI 0.x requires an exact match. Mismatch is a
  structured incompatible-library error, with no fallback engine.
- **XS fallback:** only if an executed FFI failure demonstrates the need and an
  explicit design disposition is recorded. XS is not a speculative fallback.

The qualification workflows pin explicit engine identities: `831eaf7`
(ABI 0.3, engine 0.2.0) for the loader check, `8156dde` (ABI 0.3, engine
0.3.0) for the Cargo-dist fixture and `core-v0.6.0` `b1f1468` (ABI 0.6, engine
0.6.0) for FASTA verification. ABI 0.6 is the accepted shared Linux x86_64
qualification identity; the others are historical. The FASTA job builds fresh
debug bytes from `b1f1468` under `Cargo.lock` and records their hashes; it does
not reuse the historical qualified binary. Current engine releases are
newer. A receipt belongs to the identity it measured; do not silently reuse it.
The G1/exact-ABI production gate is separate from these bounded checks.

## Schema authority and version selection

Use only released, schema-pinned contracts for validation -- never raw `main`.
The family shared specification at [`FAIR-bioHeaders-Specification`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification)
publishes authoritative JSON Schema contracts. Cite the `w3id.org` redirect URLs
or raw-tag aliases for reproducible pinning; a latest-schema check is separate
from a record's cited version. The family shared selection rules are documented
in [`docs/SCHEMA-VERSIONS.md`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification/blob/main/docs/SCHEMA-VERSIONS.md).

This repository has no production schema pin yet. Qualification inputs are the
specification `v0.6.0` corpus and commit `34bbe21a` required by the upstream C
API tests; they are test inputs, not a support claim. Check the specification
for current released contract versions rather than copying a version from
another repository's guide.

## Licensing policy

**Software (new project-owned code from March 2025 onward):** MPL-2.0 -- the
family standard for new software contributions. [`LICENSE`](LICENSE) records
MPL-2.0 for this repository's project-owned material. Do not normalize old
notices to the new license, and do not "clean up" a historical PDDL/public-domain
line.

**Historical material:** no historical USDA public-domain material is identified
in this repository at this revision; the repository was empty when inspected on
2026-11-25 and its content was created afterwards. The family-wide
public-domain notice and provenance split live in sibling repositories'
`LICENSE` files. If material with historical terms is imported here, its notice
must travel with it and must not be relicensed by this repository. Do not invent
USDA authorship or a historical grant for present-day files.

**Test datasets and generated databases:** ODbL-1.0 (Open Database License) for
newly created project-owned database collections where the project has authority
to grant database rights. Reference: <https://opendatacommons.org/licenses/odbl/>.

**Database rights versus content rights:** ODbL licenses the structure,
curation and compilation of a database -- not individual sequences, images,
articles, books or other constituent works within it. Document the applicable
terms for each source's constituent material separately. A project cannot grant
ODbL-1.0 over third-party sequence data, NCBI-published records, INSDC
minimum-specification texts, or any biological resource that was not authored by
the project.

**Mixed fixtures:** Distinguish (1) newly authored metadata headers and database
schema, (2) database compilation/organization structure, (3) original Perl code
(MPL-2.0), and (4) third-party or public-domain source payloads. Do not apply a
blanket license to a mixed fixture that contradicts any component's terms.

**Preserved material:** Retain historical USDA/public-domain notices, previously
distributed license permissions, third-party terms and immutable fixture bytes.
Copying, converting, annotating, packaging or generating derivatives from
third-party material does not establish ownership or authority to relicense it.

**Third-party inputs:** Rust crates, the specification corpora and Perl
dependencies fetched during qualification keep their own terms. They are fetched,
not distributed in this repository.

**Uncertainty:** Where rights or ODbL applicability are uncertain, document the
specific question for maintainer disposition -- do not invent permissions,
ownership or legal conclusions. Flag for review: derived data with unclear
upstream authority, cross-jurisdictional public-domain equivalence, and newly
generated datasets built from mixed-license sources.

## Citation, DOI and deposition

This repository has no release and no DOI. Do not invent, reserve or imply one,
and do not describe a planned deposit as published.

- Family citation records and guidance are in
  [`FHR-Citation`](https://github.com/FAIR-bioHeaders/FHR-Citation). Preserve
  registered titles, DOI identities and historical permissions.
- Deposit routing is coordinated by David and Adam: **Zenodo for software** and
  appropriate versioned specification archives/reusable datasets, **K-REx for
  documents** including reports and grey literature, and **CaltechDATA for
  microPublication project data**. Books stay in the Fulcrum lane.
- For this repository the sequence is: first an actual GitHub release, then a
  Zenodo archive per [Specification #299](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification/issues/299).
  Track artifact routing in [Specification #311](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification/issues/311).
- A prepared draft, uploaded file, published record and accepted community
  membership are separate states. No deposit or DOI change is authorized by
  this documentation.

## Issue tracking and project routing

- Find the owning issue before starting. Use the live board; do not hardcode a
  card's status in this file.
- **Project 14** ("Rust core with Python, R, Julia and Perl wrappers") owns Rust
  migration, the Perl binding, packaging, CPAN delivery and cutover work.
  **Project 9** is for shared foundations only; do not route Rust migration or
  wrapper implementation there.
- Link every PR to its issue (`Closes #N` only when the PR completes all
  acceptance; otherwise `Refs #N`). Do not do unreported work.
- After each work run, post a status comment on the issue: what changed, checks
  run, commit links, blockers and next action.

## Review, attribution and merge gates

**Attribution:** every agent-authored GitHub comment, review, inline comment and
reply must identify `Agent: <actual model> | Family: <actual family>`. Do not
invent identities or families. Attribute the agent that actually posted, not a
relayed reviewer.

**Independent review:** every PR receives review from another actual agent or
maintainer. Cross-family approval is required for an agent merge: the reviewer
must be from a different model family than the substantive author and must not
have coauthored the change. Same-family reviews are useful but do not satisfy
that gate. The Iceman exception (maintainer direction 2026-12-04) allows an
independent Iceman reviewer's approval to count, recorded as
`Family: undisclosed`, with explicit reliance on the exception; it applies only
to Iceman. Never self-approve.

**Merge gates:** an agent may merge only when (1) independent cross-family
approval covers the exact head, (2) required checks on the current head are
green -- pending, failed, cancelled, missing or `NOT_RUN` is not a pass,
(3) every overall and inline review finding is fixed or explicitly dispositioned,
and (4) head, base, approval, dependency order and mergeability are rechecked
immediately before merge. Preserve required merge methods and platform
protections. Do not enable auto-merge, enter a merge queue, use a merge proxy or
push directly to the default branch. A maintainer may explicitly override gates;
record the instruction, scope, waived conditions and residual risk. Silence or a
generic "finish it" is not an override. See
[`docs/AGENT-MERGE-POLICY.md`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification/blob/eba27b722b68d9adf3aac27aa0aad9fe1907d086/docs/AGENT-MERGE-POLICY.md).

**Failing CI is part of review.** On the reviewed head, inspect the run, job,
failing step, logs and assertions; reproduce with focused native checks where
feasible; compare base and head behavior; and post the diagnosis with exact
links, impact and the next action. Distinguish an expected negative-test
diagnostic from the failure that ends the job. Do not call a failure flaky,
pre-existing or infrastructure-only without evidence.

## Verification and evidence

- Use native Perl and Rust tooling. No Python infrastructure.
- The bounded checks are `perl -c` on the scripts, `prove` on
  `t/qualification-controls.t`, `t/documentation.t`,
  `t/fasta-verification-controls.t`, `t/required-check-accounting.t` and
  `t/installed-verify-controls.t`, the loader qualification, its fail-closed
  negative controls, the Cargo-dist fixture qualification and the FASTA/
  GFA/streaming verification probe (`scripts/ffi_fasta_verification.pl`). Read the workflows
  for exact pinned identities and environments.
- Record the measured environment (`perl -V`, OS/CPU/libc, Rust/cargo versions,
  target triple, artifact hash) with any result. Do not generalize one platform's
  pass to another.
- Empty measurements, skipped/TODO tests, failed commands and missing checks are
  not passes. A green workflow is bounded evidence for the job that ran, not a
  production support claim.
- Merged, installed, released, archived and deployed are separate states.

## Start here

- Repository role and boundaries: see the federation repository context table below.
- Authoritative context: [`docs/REPOSITORY-CONTEXT.md`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification/blob/e88002f1344d740f9c1dabc49d6f135e647ede1e/docs/REPOSITORY-CONTEXT.md).
- Agent merge policy and human overrides: [`docs/AGENT-MERGE-POLICY.md`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification/blob/eba27b722b68d9adf3aac27aa0aad9fe1907d086/docs/AGENT-MERGE-POLICY.md).
- Project routing and completion: [`docs/PROJECT-ROUTING.md`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification/blob/eba27b722b68d9adf3aac27aa0aad9fe1907d086/docs/PROJECT-ROUTING.md).
- Deposition strategy: [`docs/DEPOSITION-STRATEGY.md`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification/blob/66b935c78c26778ef8c0115ee931e78733346872/docs/DEPOSITION-STRATEGY.md).
- Local plans and evidence: [`docs/PLANNING_DOCS.md`](docs/PLANNING_DOCS.md), [`docs/PACKAGING_PREPARATION.md`](docs/PACKAGING_PREPARATION.md), [`docs/CARGO_DIST_FIXTURE_QUALIFICATION.md`](docs/CARGO_DIST_FIXTURE_QUALIFICATION.md), [`docs/CPAN_READINESS.md`](docs/CPAN_READINESS.md).
- Owning project/tracker: check the live board and latest operative tracker; do not hardcode progress.
- Version and release authority: Specification owns shared contracts; repository releases are separate from contract versions.
- Acceptance, preservation, publication and deployment are separate gates.

Operational checks: verify remotes and default branches; inspect active ownership and open PRs; use isolated worktrees; missing local files do not prove remote absence; prefer content-addressed/API evidence after pushes; empty measurements and failed commands are not passes; merged, installed, released, archived and deployed are separate states; verify author/committer identity; preserve dirty, active, unknown-owner and unique-history work during cleanup; historical names may redirect, so verify before calling them deleted.

## Federation repository context

Source of truth: [`docs/REPOSITORY-CONTEXT.md`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification/blob/e88002f1344d740f9c1dabc49d6f135e647ede1e/docs/REPOSITORY-CONTEXT.md)
in FAIR-bioHeaders-Specification (commit `e88002f1`, re-read 2026-12-18).
Embedded copies are routing maps, not proof of implementation, adoption, release,
publication or deployment. Update deliberately from the source and record the
source commit; comparisons across repositories are advisory. Repository-local
instructions remain authoritative for local operations.

| Repository / group | Purpose and owned responsibilities | Boundaries and handoffs |
| --- | --- | --- |
| [FAIR-bioHeaders-Specification](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification) | Publication authority for adopted FH* contracts, shared core, format rules, version registry, mappings, examples and conformance. | Type repositories develop; shared publication happens here. Consumer implementation does not authorize schema changes. Frozen releases are immutable. |
| [FHR-Specification](https://github.com/FAIR-bioHeaders/FHR-Specification), [FHP-Specification](https://github.com/FAIR-bioHeaders/FHP-Specification), [FHT-Specification](https://github.com/FAIR-bioHeaders/FHT-Specification), [FHGFF3](https://github.com/FAIR-bioHeaders/FHGFF3), [FHGM-Specification](https://github.com/FAIR-bioHeaders/FHGM-Specification) | Type development for FHR, FHP, FHT, FHGFF3 and native FHGM metadata. | Released contracts publish in Specification. FHGFF3 inherited tree has separate provenance/reuse restrictions. Native FHGM is distinct from an FHGFF3 header. |
| [FAIR-bioHeaders-Tools](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools) | Shared Rust core, CLI, assessment, bundled schemas, nf-core modules, Claude plugin and Galaxy wrappers; ships the shared engine as the published npm package \`@fair-bioheaders/core\` for WebAssembly consumers. | Owns shared core, not contracts. Python/R/Julia/Perl consume the shared core through their bindings; Tools-JavaScript consumes the same engine through the published WebAssembly package. Galaxy wrappers are transitional. Does not imply all bindings exist. |
| [FAIR-bioHeaders-Tools-Python](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Python), [FAIR-bioHeaders-Tools-R](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-R), [FAIR-bioHeaders-Tools-Julia](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Julia), [FAIR-bioHeaders-Tools-Perl](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl) | Language wrappers/consumers at documented readiness; Tools-Python also owns the current Python toolkit and migration bridge. | Consume the shared core according to accepted bindings. Preserve supported subsets, precision limits and unsupported cases. Use native tooling; no hidden runtimes. |
| [FAIR-bioHeaders-Tools-JavaScript](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-JavaScript) | Node.js library around the shared Rust engine, installed from npm as the exact-pinned \`@fair-bioheaders/core\` WebAssembly package; provides asynchronous reading, validation, checksum verification and stripping. | Consumes the engine through WebAssembly, not native linking or the C ABI. Owns its supported subset and conformance status; the rule-V7 draft lane, FHGM model checks and C3 parent-link check remain separately staged in JavaScript. The \`fair-bioheaders\` wrapper itself is not published to npm. |
| [FAIR-bioHeaders-Nextflow](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Nextflow) | Workflow composition, modules and pinned dependencies. | Does not own contracts or silently inherit all toolkit capabilities. |
| [FAIR-bioHeader-Tools-Janeway-Plugin](https://github.com/FAIR-bioHeaders/FAIR-bioHeader-Tools-Janeway-Plugin) | Planned Janeway integration and submission verification. | Scaffold only; no endorsement. Reuse shared verification/export logic. |
| [gff3-validator](https://github.com/FAIR-bioHeaders/gff3-validator) | GFF3 syntax, structure, SO and biology validation. | Separate from FH* header-schema validity, exact-file integrity and parent links. |
| [fair-bioheaders.github.io](https://github.com/FAIR-bioHeaders/fair-bioheaders.github.io) | Public explanations, discovery, browser interfaces and deployment. | Not normative contract authority. Do not present candidates as implemented or released. |
| [FHR-Citation](https://github.com/FAIR-bioHeaders/FHR-Citation) | Citation records and guidance. | Does not define contracts. Preserve registered identities and historical permissions. |
| [.github](https://github.com/FAIR-bioHeaders/.github) | Organization profile and organization-level context. | Not automatically inherited by other checkouts. |
| [FAIR-bioHeaders-Tools-Java](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Java) | Java client in active development. | Migrating to the shared Rust engine via WebAssembly and Chicory. Preserve the archived source snapshot. Verify Java integration and Maven publication separately. |

Excluded: [bioconda-recipes](https://github.com/FAIR-bioHeaders/bioconda-recipes) is an upstream fork and does not receive federation policy merely because the fork exists.

Cross-cutting: this table is a routing map, not proof of implementation, adoption, release, publication or deployment. Source merge, installed behavior, publication, production compatibility and human acceptance are separate gates. MP-4 freezes, Q3b boundaries and the stopped Fulcrum book lane are not reopened by this documentation work. Deposition policy stays in `docs/DEPOSITION-STRATEGY.md`.
