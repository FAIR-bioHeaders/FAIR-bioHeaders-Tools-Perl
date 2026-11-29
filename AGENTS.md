# Agent instructions

## Current repository context

This is the Perl language client for the FAIR BioHeaders toolkit. It provides Perl interfaces for reading, writing, and validating FAIR BioHeader headers.
Reference [`LICENSE`](LICENSE) for scope. This repo carries both historical USDA public-domain material (through February 2025) and MPL-2.0 contributions from March 2025 onward; the family's `LICENSE` documents the provenance split between these eras. See [maintainer licensing policy](#licensing-policy).

Read [`README.md`](README.md) and current code before editing. Verify changes with the repo's test suite and conformance vectors from a pinned specification checkout. Document checked vectors, validator versions and environment limitations in each PR. Do not invent schema values, SeqCol digests, biological relationships, metadata author identities or publication records.

## Schema authority and version selection

Use only released, schema-pinned contracts for validation -- never raw `main`. The family shared specification at [`FAIR-bioHeaders-Specification`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification) publishes authoritative JSON Schema contracts. Cite the `w3id.org` redirect URLs or raw-tag aliases for reproducible pinning; a latest-schema check is separate from a record's cited version. The family shared selection rules are documented in [`docs/SCHEMA-VERSIONS.md`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification/blob/main/docs/SCHEMA-VERSIONS.md).

## Licensing policy

**Software (new project-owned code from March 2025 onward):** MPL-2.0 -- the family standard for new software contributions. David Molik left USDA in February 2025; contributions before that date carry public-domain / PDDL-era terms within the United States. The repo's `LICENSE` documents the provenance split. Do not normalize old notices to the new license, and do not "clean up" a historical PDDL/public-domain line.

**Test datasets and generated databases:** ODbL-1.0 (Open Database License) for newly created project-owned database collections where the project has authority to grant database rights. Reference: https://opendatacommons.org/licenses/odbl/.

**Database rights versus content rights:** ODbL licenses the structure, curation and compilation of a database -- not individual sequences, images, articles, books or other constituent works within it. Document the applicable terms for each source's constituent material separately. A project cannot grant ODbL-1.0 over third-party sequence data, NCBI-published records, INSDC minimum-specification texts, or any biological resource that was not authored by the project.

**Mixed fixtures:** Distinguish (1) newly authored metadata headers and database schema, (2) database compilation/organization structure, (3) original Perl code (MPL-2.0), and (4) third-party or public-domain source payloads. Do not apply a blanket license to a mixed fixture that contradicts any component's terms.

**Preserved material:** Retain historical USDA/public-domain notices, previously distributed license permissions, third-party terms and immutable fixture bytes. Copying, converting, annotating, packaging or generating derivatives from third-party material does not establish ownership or authority to relicense it.

**Uncertainty:** Where rights or ODbL applicability are uncertain, document the specific question for maintainer disposition -- do not invent permissions, ownership or legal conclusions. Flag for review: derived data with unclear upstream authority, cross-jurisdictional public-domain equivalence, and newly generated datasets built from mixed-license sources.

## Start here

- Repository role and boundaries: see the federation repository context table below.
- Authoritative context: [`docs/REPOSITORY-CONTEXT.md`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification/blob/eba27b722b68d9adf3aac27aa0aad9fe1907d086/docs/REPOSITORY-CONTEXT.md).
- Agent merge policy and human overrides: [`docs/AGENT-MERGE-POLICY.md`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification/blob/eba27b722b68d9adf3aac27aa0aad9fe1907d086/docs/AGENT-MERGE-POLICY.md).
- Project routing and completion: [`docs/PROJECT-ROUTING.md`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification/blob/eba27b722b68d9adf3aac27aa0aad9fe1907d086/docs/PROJECT-ROUTING.md).
- Deposition strategy: [`docs/DEPOSITION-STRATEGY.md`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification/blob/66b935c78c26778ef8c0115ee931e78733346872/docs/DEPOSITION-STRATEGY.md).
- Owning project/tracker: check the live board and latest operative tracker; do not hardcode progress.
- Version and release authority: Specification owns shared contracts; repository releases are separate from contract versions.
- Acceptance, preservation, publication and deployment are separate gates.

Operational checks: verify remotes and default branches; inspect active ownership and open PRs; use isolated worktrees; missing local files do not prove remote absence; prefer content-addressed/API evidence after pushes; empty measurements and failed commands are not passes; merged, installed, released, archived and deployed are separate states; verify author/committer identity; preserve dirty, active, unknown-owner and unique-history work during cleanup; historical names may redirect, so verify before calling them deleted.

