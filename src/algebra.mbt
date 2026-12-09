// Range algebra: turn comparator groups into intervals, then answer questions
// that a single `satisfies` call cannot answer:
//
//   - do two ranges overlap?
//   - what is their intersection?
//   - is one range contained in another?
//
// The parser and the SemVer precedence rules stay in version.mbt / range.mbt.
// This module only combines bounds; it does not add a second parser.

///|
priv struct Bound {
  version : Version
  inclusive : Bool
}

///|
priv struct Interval {
  mut lower : Bound?
  mut upper : Bound?
}

///|
fn combine_lower(current : Bound?, next : Bound) -> Bound {
  match current {
    None => next
    Some(existing) => {
      let order = compare(next.version, existing.version)
      if order > 0 {
        next
      } else if order < 0 {
        existing
      } else {
        Bound::{
          version: existing.version,
          inclusive: existing.inclusive && next.inclusive,
        }
      }
    }
  }
}

///|
fn combine_upper(current : Bound?, next : Bound) -> Bound {
  match current {
    None => next
    Some(existing) => {
      let order = compare(next.version, existing.version)
      if order < 0 {
        next
      } else if order > 0 {
        existing
      } else {
        Bound::{
          version: existing.version,
          inclusive: existing.inclusive && next.inclusive,
        }
      }
    }
  }
}

///|
fn interval_of_group(group : Array[Comparator]) -> Interval {
  let interval = Interval::{ lower: None, upper: None, }
  for comparator in group {
    match comparator.op {
      "=" => {
        let bound = Bound::{ version: comparator.version, inclusive: true, }
        interval.lower = Some(combine_lower(interval.lower, bound))
        interval.upper = Some(combine_upper(interval.upper, bound))
      }
      ">=" => {
        let bound = Bound::{ version: comparator.version, inclusive: true, }
        interval.lower = Some(combine_lower(interval.lower, bound))
      }
      ">" => {
        let bound = Bound::{ version: comparator.version, inclusive: false, }
        interval.lower = Some(combine_lower(interval.lower, bound))
      }
      "<=" => {
        let bound = Bound::{ version: comparator.version, inclusive: true, }
        interval.upper = Some(combine_upper(interval.upper, bound))
      }
      "<" => {
        let bound = Bound::{ version: comparator.version, inclusive: false, }
        interval.upper = Some(combine_upper(interval.upper, bound))
      }
      _ => ()
    }
  }
  interval
}

///|
fn interval_is_empty(interval : Interval) -> Bool {
  match (interval.lower, interval.upper) {
    (Some(lower), Some(upper)) => {
      let order = compare(lower.version, upper.version)
      order > 0 || (order == 0 && !(lower.inclusive && upper.inclusive))
    }
    _ => false
  }
}

///|
fn intersect_intervals(left : Interval, right : Interval) -> Interval {
  let lower = match (left.lower, right.lower) {
    (Some(a), Some(b)) => Some(combine_lower(Some(a), b))
    (Some(a), None) => Some(a)
    (None, Some(b)) => Some(b)
    (None, None) => None
  }
  let upper = match (left.upper, right.upper) {
    (Some(a), Some(b)) => Some(combine_upper(Some(a), b))
    (Some(a), None) => Some(a)
    (None, Some(b)) => Some(b)
    (None, None) => None
  }
  Interval::{ lower, upper, }
}

///|
fn interval_contains(outer : Interval, inner : Interval) -> Bool {
  if interval_is_empty(inner) {
    return true
  }
  let lower_ok = match (outer.lower, inner.lower) {
    (None, _) => true
    // An inner range that starts at -infinity is not contained in an outer
    // range that has a finite lower bound.
    (Some(_), None) => false
    (Some(a), Some(b)) => {
      let order = compare(a.version, b.version)
      order < 0 || (order == 0 && (a.inclusive || !b.inclusive))
    }
  }
  if !lower_ok {
    return false
  }
  let upper_ok = match (outer.upper, inner.upper) {
    (None, _) => true
    // Likewise, an inner range that extends to +infinity escapes any finite
    // upper bound of the outer range.
    (Some(_), None) => false
    (Some(a), Some(b)) => {
      let order = compare(a.version, b.version)
      order > 0 || (order == 0 && (a.inclusive || !b.inclusive))
    }
  }
  upper_ok
}

