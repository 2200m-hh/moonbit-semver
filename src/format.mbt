// Rendering and construction helpers. These complement the parser: callers
// can build a Version from validated components, or render one for logs and
// machine-readable output, without hand-concatenating version strings.

/// Build a version from three numeric component strings.
pub fn from_components(major : String, minor : String, patch : String) -> Result[Version, String] {
  let m = match parse_uint(major) {
    Ok(value) => value
    Err(e) => return Err("major: " + e)
  }
  let n = match parse_uint(minor) {
    Ok(value) => value
    Err(e) => return Err("minor: " + e)
  }
  let p = match parse_uint(patch) {
    Ok(value) => value
    Err(e) => return Err("patch: " + e)
  }
  Ok(Version::{ major: m, minor: n, patch: p, pre: [], build: [] })
}

/// Build a version from components plus raw prerelease and build strings.
/// Each suffix is validated with the same rules used by `parse`.
pub fn from_components_with(
  major : String,
  minor : String,
  patch : String,
  pre : String,
  build : String,
) -> Result[Version, String] {
  let base = match from_components(major, minor, patch) {
    Ok(value) => value
    Err(e) => return Err(e)
  }
  let with_pre = if pre.length() == 0 {
    base
  } else {
    match with_prerelease(base, pre) {
      Ok(value) => value
      Err(e) => return Err(e)
    }
  }
  if build.length() == 0 {
    return Ok(with_pre)
  }
  match with_build(with_pre, build) {
    Ok(value) => Ok(value)
    Err(e) => Err(e)
  }
}

pub fn pad_left(text : String, width : Int) -> String {
  let mut out = ""
  let missing = width - text.length()
  for index = 0; index < missing; index = index + 1 {
    out = out + " "
  }
  out + text
}

fn pad_right(text : String, width : Int) -> String {
  let mut out = text
  let missing = width - text.length()
  for index = 0; index < missing; index = index + 1 {
    out = out + " "
  }
  out
}

/// Render versions as a three-column table: core, prerelease, build.
pub fn format_table(versions : Array[Version]) -> String {
  let mut core_width = 4
  let mut pre_width = 3
  let mut build_width = 4
  for version in versions {
    let core = core_string(version)
    if core.length() > core_width {
      core_width = core.length()
    }
    let pre = join_with(version.pre, ".")
    if pre.length() > pre_width {
      pre_width = pre.length()
    }
    let build = join_with(version.build, ".")
    if build.length() > build_width {
      build_width = build.length()
    }
  }
  let mut out = pad_right("core", core_width) + "  " + pad_right("pre", pre_width) + "  " + pad_right("build", build_width)
  for version in versions {
    out = out + "\n" + pad_right(core_string(version), core_width) + "  "
    out = out + pad_right(join_with(version.pre, "."), pre_width) + "  "
    out = out + pad_right(join_with(version.build, "."), build_width)
  }
  out
}

/// Render a version as a small JSON object with stable key order.
pub fn to_json(v : Version) -> String {
  let pre = join_with(v.pre, ",")
  let build = join_with(v.build, ",")
  "{\"core\":\"" + core_string(v) + "\",\"pre\":\"" + pre + "\",\"build\":\"" + build + "\"}"
}

/// Render a version as a filesystem- and URL-safe slug.
pub fn to_slug(v : Version) -> String {
  let mut out = "v" + core_string(v)
  if is_prerelease(v) {
    out = out + "-" + join_with(v.pre, "-")
  }
  out
}

/// Compare a batch of version-string pairs, reporting the offending entry.
pub fn compare_texts_batch(pairs : Array[Array[String]]) -> Result[Array[Int], String] {
  let results : Array[Int] = []
  for index = 0; index < pairs.length(); index = index + 1 {
    let pair = pairs[index]
    if pair.length() != 2 {
      return Err("entry " + index.to_string() + " must contain two strings")
    }
    match compare_text(pair[0], pair[1]) {
      Ok(order) => results.push(order)
      Err(e) => return Err("entry " + index.to_string() + ": " + e)
    }
  }
  Ok(results)
}
