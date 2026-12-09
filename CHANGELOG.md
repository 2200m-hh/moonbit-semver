# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning 2.0.0](https://semver.org/).

## [Unreleased]

### Added

- `algebra.mbt`: range algebra over the existing comparator ranges — `intersect`, `overlaps`, `subset`, `equivalent`, `is_empty_range`, `algebra_to_string` and `explain`. Handles open/closed bounds, exact pins, `*`, disjoint majors and canonical rendering.
- `cmd_algebra`: CLI for `intersect` / `overlaps` / `subset` / `explain` with CI-friendly exit codes (0 true/non-empty, 1 false/empty, 2 usage/parse error).
- `resolve_detailed` now appends a `range algebra:` section to the minimal conflict report, naming the pairwise disjoint requirements instead of only saying "no selection".
- Twelve algebra tests, bringing the suite to 97. Non-test effective lines: 2,759 (raw 3,296).

### Fixed

- Wildcard and partial ranges now name whole series instead of collapsing to an exact pin: `1.2.x` / `1.2.*` span 1.2, `^0` spans 0.x, `^0.0` spans 0.0.x, `~1` spans 1.x.
- Partial comparators follow the named series (`>1.2` → `>=1.3.0`, `<=1.2` → `<1.3.0-0`, `=1.2` → 1.2.x); hyphen upper endpoints expand the same way.
- Bare prerelease versions such as `1.2.3-beta` parse as exact pins; `^1.2.3-beta.1` keeps its prerelease lower bound.
- Generated upper bounds use the `-0` sentinel so `<1.3.0-0` excludes `1.3.0-alpha` rather than admitting it.
- `subset` no longer treats an unbounded inner range as contained by a bounded outer range.
- Prereleases require an opt-in comparator on the same `major.minor.patch`, matching npm's default policy (`>=1.0.0` rejects `1.5.0-beta`).

- `examples/ci-gate`: a runnable downstream consumer module that composes `resolve_manifest`, `format_lockfile`, `verify_lockfile` and the release policy into a CI gate (`solve` / `check` / `policy` / `all`). It ships a committed manifest and lockfile, a bash CI wrapper, and seven tests that assert the gate fails on stale lockfiles, out-of-catalog versions, major bumps and downgrades. Wired into GitHub Actions. Non-test effective lines reach 2504; total tests reach 82.

- `policy.mbt` and `verify.mbt`: configurable release gating and lockfile/manifest consistency checks. `parse_policy` reads a line-oriented boolean config; `evaluate_change` and `evaluate_series` produce PASS/FAIL decisions with reasons. `parse_lockfile` accepts deterministic lockfile text and `verify_lockfile` reports unknown packages, stale versions, unsatisfied requirements, missing dependencies and unreachable entries in one pass. `src/cmd_gate` demos both successful paths in CI. Twelve test groups bring the total to 75. Public functions: 72.

- `manifest.mbt`: JSON dependency manifest parsing with validation of requirements, release versions, dependency ranges, duplicate packages and duplicate versions. `resolve_manifest` validates then solves in one call. `src/cmd_resolve` accepts a `manifest <json>` argument. Ten test groups bring the total to 63. Public functions: 61.

### Added

- `resolve.mbt`: `resolve_detailed` returns a minimal unsatisfiable subset when a graph cannot be solved, so callers see exactly which declarations conflict rather than a generic failure. `format_lockfile` renders selections in deterministic package-name order. `ConflictReport` exposes the conflicting declarations and a human-readable reason. Five more test groups bring the total to 53. Public functions: 59.
- `src/cmd_resolve`: a second CLI demo that prints either a resolved lockfile or a conflict report.

### Added

- `resolve.mbt`: a transitive dependency version resolver. It reads `name <range>` requirements, follows release-declared dependencies, prefers the newest compatible release and backtracks on conflict; cycles terminate through the assignment table. Five test groups cover direct selection, transitive dependencies, unsatisfiable graphs, backtracking and cycles. Public functions: 57, tests: 48.

