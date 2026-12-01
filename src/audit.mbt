// Release compatibility and multi-constraint audit helpers.
//
// The core module answers "is this version valid and how does it order".
// This module answers the next question a release pipeline actually asks:
// "what kind of change is this, is it breaking, and which of my declared
// ranges reject this candidate?" Those questions are about a list of
// versions or a list of requirements, not about a single version.

// Compare two canonical decimal strings without machine-integer overflow.
fn cmp_decimal_audit(a : String, b : String) -> Int {
  if a.length() < b.length() {
    return -1
  }
  if a.length() > b.length() {
    return 1
  }
  for index = 0; index < a.length(); index = index + 1 {
    let ca = a[index].to_int()
    let cb = b[index].to_int()
    if ca != cb {
      if ca < cb {
        return -1
      } else {
        return 1
      }
    }
  }
  0
}

fn component_changed(before : String, after : String) -> Bool {
  cmp_decimal_audit(before, after) != 0
}

/// Classify the transition from `before` to `after`.
///
/// Returns one of: "major", "minor", "patch", "prerelease", "build",
/// "none" or "downgrade". "build" means only build metadata changed,
/// so SemVer precedence is unchanged. "prerelease" means the numeric
/// core is unchanged but the prerelease suffix moved (for example
/// `1.0.0-alpha` to `1.0.0`).
pub fn classify_change(before : Version, after : Version) -> String {
  let order = compare(before, after)
  if order == 0 {
    if to_string(before) == to_string(after) {
      "none"
    } else {
      "build"
    }
  } else if order > 0 {
    "downgrade"
  } else if component_changed(before.major, after.major) {
    "major"
  } else if component_changed(before.minor, after.minor) {
    "minor"
  } else if component_changed(before.patch, after.patch) {
    "patch"
  } else {
    "prerelease"
  }
}

/// Whether the transition should be treated as breaking for consumers.
///
/// Major bumps and downgrades are always breaking. A minor bump on a
/// `0.x` line is also treated as breaking, following the common convention
/// that the zero major version has no compatibility guarantee.
pub fn is_breaking(before : Version, after : Version) -> Bool {
  let kind = classify_change(before, after)
  if kind == "major" || kind == "downgrade" {
    true
  } else if kind == "minor" && before.major == "0" {
    true
  } else {
    false
  }
}

/// A one-line explanation of a breaking transition, or "" when it is safe.
pub fn breaking_reason(before : Version, after : Version) -> String {
  if is_breaking(before, after) {
    let kind = classify_change(before, after)
    let pair = to_string(before) + " -> " + to_string(after)
    if kind == "major" {
      "major version changed: " + pair
    } else if kind == "downgrade" {
      "version went backwards: " + pair
    } else {
      "minor version changed on 0.x: " + pair
    }
  } else {
    ""
  }
}

/// Render an ordered version list as a change-by-change audit report.
pub fn change_report(versions : Array[Version]) -> String {
  let mut out = ""
  for index = 0; index + 1 < versions.length(); index = index + 1 {
    let before = versions[index]
    let after = versions[index + 1]
    let kind = classify_change(before, after)
    let flag = if is_breaking(before, after) { "breaking" } else { "safe" }
    if out.length() > 0 {
      out = out + "\n"
    }
    out = out + to_string(before) + " -> " + to_string(after) + ": " + kind + " / " + flag
  }
  out
}

/// Return the indices of requirements that reject `version_text`.
/// An empty array means every requirement is satisfied.
pub fn excluded_by_text(
  requirements : Array[String],
  version_text : String,
) -> Result[Array[Int], String] {
  let version = match parse(version_text) {
    Ok(value) => value
    Err(e) => return Err("version: " + e)
  }
  let excluded : Array[Int] = []
  for index = 0; index < requirements.length(); index = index + 1 {
    let range = match parse_range(requirements[index]) {
      Ok(value) => value
      Err(e) => return Err("requirement " + index.to_string() + ": " + e)
    }
    if !satisfies(range, version) {
      excluded.push(index)
    }
  }
  Ok(excluded)
}

/// Whether a version satisfies every declared range requirement.
pub fn satisfies_all_text(
  requirements : Array[String],
  version_text : String,
) -> Result[Bool, String] {
  match excluded_by_text(requirements, version_text) {
    Ok(excluded) => Ok(excluded.length() == 0)
    Err(e) => Err(e)
  }
}

/// Keep only candidates that satisfy every requirement, in input order.
pub fn find_compatible_text(
  requirements : Array[String],
  candidates : Array[String],
) -> Result[Array[String], String] {
  let compatible : Array[String] = []
  for index = 0; index < candidates.length(); index = index + 1 {
    match satisfies_all_text(requirements, candidates[index]) {
      Ok(fits) => {
        if fits {
          compatible.push(candidates[index])
        }
      }
      Err(e) => return Err("candidate " + index.to_string() + ": " + e)
    }
  }
  Ok(compatible)
}
