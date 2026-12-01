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
