// Lockfile and manifest consistency verification.
//
// `resolve.mbt` produces a selection; `format_lockfile` renders it. This
// module answers the question a CI gate asks before accepting a committed
// lockfile: does it still match the manifest, does it cover every declared
// dependency, and does it contain anything no longer reachable? Reporting
// all mismatches at once is more useful than failing on the first one.

pub(all) struct VerifyIssue {
  package_name : String
  message : String
}

fn verify_is_space(code : Int) -> Bool {
  code == 32 || code == 9 || code == 13 || code == 10
}

fn verify_trim(text : String) -> String {
  let mut start = 0
  while start < text.length() && verify_is_space(text.unsafe_get(start).to_int()) {
    start = start + 1
  }
  let mut end = text.length()
  while end > start && verify_is_space(text.unsafe_get(end - 1).to_int()) {
    end = end - 1
  }
  text.unsafe_substring(start=start, end=end)
}

fn verify_has(names : Array[String], name : String) -> Bool {
  for existing in names {
    if existing == name {
      return true
    }
  }
  false
}

fn verify_find_package(catalog : Array[Package], name : String) -> Option[Package] {
  for pkg_entry in catalog {
    if pkg_entry.name == name {
      return Some(pkg_entry)
    }
  }
  None
}

fn verify_find_release(pkg_entry : Package, version : String) -> Option[PkgRelease] {
  for release in pkg_entry.releases {
    if release.version == version {
      return Some(release)
    }
  }
  None
}

fn verify_selected(selected : Array[Selection], name : String) -> Option[String] {
  for entry in selected {
    if entry.name == name {
      return Some(entry.version)
    }
  }
  None
}

/// Parse the deterministic text produced by `format_lockfile`.
///
/// Blank lines and `#` comments are accepted so hand-annotated lockfiles
/// stay readable. Every other line must be `name = "version"`, and the
/// version is validated with the same parser as the rest of the library.
pub fn parse_lockfile(text : String) -> Result[Array[Selection], String] {
  let selections : Array[Selection] = []
  for line in text.split("\n") {
    let clean = verify_trim(line.to_owned())
    if clean.length() > 0 && !clean.has_prefix("#") {
      match clean.find("=") {
        None => return Err("lockfile line must be 'name = \"version\"': " + clean)
        Some(index) => {
          let name = verify_trim(clean.unsafe_substring(start=0, end=index))
          let raw = verify_trim(clean.unsafe_substring(start=index + 1, end=clean.length()))
          if name.length() == 0 {
            return Err("empty package name in lockfile")
          }
          let names : Array[String] = []
          for entry in selections {
            names.push(entry.name)
          }
          if verify_has(names, name) {
            return Err("duplicate lockfile entry: " + name)
          }
          if raw.length() < 2 || raw.unsafe_get(0).to_int() != 34 ||
            raw.unsafe_get(raw.length() - 1).to_int() != 34 {
            return Err("lockfile version must be quoted: " + clean)
          }
          let version = raw.unsafe_substring(start=1, end=raw.length() - 1)
          match parse(version) {
            Ok(_) => ()
            Err(e) => return Err("lockfile version for " + name + ": " + e)
          }
          selections.push(Selection::{ name: name, version: version })
        }
      }
    }
  }
  Ok(selections)
}

fn verify_check_requirement(
  issues : Array[VerifyIssue],
  requirement_text : String,
  selected : Array[Selection],
  label : String,
) -> Unit {
  match parse_requirement(requirement_text) {
    Err(e) => issues.push(VerifyIssue::{ package_name: label, message: e })
    Ok(pair) => {
      let name = pair.0
      let range = pair.1
      match verify_selected(selected, name) {
        None => issues.push(VerifyIssue::{
          package_name: name,
          message: "missing from lockfile for " + label,
        })
        Some(version) => {
          match satisfies_text(range, version) {
            Err(e) => issues.push(VerifyIssue::{
              package_name: name,
              message: "invalid range in " + label + ": " + e,
            })
            Ok(false) => issues.push(VerifyIssue::{
              package_name: name,
              message: "selected " + version + " does not satisfy " + range +
                " (" + label + ")",
            })
            Ok(true) => ()
          }
        }
      }
    }
  }
}

