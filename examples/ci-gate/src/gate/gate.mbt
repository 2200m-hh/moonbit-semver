// Gate helpers for the downstream example package.
//
// This is deliberately thin: it shows a consumer exactly which library calls
// to compose in CI. No reimplementation of SemVer logic lives here.

fn gate_is_space(code : Int) -> Bool {
  code == 32 || code == 9 || code == 13 || code == 10
}

fn gate_trim(text : String) -> String {
  let mut start = 0
  while start < text.length() && gate_is_space(text.unsafe_get(start).to_int()) {
    start = start + 1
  }
  let mut end = text.length()
  while end > start && gate_is_space(text.unsafe_get(end - 1).to_int()) {
    end = end - 1
  }
  text.unsafe_substring(start=start, end=end)
}

/// Solve a manifest and return the deterministic lockfile text a CI job can
/// commit as a build artifact.
pub fn solve_manifest(manifest_text : String) -> Result[String, String] {
  match @semver.resolve_manifest(manifest_text) {
    Ok(solution) => Ok(@semver.format_lockfile(solution))
    Err(e) => Err("resolve failed: " + e)
  }
}

/// Check a committed lockfile against the manifest it claims to solve.
/// A non-empty issue list is a gate failure, and is returned as `Err` so the
/// CLI can exit non-zero without special-casing the report.
pub fn check_lockfile(manifest_text : String, lock_text : String) -> Result[String, String] {
  match @semver.verify_lockfile(manifest_text, lock_text) {
    Ok(issues) => {
      let report = @semver.format_verify_report(issues)
      if issues.length() == 0 {
        Ok(report)
      } else {
        Err(report)
      }
    }
    Err(e) => Err("verify failed: " + e)
  }
}

/// Check that the committed lockfile is exactly what the resolver would
/// produce today. This catches dependency drift that a plain consistency
/// check cannot see: a lockfile may be internally valid yet stale.
pub fn check_reproducible(manifest_text : String, lock_text : String) -> Result[String, String] {
  let expected = match solve_manifest(manifest_text) {
    Ok(text) => text
    Err(e) => return Err(e)
  }
  let selected = match @semver.parse_lockfile(lock_text) {
    Ok(value) => value
    Err(e) => return Err("lockfile parse failed: " + e)
  }
  let actual = @semver.format_lockfile(selected)
  if actual == expected {
    Ok("OK: lockfile is reproducible from the manifest")
  } else {
    Err(
      "FAIL: lockfile is stale\nexpected:\n" + expected + "actual:\n" + actual,
    )
  }
}

/// Apply a strict release policy to a comma-separated version series.
/// The strict policy blocks major bumps and 0.x minor bumps.
pub fn check_release_series(series_text : String) -> Result[String, String] {
  let versions : Array[String] = []
  for part in series_text.split(",") {
    let version = gate_trim(part.to_owned())
    if version.length() == 0 {
      return Err("empty version in series: " + series_text)
    }
    versions.push(version)
  }
  match @semver.evaluate_series(@semver.strict_policy(), versions) {
    Err(e) => Err("policy evaluation failed: " + e)
    Ok(decisions) => {
      let report = "release gate\n" + @semver.format_policy_report(decisions)
      if @semver.all_allowed(decisions) {
        Ok(report)
      } else {
        Err(report)
      }
    }
  }
}
