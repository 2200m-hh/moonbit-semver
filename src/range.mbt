// SemVer range expressions, using the widely deployed comparator-range syntax.
//
// This module intentionally depends only on the core parser in version.mbt.
// It supports:
//   - comparator sets joined by whitespace: ">=1.2.3 <2.0.0"
//   - alternatives joined by "||": "^1.2.3 || >=2.0.0"
//   - caret and tilde ranges: "^1.2.3", "~0.4.5"
//   - partial / wildcard versions: "1", "1.2", "1.x", "*"
//   - hyphen ranges: "1.2.3 - 2.3.4"
//
// Precedence rules are delegated to `compare`, so build metadata never
// changes whether a version satisfies a range.

pub struct Comparator {
  op : String
  version : Version
}

pub struct Range {
  groups : Array[Array[Comparator]]
}

fn is_space_char(ch : String) -> Bool {
  ch == " " || ch == "\t" || ch == "\n" || ch == "\r" || ch == "\f"
}

fn trim(text : String) -> String {
  let mut start = 0
  let mut end = text.length()
  while start < end && is_space_char(text.unsafe_substring(start=start, end=start + 1)) {
    start = start + 1
  }
  while end > start && is_space_char(text.unsafe_substring(start=end - 1, end=end)) {
    end = end - 1
  }
  text.unsafe_substring(start=start, end=end)
}

fn split_text(text : String, sep : String) -> Array[String] {
  let parts : Array[String] = []
  let mut start = 0
  let mut index = 0
  let width = sep.length()
  while index + width <= text.length() {
    if text.unsafe_substring(start=index, end=index + width) == sep {
      parts.push(text.unsafe_substring(start=start, end=index))
      index = index + width
      start = index
    } else {
      index = index + 1
    }
  }
  parts.push(text.unsafe_substring(start=start, end=text.length()))
  parts
}

fn split_whitespace(text : String) -> Array[String] {
  let tokens : Array[String] = []
  let mut current = ""
  for index = 0; index < text.length(); index = index + 1 {
    let ch = text.unsafe_substring(start=index, end=index + 1)
    if is_space_char(ch) {
      if current.length() > 0 {
        tokens.push(current)
        current = ""
      }
    } else {
      current = current + ch
    }
  }
  if current.length() > 0 {
    tokens.push(current)
  }
  tokens
}

fn is_wildcard(text : String) -> Bool {
  text == "*" || text == "x" || text == "X"
}

// Increment a canonical decimal string without converting it to Int.
// SemVer numeric identifiers are unbounded, so an Int-based increment would
// overflow exactly for the large versions this library is designed to accept.
fn increment_decimal(text : String) -> String {
  let digits : Array[String] = []
  for index = 0; index < text.length(); index = index + 1 {
    digits.push(text.unsafe_substring(start=index, end=index + 1))
  }
  let mut carry = true
  let mut index = digits.length() - 1
  while index >= 0 && carry {
    let digit = digits[index]
    if digit == "0" {
      digits[index] = "1"
      carry = false
    } else if digit == "1" {
      digits[index] = "2"
      carry = false
    } else if digit == "2" {
      digits[index] = "3"
      carry = false
    } else if digit == "3" {
      digits[index] = "4"
      carry = false
    } else if digit == "4" {
      digits[index] = "5"
      carry = false
    } else if digit == "5" {
      digits[index] = "6"
      carry = false
    } else if digit == "6" {
      digits[index] = "7"
      carry = false
    } else if digit == "7" {
      digits[index] = "8"
      carry = false
    } else if digit == "8" {
      digits[index] = "9"
      carry = false
    } else if digit == "9" {
      digits[index] = "0"
    } else {
      return "1"
    }
    index = index - 1
  }
  let mut result = ""
  if carry {
    result = "1"
  }
  for digit in digits {
    result = result + digit
  }
  result
}

fn make_core(major : String, minor : String, patch : String) -> Version {
  Version::{ major: major, minor: minor, patch: patch, pre: [], build: [] }
}

// The `-0` prerelease is the conventional excluded upper sentinel: it sorts
// below every prerelease of the same core, so `<1.3.0-0` excludes 1.3.0-alpha
// while `<1.3.0` would include it.
fn make_upper(major : String, minor : String, patch : String) -> Version {
  let pre : Array[String] = []
  pre.push("0")
  Version::{ major: major, minor: minor, patch: patch, pre, build: [] }
}

