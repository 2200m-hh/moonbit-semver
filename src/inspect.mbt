// Collection helpers for version lists: sorting, filtering, grouping and
// reporting. These are useful for release notes and dependency audits, and
// they keep all comparisons in one place so precedence rules stay consistent
// with the core comparator.

/// Sort a list of versions by SemVer precedence, ascending. The input array
/// is not modified; a new array is returned.
pub fn sort_versions(versions : Array[Version]) -> Array[Version] {
  let sorted : Array[Version] = []
  for version in versions {
    sorted.push(version)
  }
  // Insertion sort keeps the implementation small and deterministic. Release
  // lists are short, so the quadratic worst case is not a practical concern.
  for index = 1; index < sorted.length(); index = index + 1 {
    let current = sorted[index]
    let mut cursor = index - 1
    while cursor >= 0 && compare(sorted[cursor], current) > 0 {
      sorted[cursor + 1] = sorted[cursor]
      cursor = cursor - 1
    }
    sorted[cursor + 1] = current
  }
  sorted
}

/// Return the lowest version, or None for an empty list.
pub fn find_min(versions : Array[Version]) -> Option[Version] {
  if versions.length() == 0 {
    return None
  }
  let sorted = sort_versions(versions)
  Some(sorted[0])
}

/// Return the highest version, or None for an empty list.
pub fn find_max(versions : Array[Version]) -> Option[Version] {
  if versions.length() == 0 {
    return None
  }
  let sorted = sort_versions(versions)
  Some(sorted[sorted.length() - 1])
}

/// Keep only versions that satisfy a parsed range.
pub fn filter_satisfying(versions : Array[Version], range : Range) -> Array[Version] {
  let result : Array[Version] = []
  for version in versions {
    if satisfies(range, version) {
      result.push(version)
    }
  }
  result
}

/// Parse a range string and filter versions by it.
pub fn filter_satisfying_text(versions : Array[Version], range_text : String) -> Result[Array[Version], String] {
  let range = match parse_range(range_text) {
    Ok(value) => value
    Err(e) => return Err(e)
  }
  Ok(filter_satisfying(versions, range))
}

/// Group versions by their major.minor.patch core. Build metadata and
/// prerelease suffixes do not split a group.
pub fn group_by_core(versions : Array[Version]) -> Array[Array[Version]] {
  let cores : Array[String] = []
  let groups : Array[Array[Version]] = []
  for version in versions {
    let core = core_string(version)
    let mut found = -1
    for index = 0; index < cores.length(); index = index + 1 {
      if cores[index] == core {
        found = index
      }
    }
    if found < 0 {
      cores.push(core)
      let group : Array[Version] = []
      group.push(version)
      groups.push(group)
    } else {
      groups[found].push(version)
    }
  }
  groups
}

/// Count versions that carry a prerelease suffix.
pub fn count_prereleases(versions : Array[Version]) -> Int {
  let mut count = 0
  for version in versions {
    if is_prerelease(version) {
      count = count + 1
    }
  }
  count
}

/// Count versions that carry build metadata.
pub fn count_with_build(versions : Array[Version]) -> Int {
  let mut count = 0
  for version in versions {
    if has_build(version) {
      count = count + 1
    }
  }
  count
}

/// Return true when two versions share SemVer precedence. Build metadata is
/// ignored, so "1.0.0+one" and "1.0.0+two" are duplicates here.
pub fn same_precedence(a : Version, b : Version) -> Bool {
  compare(a, b) == 0
}

/// Detect duplicate precedence entries in a version list.
pub fn has_duplicates(versions : Array[Version]) -> Bool {
  for i = 0; i < versions.length(); i = i + 1 {
    for j = i + 1; j < versions.length(); j = j + 1 {
      if same_precedence(versions[i], versions[j]) {
        return true
      }
    }
  }
  false
}

/// Remove entries with duplicate precedence, keeping the first occurrence.
pub fn deduplicate(versions : Array[Version]) -> Array[Version] {
  let result : Array[Version] = []
  for version in versions {
    let mut seen = false
    for existing in result {
      if same_precedence(existing, version) {
        seen = true
      }
    }
    if !seen {
      result.push(version)
    }
  }
  result
}

/// Parse every string, or report the first invalid entry with its index.
pub fn validate_all(texts : Array[String]) -> Result[Array[Version], String] {
  let versions : Array[Version] = []
  for index = 0; index < texts.length(); index = index + 1 {
    match parse(texts[index]) {
      Ok(version) => versions.push(version)
      Err(e) => return Err("entry " + index.to_string() + ": " + e)
    }
  }
  Ok(versions)
}

/// Compare the sign of each adjacent pair in a version list. A result of -1
/// means the list is strictly ascending, 1 strictly descending.
pub fn monotonic_direction(versions : Array[Version]) -> Int {
  if versions.length() < 2 {
    return 0
  }
  let first = compare(versions[0], versions[1])
  for index = 1; index < versions.length() - 1; index = index + 1 {
    let step = compare(versions[index], versions[index + 1])
    if step == 0 {
      return 0
    }
    if step != first {
      return 0
    }
  }
  first
}

/// Render a concise, stable description of one version.
pub fn version_summary(v : Version) -> String {
  let mut out = core_string(v)
  if is_prerelease(v) {
    out = out + " (prerelease: " + join_with(v.pre, ".") + ")"
  }
  if has_build(v) {
    out = out + " (build: " + join_with(v.build, ".") + ")"
  }
  out
}

/// Render one version per line, in the given order.
pub fn format_versions(versions : Array[Version]) -> String {
  let mut out = ""
  for version in versions {
    if out.length() > 0 {
      out = out + "\n"
    }
    out = out + version_summary(version)
  }
  out
}