- `audit.mbt`: release compatibility and multi-constraint audit. `classify_change` labels a transition as major/minor/patch/prerelease/build/none/downgrade; `is_breaking` and `breaking_reason` apply a documented 0.x policy; `change_report` renders an ordered release series; `excluded_by_text`, `satisfies_all_text` and `find_compatible_text` intersect several range requirements and report which ones reject a candidate. Six new test groups bring the total to 43. Public functions: 56.

### Fixed

- **Correctness**: `split_char` now iterates in UTF-16 code-unit space, matching `unsafe_substring` and `String::length()`. Supplementary-plane characters (emoji) are no longer cut into lone surrogates, so error messages name the complete identifier. `find("+")` / `find("-")` already returned code-unit offsets and were left unchanged.
- **Correctness**: `is_all_digits("")` now returns `false`, so an empty identifier is never treated as a numeric identifier during comparison.
- **CLI**: invalid SemVer input now exits with status 1 (previously 0), so scripts and CI can detect failures. Valid input still exits 0.
- **Correctness**: alphanumeric prerelease identifiers are now compared in true ASCII sort order. The implementation previously relied on MoonBit's built-in `String` ordering, which is length-first and therefore violates SemVer 2.0.0 section 11 (e.g. `1.0.0-alpha` was wrongly ordered *after* `1.0.0-beta`). `cmp_string` now compares code points element by element, independent of the compilation backend.
- **Correctness**: version numbers beyond machine-integer range no longer overflow. Numeric components are now stored as canonical decimal strings and compared by length then lexicographic order. Previously `99999999999999999999999999999999999999.0.0` compared as *less than* `1.0.0`; it now correctly compares as greater. Applies to major/minor/patch and to numeric prerelease identifiers.

### Added

- Four extension modules: `range.mbt` (comparator ranges with caret, tilde, partial, wildcard, hyphen and alternatives), `bump.mbt` (immutable version transformations with overflow-safe numeric increment), `inspect.mbt` (sorting, filtering, grouping and deduplication) and `format.mbt` (construction and rendering). Twelve new test groups bring the total to 37; all pass via the JS backend.
- `Version` now derives `Eq` and `Debug`, so values can be compared and printed directly. Note that `==` is structural equality (build metadata counts), while `compare(a, b) == 0` is SemVer precedence equality (build metadata ignored).
- Parse errors now name the offending fragment (e.g. `invalid character in identifier: alpha_1`) instead of a generic message.
- 9 spec-conformance test groups derived from the SemVer 2.0.0 text: official precedence chain, comparison laws, validity/invalidity matrices, ASCII ordering, build metadata, round-tripping and error messages.
- `is_valid(String) -> Bool` for quick SemVer validation.
- `compare_text(String, String) -> Result[Int, String]` with side-specific errors.
- CLI position arguments backed by `moonbitlang/core/argparse`, with `--help` / `--version`.
- GitHub Actions workflow running type check, tests and demo.
- 9 test groups covering validity helper, error reporting, large numeric identifiers, official precedence chain, comparison laws, ASCII ordering and build metadata.
- 5 additional test groups covering UTF-16 splitting, supplementary-plane rejection, empty numeric fields, multiple leading zeros and defensive construction.
- 2 spec-conformance test groups: non-ASCII characters before `-` / `+` separators keep error fragments intact, and numeric identifiers rank below alphanumeric ones per spec item 11.4.3. 25 tests total.

### Changed

- The demo is now a real CLI with default values instead of hardcoded output.
- Test counts in README, PROJECT_PROPOSAL, AI_USAGE and COMPLIANCE_CHECK now match the actual test run (37).

## [0.1.0] - 2026-11-25

### Added

- Strict SemVer 2.0.0 parser with readable error messages.
- `Version` data type with major/minor/patch, prerelease identifiers and build metadata.
- Precedence comparison following SemVer 2.0.0 rules.
- Canonical `to_string` rendering.
- Executable demo under `src/cmd`.
- 5 test groups covering valid inputs, invalid inputs and precedence edges.
- MIT license, AI usage disclosure and one-page project proposal.
