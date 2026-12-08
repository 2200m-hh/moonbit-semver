// A small transitive dependency version resolver.
//
// Evaluating one range against one version is a different problem from
// choosing versions for a set of packages whose releases declare their own
// dependencies. This module performs that choice: it reads requirements of
// the form "name <range>", walks transitive dependencies, and backtracks when
// a higher candidate turns out to be incompatible with the rest of the graph.

pub(all) struct PkgRelease {
  version : String
  deps : Array[String]
}

pub(all) struct Package {
  name : String
  releases : Array[PkgRelease]
}

pub(all) struct Requirement {
  text : String
}

pub(all) struct Selection {
  name : String
  version : String
}

fn parse_requirement(text : String) -> Result[(String, String), String] {
  match text.find(" ") {
    None => Err("requirement must be 'name <range>': " + text)
    Some(index) => {
      let name = text.unsafe_substring(start=0, end=index)
      let range = text.unsafe_substring(start=index + 1, end=text.length())
      if name.length() == 0 || range.length() == 0 {
        Err("requirement must be 'name <range>': " + text)
      } else {
        Ok((name, range))
      }
    }
  }
}

fn find_package(catalog : Array[Package], name : String) -> Option[Package] {
  for pkg_entry in catalog {
    if pkg_entry.name == name {
      return Some(pkg_entry)
    }
  }
  None
}

fn assigned_version(assignments : Array[Selection], name : String) -> Option[String] {
  for assignment in assignments {
    if assignment.name == name {
      return Some(assignment.version)
    }
  }
  None
}

fn cmp_release(a : PkgRelease, b : PkgRelease) -> Int {
  let av = match parse(a.version) {
    Ok(value) => value
    Err(_) => return 0
  }
  let bv = match parse(b.version) {
    Ok(value) => value
    Err(_) => return 0
  }
  compare(bv, av)
}

fn satisfies_all(ranges : Array[String], version : String) -> Result[Bool, String] {
  for range in ranges {
    match satisfies_text(range, version) {
      Ok(true) => ()
      Ok(false) => return Ok(false)
      Err(e) => return Err(e)
    }
  }
  Ok(true)
}

fn solve(
  pending : Array[String],
  assignments : Array[Selection],
  catalog : Array[Package],
) -> Result[Array[Selection], String] {
  if pending.length() == 0 {
    return Ok(assignments)
  }
  let current = match parse_requirement(pending[0]) {
    Ok(pair) => pair
    Err(e) => return Err(e)
  }
  let name = current.0
  let range = current.1
  let rest : Array[String] = []
  for index = 1; index < pending.length(); index = index + 1 {
    rest.push(pending[index])
  }

  match assigned_version(assignments, name) {
    Some(version) => {
      match satisfies_text(range, version) {
        Ok(true) => solve(rest, assignments, catalog)
        Ok(false) => Err("conflict on " + name + ": " + version + " does not satisfy " + range)
        Err(e) => Err("invalid range for " + name + ": " + e)
      }
    }
    None => {
      let pkg_entry = match find_package(catalog, name) {
        Some(value) => value
        None => return Err("unknown package: " + name)
      }
      let ranges : Array[String] = []
      ranges.push(range)
      for text in rest {
        match parse_requirement(text) {
          Ok(pair) => {
            if pair.0 == name {
              ranges.push(pair.1)
            }
          }
          Err(_) => ()
        }
      }
      let candidates : Array[PkgRelease] = []
      for release in pkg_entry.releases {
        match satisfies_all(ranges, release.version) {
          Ok(true) => candidates.push(release)
          Ok(false) => ()
          Err(e) => return Err("bad range for " + name + ": " + e)
        }
      }
      // Prefer the newest release first, then backtrack if its dependencies fail.
      for index = 0; index < candidates.length(); index = index + 1 {
        let best = index
        for inner = index + 1; inner < candidates.length(); inner = inner + 1 {
          if cmp_release(candidates[inner], candidates[best]) < 0 {
            let tmp = candidates[best]
            candidates[best] = candidates[inner]
            candidates[inner] = tmp
          }
        }
      }
      for release in candidates {
        match parse(release.version) {
          Err(e) => return Err("invalid release version for " + name + ": " + e)
          Ok(_) => ()
        }
        let next_assignments : Array[Selection] = []
        for assignment in assignments {
          next_assignments.push(assignment)
        }
        next_assignments.push(Selection::{ name: name, version: release.version })
        let next_pending : Array[String] = []
        for text in rest {
          next_pending.push(text)
        }
        for dep in release.deps {
          next_pending.push(dep)
        }
        match solve(next_pending, next_assignments, catalog) {
          Ok(solution) => return Ok(solution)
          Err(_) => ()
        }
      }
      Err("no compatible version for " + name + " under " + range)
    }
  }
}

/// Resolve direct and transitive requirements against a release catalog.
/// Candidates are tried newest-first and the resolver backtracks when a
/// candidate's dependencies conflict with the rest of the graph.
pub fn resolve(
  requirements : Array[Requirement],
  catalog : Array[Package],
) -> Result[Array[Selection], String] {
  let pending : Array[String] = []
  for requirement in requirements {
    pending.push(requirement.text)
  }
  let assignments : Array[Selection] = []
  solve(pending, assignments, catalog)
}

