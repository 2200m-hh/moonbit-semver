// Version transformation helpers built on top of the immutable `Version`
// value returned by `parse`. Every function returns a fresh value; no input
// is mutated, which keeps the helpers safe to use in cached dependency state.
//
// Numeric components are incremented as strings. This matters for versions
// beyond Int range: a project that pins "999999999999999999999.0.0" must be
// able to bump it without overflow or loss of precision.

/// Increment the major component and reset minor, patch and all identifiers.
pub fn bump_major(v : Version) -> Version {
  Version::{
    major: increment_decimal(v.major),
    minor: "0",
    patch: "0",
    pre: [],
    build: [],
  }
}

/// Increment the minor component and reset patch and all identifiers.
pub fn bump_minor(v : Version) -> Version {
  Version::{
    major: v.major,
    minor: increment_decimal(v.minor),
    patch: "0",
    pre: [],
    build: [],
  }
}

/// Increment the patch component and drop prerelease and build identifiers.
pub fn bump_patch(v : Version) -> Version {
  Version::{
    major: v.major,
    minor: v.minor,
    patch: increment_decimal(v.patch),
    pre: [],
    build: [],
  }
}

/// Replace the prerelease identifiers. An empty string clears them.
pub fn with_prerelease(v : Version, text : String) -> Result[Version, String] {
  if text.length() == 0 {
    return Ok(without_prerelease(v))
  }
  match parse_identifiers(text, true) {
    Ok(ids) => {
      Ok(Version::{
        major: v.major,
        minor: v.minor,
        patch: v.patch,
        pre: ids,
        build: v.build,
      })
    }
    Err(e) => Err("invalid prerelease: " + e)
  }
}

/// Remove prerelease identifiers while preserving build metadata.
pub fn without_prerelease(v : Version) -> Version {
  Version::{
    major: v.major,
    minor: v.minor,
    patch: v.patch,
    pre: [],
    build: v.build,
  }
}

/// Replace build metadata. Build identifiers may contain leading zeros.
pub fn with_build(v : Version, text : String) -> Result[Version, String] {
  if text.length() == 0 {
    return Ok(without_build(v))
  }
  match parse_identifiers(text, false) {
    Ok(ids) => {
      Ok(Version::{
        major: v.major,
        minor: v.minor,
        patch: v.patch,
        pre: v.pre,
        build: ids,
      })
    }
    Err(e) => Err("invalid build metadata: " + e)
  }
}

/// Remove build metadata while preserving prerelease identifiers.
pub fn without_build(v : Version) -> Version {
  Version::{
    major: v.major,
    minor: v.minor,
    patch: v.patch,
    pre: v.pre,
    build: [],
  }
}

/// Promote a prerelease to its final release, leaving a release unchanged.
pub fn release(v : Version) -> Version {
  without_prerelease(v)
}

/// Return true when the version carries a prerelease suffix.
pub fn is_prerelease(v : Version) -> Bool {
  v.pre.length() > 0
}

/// Return true when the version carries build metadata.
pub fn has_build(v : Version) -> Bool {
  v.build.length() > 0
}

/// Render only the major.minor.patch core, without suffixes.
pub fn core_string(v : Version) -> String {
  "\{v.major}.\{v.minor}.\{v.patch}"
}

/// Advance the numeric tail of a prerelease, e.g. alpha.1 becomes alpha.2.
/// If the tail is absent, the supplied label is appended with identifier 1.
pub fn next_prerelease(v : Version, label : String) -> Result[Version, String] {
  if label.length() == 0 {
    return Err("prerelease label must not be empty")
  }
  match parse_identifiers(label, true) {
    Err(e) => Err("invalid prerelease label: " + e)
    Ok(ids) => {
      let next = ids
      let last = next.length() - 1
      let tail = next[last]
      if is_all_digits(tail) {
        next[last] = increment_decimal(tail)
      } else {
        next.push("1")
      }
      Ok(Version::{
        major: v.major,
        minor: v.minor,
        patch: v.patch,
        pre: next,
        build: v.build,
      })
    }
  }
}

/// Structural equality includes build metadata. Use `compare` when SemVer
/// precedence equality is wanted instead.
pub fn structurally_equal(a : Version, b : Version) -> Bool {
  a == b
}

/// Parse a version and return its canonical string form. This normalises a
/// valid input into exactly the representation `to_string` would emit.
pub fn canonicalize(text : String) -> Result[String, String] {
  match parse(text) {
    Ok(v) => Ok(to_string(v))
    Err(e) => Err(e)
  }
}

/// Parse a version, apply a bump kind, and render the result.
/// Accepted kinds are "major", "minor", "patch" and "release".
pub fn bump_text(text : String, kind : String) -> Result[String, String] {
  let v = match parse(text) {
    Ok(value) => value
    Err(e) => return Err(e)
  }
  match kind {
    "major" => Ok(to_string(bump_major(v)))
    "minor" => Ok(to_string(bump_minor(v)))
    "patch" => Ok(to_string(bump_patch(v)))
    "release" => Ok(to_string(release(v)))
    _ => Err("unknown bump kind: " + kind)
  }
}

/// Return the lower of two versions by SemVer precedence.
pub fn minimum(a : Version, b : Version) -> Version {
  if compare(a, b) <= 0 {
    a
  } else {
    b
  }
}

/// Return the higher of two versions by SemVer precedence.
pub fn maximum(a : Version, b : Version) -> Version {
  if compare(a, b) >= 0 {
    a
  } else {
    b
  }
}
