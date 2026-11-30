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
  let version = match parse(body) {
    Ok(v) => v
    Err(_) => match parse_core_components(body) {
      Ok(parts) => make_core(parts[0], parts[1], parts[2])
      Err(e) => return Err(e)
    }
  }
  let single : Array[Comparator] = []
  single.push(comparator(op, version))
  Ok(single)
}

fn caret_range(parts : Array[String]) -> Result[Array[Comparator], String] {
  let major = parts[0]
  let minor = parts[1]
  let patch = parts[2]
  let lower = make_core(major, minor, patch)
  let upper = if major != "0" {
    make_core(increment_decimal(major), "0", "0")
  } else if minor != "0" {
    make_core("0", increment_decimal(minor), "0")
  } else {
    make_core("0", "0", increment_decimal(patch))
  }
  let result : Array[Comparator] = []
  result.push(comparator(">=", lower))
  result.push(comparator("<", upper))
  Ok(result)
}

fn tilde_range(parts : Array[String]) -> Result[Array[Comparator], String] {
  let lower = make_core(parts[0], parts[1], parts[2])
  let upper = make_core(parts[0], increment_decimal(parts[1]), "0")
  let result : Array[Comparator] = []
  result.push(comparator(">=", lower))
  result.push(comparator("<", upper))
  Ok(result)
}

fn plain_range(text : String) -> Result[Array[Comparator], String] {
  if text == "*" || text == "x" || text == "X" {
    return Ok([])
  }
  let parts = match parse_core_components(text) {
    Ok(p) => p
    Err(e) => return Err(e)
  }
  // A complete, prerelease-free version used without an operator is an exact
  // pin. A partial version is a range over its missing components.
  if split_char(text, '.').length() == 3 && !text.contains("-") && !text.contains("+") {
    let single : Array[Comparator] = []
    single.push(comparator("=", make_core(parts[0], parts[1], parts[2])))
    return Ok(single)
  }
  let raw = split_char(text, '.')
  let segment_count = raw.length()
  // "1.x" must span the whole major series, just like "1": a wildcard minor
  // is not a concrete zero, so the upper bound has to advance the major.
  let wildcard_minor = segment_count > 1 && is_wildcard(raw[1])
  let upper = if segment_count == 1 || wildcard_minor {
    make_core(increment_decimal(parts[0]), "0", "0")
  } else {
    make_core(parts[0], increment_decimal(parts[1]), "0")
  }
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
      match parse_core_components(body) {
        Ok(parts) => caret_range(parts)
        Err(e) => Err(e)
      }
    }
    "~" => {
      match parse_core_components(body) {
        Ok(parts) => tilde_range(parts)
        Err(e) => Err(e)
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
  let result : Array[Comparator] = []
  result.push(comparator(">=", lower))
  result.push(comparator("<=", upper))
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

/// Return true when `version` satisfies at least one alternative of `range`.
pub fn satisfies(range : Range, version : Version) -> Bool {
  for group in range.groups {
    let mut all = true
    for c in group {
      if !comparator_matches(c, version) {
        all = false
      }
    }
    if all {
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