` + "\n"
## Federation repository context

Source of truth: [`docs/REPOSITORY-CONTEXT.md`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification/blob/90ac86a1f01738177adfcaffc857e36f322e2979/docs/REPOSITORY-CONTEXT.md) in FAIR-bioHeaders-Specification (commit `90ac86a1`). Embedded copies are routing maps, not proof of implementation, adoption, release, publication or deployment. Update deliberately from the source and record the source commit; comparisons across repositories are advisory.

| Repository / group | Purpose and owned responsibilities | Boundaries and handoffs |
| --- | --- | --- |
| [FAIR-bioHeaders-Specification](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification) | Publication authority for adopted FH* contracts, shared core, format rules, version registry, mappings, examples and conformance. | Type repositories develop; shared publication happens here. Consumer implementation does not authorize schema changes. Frozen releases are immutable. |
| [FHR-Specification](https://github.com/FAIR-bioHeaders/FHR-Specification), [FHP-Specification](https://github.com/FAIR-bioHeaders/FHP-Specification), [FHT-Specification](https://github.com/FAIR-bioHeaders/FHT-Specification), [FHGFF3](https://github.com/FAIR-bioHeaders/FHGFF3), [FHGM-Specification](https://github.com/FAIR-bioHeaders/FHGM-Specification) | Type development for FHR, FHP, FHT, FHGFF3 and native FHGM metadata. | Released contracts publish in Specification. FHGFF3 inherited tree has separate provenance/reuse restrictions. Native FHGM is distinct from an FHGFF3 header. |
| [FAIR-bioHeaders-Tools](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools) | Shared Rust core, CLI, assessment, bundled schemas, nf-core modules, Claude plugin and Galaxy wrappers. | Owns shared core, not contracts. Consumers are Python/R/Julia/Perl. Galaxy wrappers are transitional. Does not imply all bindings exist. |
| [FAIR-bioHeaders-Tools-Python](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Python), [FAIR-bioHeaders-Tools-R](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-R), [FAIR-bioHeaders-Tools-Julia](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Julia), [FAIR-bioHeaders-Tools-Perl](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Perl) | Language wrappers/consumers at documented readiness; Tools-Python also owns the current Python toolkit and migration bridge. | Consume the shared core according to accepted bindings. Preserve supported subsets, precision limits and unsupported cases. Use native tooling; no hidden runtimes. |
| [FAIR-bioHeaders-Tools-JavaScript](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-JavaScript) | Independent JavaScript implementation. | Does not use the Rust backend. Owns its supported subset separately. |
| [FAIR-bioHeaders-Nextflow](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Nextflow) | Workflow composition, modules and pinned dependencies. | Does not own contracts or silently inherit all toolkit capabilities. |
| [FAIR-bioHeader-Tools-Janeway-Plugin](https://github.com/FAIR-bioHeaders/FAIR-bioHeader-Tools-Janeway-Plugin) | Planned Janeway integration and submission verification. | Scaffold only; no endorsement. Reuse shared verification/export logic. |
| [gff3-validator](https://github.com/FAIR-bioHeaders/gff3-validator) | GFF3 syntax, structure, SO and biology validation. | Separate from FH* header-schema validity, exact-file integrity and parent links. |
| [fair-bioheaders.github.io](https://github.com/FAIR-bioHeaders/fair-bioheaders.github.io) | Public explanations, discovery, browser interfaces and deployment. | Not normative contract authority. Do not present candidates as implemented or released. |
| [FHR-Citation](https://github.com/FAIR-bioHeaders/FHR-Citation) | Citation records and guidance. | Does not define contracts. Preserve registered identities and historical permissions. |
| [.github](https://github.com/FAIR-bioHeaders/.github) | Organization profile and organization-level context. | Not automatically inherited by other checkouts. |
| [FAIR-bioHeaders-Tools-Java](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Tools-Java) (archived) | Historical Java implementation. | Archived; not an active binding target. |

Excluded: [bioconda-recipes](https://github.com/FAIR-bioHeaders/bioconda-recipes) is an upstream fork and does not receive federation policy merely because the fork exists.

Cross-cutting: this table is a routing map, not proof of implementation, adoption, release, publication or deployment. Source merge, installed behavior, publication, production compatibility and human acceptance are separate gates. MP-4 freezes, Q3b boundaries and the stopped Fulcrum book lane are not reopened by this documentation work. Deposition policy stays in `docs/DEPOSITION-STRATEGY.md`.

` + "\n"
## Agent merge policy and project routing

Attribution: every agent-authored GitHub comment, review, inline comment and reply must identify `Agent: <actual model> | Family: <actual family>`. Do not invent identities or families. Apply prospectively.

Default merge gates: cross-family approval; current-head green CI; all reviews dispositioned; scope, protections and verification. Same-family reviews are useful but do not satisfy cross-family approval. Pending, failed, cancelled or `NOT_RUN` checks are not passes. Human overrides must be explicit, attributable and recorded; a general request to finish work is not an override. Preserve protections and never fabricate receipts or proxies.

Project routing and completion: see [`docs/PROJECT-ROUTING.md`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification/blob/eba27b722b68d9adf3aac27aa0aad9fe1907d086/docs/PROJECT-ROUTING.md). A Done column alone is insufficient; verify external/human/publication requirements and preserve history. Do not waive acceptance silently.

` + "\n"
## Issue tracking and PR process

- Add every issue to the connected Project 9 board ("FAIR BioHeaders -- 2026 refresh") and set `Status` to `In Progress`.
- Link every PR to its issue (`Closes #N` or `Refs #N`). Do not do unreported work.
- After each work run, post a status comment on the issue: what changed, checks run, commit links, blockers, and next action.

## Agent review and human-only merges

Agents may merge only under the default gates and explicit human overrides in docs/AGENT-MERGE-POLICY.md; platform protections remain. Every PR receives independent review from another actual model (preferably a different model family). Record actual author/reviewer identities; never invent provenance. Agents may monitor CI, fix failures and resolve actionable findings -- but only humans merge. Do not enable auto-merge or push directly to default branches.

See [`FAIR-bioHeaders-Specification`](https://github.com/FAIR-bioHeaders/FAIR-bioHeaders-Specification) for full model review policy, project board conventions and the complete licensing framework.