fn verify_reachable(
  manifest : Manifest,
  selected : Array[Selection],
) -> Array[String] {
  let seen : Array[String] = []
  let queue : Array[String] = []
  for requirement in manifest.requirements {
    match parse_requirement(requirement.text) {
      Ok(pair) => {
        if !verify_has(seen, pair.0) {
          seen.push(pair.0)
          queue.push(pair.0)
        }
      }
      Err(_) => ()
    }
  }
  let mut index = 0
  while index < queue.length() {
    let name = queue[index]
    index = index + 1
    match verify_find_package(manifest.catalog, name) {
      Some(pkg_entry) => {
        match verify_selected(selected, name) {
          Some(version) => {
            match verify_find_release(pkg_entry, version) {
              Some(release) => {
                for dep in release.deps {
                  match parse_requirement(dep) {
                    Ok(pair) => {
                      if !verify_has(seen, pair.0) {
                        seen.push(pair.0)
                        queue.push(pair.0)
                      }
                    }
                    Err(_) => ()
                  }
                }
              }
              None => ()
            }
          }
          None => ()
        }
      }
      None => ()
    }
  }
  seen
}

/// Check a lockfile against the manifest it claims to solve.
///
/// An empty issue array means the lockfile is consistent. Parse errors are
/// returned as `Err` because they make the rest of the checks meaningless.
pub fn verify_lockfile(
  manifest_text : String,
  lockfile_text : String,
) -> Result[Array[VerifyIssue], String] {
  let manifest = match parse_manifest(manifest_text) {
    Ok(value) => value
    Err(e) => return Err("manifest error: " + e)
  }
  let selected = match parse_lockfile(lockfile_text) {
    Ok(value) => value
    Err(e) => return Err("lockfile error: " + e)
  }
  let issues : Array[VerifyIssue] = []

  for entry in selected {
    match verify_find_package(manifest.catalog, entry.name) {
      None => issues.push(VerifyIssue::{
        package_name: entry.name,
        message: "unknown package in lockfile",
      })
      Some(pkg_entry) => {
        match verify_find_release(pkg_entry, entry.version) {
          None => issues.push(VerifyIssue::{
            package_name: entry.name,
            message: "selected version not in catalog: " + entry.version,
          })
          Some(_) => ()
        }
      }
    }
  }

  for requirement in manifest.requirements {
    verify_check_requirement(issues, requirement.text, selected, "root requirement")
  }

  for entry in selected {
    match verify_find_package(manifest.catalog, entry.name) {
      Some(pkg_entry) => {
        match verify_find_release(pkg_entry, entry.version) {
          Some(release) => {
            for dep in release.deps {
              verify_check_requirement(issues, dep, selected, entry.name + " dependency")
            }
          }
          None => ()
        }
      }
      None => ()
    }
  }

  let reachable = verify_reachable(manifest, selected)
  for entry in selected {
    if !verify_has(reachable, entry.name) {
      issues.push(VerifyIssue::{
        package_name: entry.name,
        message: "unreachable lockfile entry",
      })
    }
  }
  Ok(issues)
}

/// Convenience wrapper for CI: true only when no issues were found.
pub fn verify_lockfile_ok(
  manifest_text : String,
  lockfile_text : String,
) -> Result[Bool, String] {
  match verify_lockfile(manifest_text, lockfile_text) {
    Ok(issues) => Ok(issues.length() == 0)
    Err(e) => Err(e)
  }
}

/// Render issues as a stable CI log block.
pub fn format_verify_report(issues : Array[VerifyIssue]) -> String {
  if issues.length() == 0 {
    return "# lockfile verification\nOK: no issues found"
  }
  let mut out = "# lockfile verification\nFAIL: " + issues.length().to_string() + " issue(s)"
  for issue in issues {
    out = out + "\n- " + issue.package_name + ": " + issue.message
  }
  out
}