///|
fn interval_to_group(interval : Interval) -> Array[Comparator] {
  let group : Array[Comparator] = []
  match interval.lower {
    Some(bound) =>
      group.push(Comparator::{
        op: if bound.inclusive {
          ">="
        } else {
          ">"
        },
        version: bound.version,
      })
    None => ()
  }
  match interval.upper {
    Some(bound) =>
      group.push(Comparator::{
        op: if bound.inclusive {
          "<="
        } else {
          "<"
        },
        version: bound.version,
      })
    None => ()
  }
  group
}

///|
fn group_is_empty(group : Array[Comparator]) -> Bool {
  interval_is_empty(interval_of_group(group))
}

///|
fn group_to_text(group : Array[Comparator]) -> String {
  if group.length() == 0 {
    return "*"
  }
  let mut out = ""
  for index = 0; index < group.length(); index = index + 1 {
    if index > 0 {
      out = out + " "
    }
    let comparator = group[index]
    out = out + comparator.op + to_string(comparator.version)
  }
  out
}

///|
/// Render a range after algebra. An empty range is `empty`; an unconstrained
/// group is `*`; other groups stay in canonical comparator form.
pub fn algebra_to_string(range : Range) -> String {
  if range.groups.length() == 0 {
    return "empty"
  }
  let mut out = ""
  for index = 0; index < range.groups.length(); index = index + 1 {
    if index > 0 {
      out = out + " || "
    }
    out = out + group_to_text(range.groups[index])
  }
  out
}

///|
/// True when the range admits no version at all.
pub fn is_empty_range(range : Range) -> Bool {
  if range.groups.length() == 0 {
    return true
  }
  for group in range.groups {
    if !group_is_empty(group) {
      return false
    }
  }
  true
}

///|
/// Intersect two ranges. The result is the DNF of pairwise group intersections;
/// empty intersections are dropped.
pub fn intersect(left : Range, right : Range) -> Range {
  let groups : Array[Array[Comparator]] = []
  for left_group in left.groups {
    for right_group in right.groups {
      let interval = intersect_intervals(
        interval_of_group(left_group),
        interval_of_group(right_group),
      )
      if !interval_is_empty(interval) {
        groups.push(interval_to_group(interval))
      }
    }
  }
  Range::{ groups, }
}

///|
/// True when at least one version satisfies both ranges.
pub fn overlaps(left : Range, right : Range) -> Bool {
  !is_empty_range(intersect(left, right))
}

///|
/// Conservative containment: every left group must be covered by one right
/// group. For a union of adjacent right intervals this may return false even
/// when the union covers the left range; it never returns a false positive.
pub fn subset(left : Range, right : Range) -> Bool {
  for left_group in left.groups {
    let inner = interval_of_group(left_group)
    if interval_is_empty(inner) {
      continue
    }
    let mut covered = false
    for right_group in right.groups {
      if interval_contains(interval_of_group(right_group), inner) {
        covered = true
      }
    }
    if !covered {
      return false
    }
  }
  true
}

///|
/// True when both ranges describe the same set (conservative, same caveat as
/// `subset` for multi-interval unions).
pub fn equivalent(left : Range, right : Range) -> Bool {
  subset(left, right) && subset(right, left)
}

///|
/// Human-readable answer for a pair of ranges. Used by the CLI and by the
/// resolver's conflict diagnostics.
pub fn explain(left : Range, right : Range) -> String {
  let common = intersect(left, right)
  if is_empty_range(common) {
    "disjoint: " +
    algebra_to_string(left) +
    "  ∩  " +
    algebra_to_string(right) +
    " = empty"
  } else {
    "overlap: " + algebra_to_string(common)
  }
}