// A conflict report names the smallest set of declared requirements that
// still makes the graph unsatisfiable. Reporting "some conflict happened"
// is not actionable; a minimal unsatisfiable subset tells the caller exactly
// which declarations to edit.
pub(all) struct ConflictReport {
  requirements : Array[String]
  reason : String
}

fn texts_of(requirements : Array[Requirement]) -> Array[String] {
  let out : Array[String] = []
  for requirement in requirements {
    out.push(requirement.text)
  }
  out
}

fn is_unsatisfiable(texts : Array[String], catalog : Array[Package]) -> Bool {
  let requirements : Array[Requirement] = []
  for text in texts {
    requirements.push(Requirement::{ text: text })
  }
  match resolve(requirements, catalog) {
    Ok(_) => false
    Err(_) => true
  }
}

/// Resolve with a minimal unsatisfiable subset on failure.
///
/// When the graph cannot be solved, this drops one requirement at a time and
/// keeps the ones whose removal does not restore satisfiability. The result
/// is a local-minimum conflicting set: every member is necessary given the
/// others, so the caller gets a concrete starting point for fixing the graph.
/// A plain "resolution failed" string cannot provide that information.
pub fn resolve_detailed(
  requirements : Array[Requirement],
  catalog : Array[Package],
) -> Result[Array[Selection], ConflictReport] {
  match resolve(requirements, catalog) {
    Ok(solution) => Ok(solution)
    Err(_) => {
      let mut core = texts_of(requirements)
      let mut index = 0
      while index < core.length() {
        let trial : Array[String] = []
        for current = 0; current < core.length(); current = current + 1 {
          if current != index {
            trial.push(core[current])
          }
        }
        if trial.length() > 0 && is_unsatisfiable(trial, catalog) {
          core = trial
        } else {
          index = index + 1
        }
      }
      let reason = "no selection satisfies all requirements; conflicting declarations:\n"
      let detail = join_lines(core)
      let hints = algebra_hints(core)
      let suffix = if hints == "" {
        ""
      } else {
        "\nrange algebra:\n" + hints
      }
      Err(ConflictReport::{ requirements: core, reason: reason + detail + suffix })
    }
  }
}

// Explain pairwise disjoint requirements inside the minimal core. The
// resolver still owns the graph search; algebra only supplies the "why".
fn algebra_hints(core : Array[String]) -> String {
  let mut out = ""
  for left_index = 0; left_index < core.length(); left_index = left_index + 1 {
    for right_index = left_index + 1; right_index < core.length(); right_index = right_index + 1 {
      let left = core[left_index]
      let right = core[right_index]
      match (parse_requirement(left), parse_requirement(right)) {
        (Ok((left_name, left_range)), Ok((right_name, right_range))) => {
          if left_name == right_name {
            match (parse_range(left_range), parse_range(right_range)) {
              (Ok(a), Ok(b)) => {
                if !overlaps(a, b) {
                  out = out + "  - " + explain(a, b) + "\n"
                }
              }
              _ => ()
            }
          }
        }
        _ => ()
      }
    }
  }
  out
}

fn join_lines(lines : Array[String]) -> String {
  let mut out = ""
  for line in lines {
    if out.length() > 0 {
      out = out + "\n"
    }
    out = out + "- " + line
  }
  out
}

// MoonBit's built-in String ordering compares length first, which is not
// lexicographic. Lockfiles need a stable byte/code-point order, so compare
// characters element by element instead.
fn selection_name(a : Selection, b : Selection) -> Int {
  if a.name == b.name {
    return 0
  }
  let left = a.name.to_array()
  let right = b.name.to_array()
  let shared = if left.length() < right.length() {
    left.length()
  } else {
    right.length()
  }
  for index = 0; index < shared; index = index + 1 {
    let lc = left[index].to_int()
    let rc = right[index].to_int()
    if lc != rc {
      if lc < rc {
        return -1
      } else {
        return 1
      }
    }
  }
  if left.length() < right.length() {
    -1
  } else {
    1
  }
}

fn sort_selections(items : Array[Selection]) -> Unit {
  for index = 0; index < items.length(); index = index + 1 {
    let mut best = index
    for inner = index + 1; inner < items.length(); inner = inner + 1 {
      if selection_name(items[inner], items[best]) < 0 {
        best = inner
      }
    }
    if best != index {
      let temporary = items[index]
      items[index] = items[best]
      items[best] = temporary
    }
  }
}

/// Render a solution as deterministic lockfile text.
///
/// Package order is sorted by name, so the same solution always serializes
/// to the same text regardless of the order requirements were declared in.
/// The output can be diffed and committed as a lock artifact.
pub fn format_lockfile(solution : Array[Selection]) -> String {
  let items : Array[Selection] = []
  for selection in solution {
    items.push(selection)
  }
  sort_selections(items)
  let mut out = ""
  for selection in items {
    out = out + selection.name + " = \"" + selection.version + "\"\n"
  }
  out
}