fn parts_of_version(version : Version) -> Array[String] {
  let parts : Array[String] = []
  parts.push(version.major)
  parts.push(version.minor)
  parts.push(version.patch)
  parts
}

// The first version after the series named by a partial version.
// "1" -> 2.0.0, "1.2" -> 1.3.0, "1.2.x" -> 1.3.0, "1.x" -> 2.0.0.
fn next_series_start(parts : Array[String], raw : Array[String]) -> Version {
  if raw.length() <= 1 || (raw.length() >= 2 && is_wildcard(raw[1])) {
    make_core(increment_decimal(parts[0]), "0", "0")
  } else if raw.length() == 2 || (raw.length() >= 3 && is_wildcard(raw[2])) {
    make_core(parts[0], increment_decimal(parts[1]), "0")
  } else {
    make_core(parts[0], parts[1], increment_decimal(parts[2]))
  }
}

fn next_series_upper(parts : Array[String], raw : Array[String]) -> Version {
  if raw.length() <= 1 || (raw.length() >= 2 && is_wildcard(raw[1])) {
    make_upper(increment_decimal(parts[0]), "0", "0")
  } else if raw.length() == 2 || (raw.length() >= 3 && is_wildcard(raw[2])) {
    make_upper(parts[0], increment_decimal(parts[1]), "0")
  } else {
    make_upper(parts[0], parts[1], increment_decimal(parts[2]))
  }
}

// Parse one to three dot-separated components. Missing or wildcard
// components become "0" so that partial versions can be expanded into a
// concrete lower bound later.
fn parse_core_components(text : String) -> Result[Array[String], String] {
  let parts = split_char(text, '.')
  if parts.length() > 3 {
    return Err("version core has more than three components: " + text)
  }
  let result : Array[String] = []
  for part in parts {
    if part.length() == 0 {
      return Err("empty component in: " + text)
    }
    if is_wildcard(part) {
      result.push("0")
    } else {
      match parse_uint(part) {
        Ok(value) => result.push(value)
        Err(e) => return Err(e)
      }
    }
  }
  while result.length() < 3 {
    result.push("0")
  }
  Ok(result)
}

fn parse_bound(text : String) -> Result[Version, String] {
  let body = if text.has_prefix("v") {
    text.unsafe_substring(start=1, end=text.length())
  } else {
    text
  }
  if body.length() == 0 {
    return Err("empty version bound")
  }
  match parse(body) {
    Ok(v) => Ok(v)
    Err(_) => {
      match parse_core_components(body) {
        Ok(parts) => Ok(make_core(parts[0], parts[1], parts[2]))
        Err(e) => Err(e)
      }
    }
  }
}

fn comparator(op : String, version : Version) -> Comparator {
  Comparator::{ op: op, version: version }
}

fn explicit_comparator(op : String, body : String) -> Result[Array[Comparator], String] {
  let raw = split_char(body, '.')
  let parsed = parse(body)
  let result : Array[Comparator] = []
  match parsed {
    Ok(version) => {
      // A complete version, including prerelease/build metadata, is used as
      // written.
      result.push(comparator(op, version))
      Ok(result)
    }
    Err(_) => {
      let parts = match parse_core_components(body) {
        Ok(p) => p
        Err(e) => return Err(e)
      }
      let lower = make_core(parts[0], parts[1], parts[2])
      let upper = next_series_start(parts, raw)
      let upper_exclusive = next_series_upper(parts, raw)
      // Partial versions in a comparator refer to the whole named series:
      // ">1.2" means ">=1.3.0", "<=1.2" means "<1.3.0", "=1.2" means 1.2.x.
      match op {
        ">=" => result.push(comparator(">=", lower))
        ">" => result.push(comparator(">=", upper))
        "<" => result.push(comparator("<", make_upper(parts[0], parts[1], parts[2])))
        "<=" => result.push(comparator("<", upper_exclusive))
        "=" => {
          result.push(comparator(">=", lower))
          result.push(comparator("<", upper_exclusive))
        }
        _ => return Err("unknown comparator: " + op)
      }
      Ok(result)
    }
  }
}

fn caret_range(
  parts : Array[String],
  raw : Array[String],
  lower : Version,
) -> Result[Array[Comparator], String] {
  let major = parts[0]
  let minor = parts[1]
  // Caret keeps the left-most non-zero component fixed. A bare "^0" therefore
  // spans 0.x, "^0.0" spans 0.0.x, and only "^0.0.3" stops at 0.0.4.
  let upper = if major != "0" {
    make_upper(increment_decimal(major), "0", "0")
  } else if raw.length() == 1 || (raw.length() >= 2 && is_wildcard(raw[1])) {
    make_upper("1", "0", "0")
  } else if minor != "0" {
    make_upper("0", increment_decimal(minor), "0")
  } else if raw.length() == 2 || (raw.length() >= 3 && is_wildcard(raw[2])) {
    make_upper("0", "1", "0")
  } else {
    make_upper("0", "0", increment_decimal(parts[2]))
  }
  let result : Array[Comparator] = []
  result.push(comparator(">=", lower))
  result.push(comparator("<", upper))
  Ok(result)
}

fn tilde_range(
  parts : Array[String],
  raw : Array[String],
  lower : Version,
) -> Result[Array[Comparator], String] {
  // Tilde allows patch changes when a minor is specified, and any minor when
  // only the major is specified: "~1" is 1.x, "~1.2" is 1.2.x.
  let upper = if raw.length() == 1 || (raw.length() >= 2 && is_wildcard(raw[1])) {
    make_upper(increment_decimal(parts[0]), "0", "0")
  } else {
    make_upper(parts[0], increment_decimal(parts[1]), "0")
  }
  let result : Array[Comparator] = []
  result.push(comparator(">=", lower))
  result.push(comparator("<", upper))
  Ok(result)
}

fn plain_range(text : String) -> Result[Array[Comparator], String] {
  if text == "*" || text == "x" || text == "X" {
    return Ok([])
  }
  // A complete version, including prerelease and build metadata, is an exact
  // pin. Partial and wildcard versions fall through to range expansion.
  match parse(text) {
    Ok(version) => {
      let single : Array[Comparator] = []
      single.push(comparator("=", version))
      return Ok(single)
    }
    Err(_) => ()
  }
  let parts = match parse_core_components(text) {
    Ok(p) => p
    Err(e) => return Err(e)
  }
  let raw = split_char(text, '.')
  // "1.x" must span the whole major series, just like "1": a wildcard minor
  // is not a concrete zero, so the upper bound has to advance the major.
  let upper = next_series_upper(parts, raw)
  let result : Array[Comparator] = []
  result.push(comparator(">=", make_core(parts[0], parts[1], parts[2])))
  result.push(comparator("<", upper))
  Ok(result)
}

fn expand_term(text : String) -> Result[Array[Comparator], String] {
  let term = if text.has_prefix("v") {
    text.unsafe_substring(start=1, end=text.length())
  } else {
    text
  }
  if term.length() == 0 || is_wildcard(term) {
    return Ok([])
  }
  let op = if term.has_prefix(">=") {
    ">="
  } else if term.has_prefix("<=") {
    "<="
  } else if term.has_prefix(">") {
    ">"
  } else if term.has_prefix("<") {
    "<"
  } else if term.has_prefix("=") {
    "="
  } else if term.has_prefix("^") {
    "^"
  } else if term.has_prefix("~") {
    "~"
  } else {
    ""
  }
  let body = if op.length() == 0 {
    term
  } else {
    term.unsafe_substring(start=op.length(), end=term.length())
  }
  if body.length() == 0 {
    return Err("missing version after operator in: " + term)
  }
  match op {
    "^" => {
      let raw = split_char(body, '.')
      match parse(body) {
        Ok(version) => caret_range(parts_of_version(version), raw, version)
        Err(_) => {
          match parse_core_components(body) {
            Ok(parts) => {
              caret_range(parts, raw, make_core(parts[0], parts[1], parts[2]))
            }
            Err(e) => Err(e)
          }
        }
      }
    }
    "~" => {
      let raw = split_char(body, '.')
      match parse(body) {
        Ok(version) => tilde_range(parts_of_version(version), raw, version)
        Err(_) => {
          match parse_core_components(body) {
            Ok(parts) => {
              tilde_range(parts, raw, make_core(parts[0], parts[1], parts[2]))
            }
            Err(e) => Err(e)
          }
        }
      }
    }
    "=" | ">" | ">=" | "<" | "<=" => explicit_comparator(op, body)
    _ => plain_range(term)
  }
}

fn hyphen_range(left : String, right : String) -> Result[Array[Comparator], String] {
  let lower = match parse_bound(left) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let upper = match parse_bound(right) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let body = if right.has_prefix("v") {
    right.unsafe_substring(start=1, end=right.length())
  } else {
    right
  }
  // A partial right endpoint includes the whole named series: "1.2.3 - 2.3"
  // stops before 2.4.0, while an explicit "2.3.4" is inclusive.
  let upper_comparator = match parse(body) {
    Ok(_) => comparator("<=", upper)
    Err(_) => {
      let parts = match parse_core_components(body) {
        Ok(p) => p
        Err(e) => return Err(e)
      }
      comparator("<", next_series_upper(parts, split_char(body, '.')))
    }
  }
  let result : Array[Comparator] = []
  result.push(comparator(">=", lower))
  result.push(upper_comparator)
  Ok(result)
}

fn expand_group(text : String) -> Result[Array[Comparator], String] {
  let group = trim(text)
  if group.length() == 0 {
    return Err("empty range group")
  }
  let hyphen = split_text(group, " - ")
  if hyphen.length() > 1 {
    if hyphen.length() != 2 {
      return Err("malformed hyphen range: " + group)
    }
    return hyphen_range(trim(hyphen[0]), trim(hyphen[1]))
  }
  let tokens = split_whitespace(group)
  let result : Array[Comparator] = []
  for token in tokens {
    match expand_term(token) {
      Ok(list) => {
        for item in list {
          result.push(item)
        }
      }
      Err(e) => return Err(e)
    }
  }
  Ok(result)
}

/// Parse a range expression. Alternatives are OR-ed, comparators inside one
/// alternative are AND-ed. An empty alternative is rejected.
pub fn parse_range(text : String) -> Result[Range, String] {
  let pieces = split_text(text, "||")
  let groups : Array[Array[Comparator]] = []
  for piece in pieces {
    match expand_group(piece) {
      Ok(group) => groups.push(group)
      Err(e) => return Err(e)
    }
  }
  Ok(Range::{ groups: groups })
}

fn comparator_matches(c : Comparator, version : Version) -> Bool {
  let order = compare(version, c.version)
  match c.op {
    "=" => order == 0
    ">" => order > 0
    ">=" => order >= 0
    "<" => order < 0
    "<=" => order <= 0
    _ => false
  }
}

fn same_core_version(a : Version, b : Version) -> Bool {
  a.major == b.major && a.minor == b.minor && a.patch == b.patch
}

// npm-style prerelease opt-in: a prerelease version is admitted only when the
// comparator set contains a comparator on the same major.minor.patch that is
// itself a prerelease. This keeps `>=1.0.0` from silently accepting betas.
fn group_allows_prerelease(group : Array[Comparator], version : Version) -> Bool {
  if version.pre.length() == 0 {
    return true
  }
  let mut allowed = false
  for c in group {
    if c.version.pre.length() > 0 && same_core_version(c.version, version) {
      allowed = true
    }
  }
  allowed
}

/// Return true when `version` satisfies at least one alternative of `range`.
pub fn satisfies(range : Range, version : Version) -> Bool {
  for group in range.groups {
    let mut all = true
    for c in group {
      if !comparator_matches(c, version) {
        all = false
      }
    }
    if all && group_allows_prerelease(group, version) {
      return true
    }
  }
  false
}

/// Convenience helper: parse both strings and evaluate membership.
pub fn satisfies_text(range_text : String, version_text : String) -> Result[Bool, String] {
  let range = match parse_range(range_text) {
    Ok(r) => r
    Err(e) => return Err("range: " + e)
  }
  let version = match parse(version_text) {
    Ok(v) => v
    Err(e) => return Err("version: " + e)
  }
  Ok(satisfies(range, version))
}

fn comparator_to_string(c : Comparator) -> String {
  c.op + to_string(c.version)
}

fn group_to_string(group : Array[Comparator]) -> String {
  if group.length() == 0 {
    return "*"
  }
  let mut out = ""
  for index = 0; index < group.length(); index = index + 1 {
    if index > 0 {
      out = out + " "
    }
    out = out + comparator_to_string(group[index])
  }
  out
}

/// Render a parsed range in its canonical comparator form.
pub fn range_to_string(range : Range) -> String {
  let mut out = ""
  for index = 0; index < range.groups.length(); index = index + 1 {
    if index > 0 {
      out = out + " || "
    }
    out = out + group_to_string(range.groups[index])
  }
  out
}

/// Number of alternatives in a parsed range.
pub fn range_group_count(range : Range) -> Int {
  range.groups.length()
}
