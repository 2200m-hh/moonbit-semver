///|
fn range_of(text : String) -> @moonbit-semver.Range raise {
  match @moonbit-semver.parse_range(text) {
    Ok(range) => range
    Err(message) => fail("parse_range failed: " + message)
  }
}

///|
test "range intersection keeps the stronger lower and upper bounds" {
  let left = range_of("^1.2.3")
  let right = range_of(">=1.5.0")
  let common = @moonbit-semver.intersect(left, right)
  assert_eq(@moonbit-semver.algebra_to_string(common), ">=1.5.0 <2.0.0-0")
}

///|
test "range intersection of different majors is empty" {
  let common = @moonbit-semver.intersect(range_of("^1.2.3"), range_of("^2.0.0"))
  assert_true(@moonbit-semver.is_empty_range(common))
  assert_eq(@moonbit-semver.algebra_to_string(common), "empty")
}

///|
test "range intersection with an open upper bound" {
  let common = @moonbit-semver.intersect(
    range_of(">=1.0.0 <2.0.0"),
    range_of(">=1.5.0 <3.0.0"),
  )
  assert_eq(@moonbit-semver.algebra_to_string(common), ">=1.5.0 <2.0.0")
}

///|
test "range intersection with an exact pin" {
  let common = @moonbit-semver.intersect(
    range_of("=1.2.3"),
    range_of(">=1.2.3"),
  )
  assert_eq(@moonbit-semver.algebra_to_string(common), ">=1.2.3 <=1.2.3")
}

///|
test "wildcard intersects with a concrete range" {
  let common = @moonbit-semver.intersect(range_of("*"), range_of("^1.2.3"))
  assert_eq(@moonbit-semver.algebra_to_string(common), ">=1.2.3 <2.0.0-0")
}

///|
test "disjoint open and closed bounds do not overlap" {
  assert_false(
    @moonbit-semver.overlaps(range_of(">1.0.0"), range_of("<=1.0.0")),
  )
  assert_true(@moonbit-semver.overlaps(range_of(">1.0.0"), range_of(">=1.0.0")))
}

///|
test "subset handles lower and upper containment" {
  assert_true(@moonbit-semver.subset(range_of("^1.2.3"), range_of(">=1.0.0")))
  assert_false(@moonbit-semver.subset(range_of("^1.2.3"), range_of("^1.2.4")))
  assert_true(
    @moonbit-semver.subset(range_of("=1.2.3"), range_of(">=1.2.3 <2.0.0-0")),
  )
}

///|
test "equivalent ranges compare in both directions" {
  assert_true(
    @moonbit-semver.equivalent(range_of("^1.2.3"), range_of(">=1.2.3 <2.0.0-0")),
  )
}

///|
test "explain reports overlap and emptiness" {
  let overlap = @moonbit-semver.explain(range_of("^1.2.3"), range_of(">=1.5.0"))
  assert_true(overlap.contains("overlap: >=1.5.0 <2.0.0-0"))
  let empty = @moonbit-semver.explain(range_of("^1.2.3"), range_of("^2.0.0"))
  assert_true(empty.contains("disjoint"))
}

///|
test "wildcard patch expands to the whole minor series" {
  assert_eq(@moonbit-semver.algebra_to_string(range_of("1.2.x")), ">=1.2.0 <1.3.0-0")
  assert_eq(@moonbit-semver.algebra_to_string(range_of("1.2.*")), ">=1.2.0 <1.3.0-0")
  assert_eq(@moonbit-semver.algebra_to_string(range_of("1.x.x")), ">=1.0.0 <2.0.0-0")
}

///|
test "wildcard ranges intersect by series, not by a fake exact pin" {
  let common = @moonbit-semver.intersect(range_of("1.2.x"), range_of("^1.2.3"))
  assert_eq(@moonbit-semver.algebra_to_string(common), ">=1.2.3 <1.3.0-0")
  assert_true(@moonbit-semver.overlaps(range_of("1.2.x"), range_of("1.2.7")))
  let nested = @moonbit-semver.intersect(range_of("1.x.x"), range_of("1.2"))
  assert_eq(@moonbit-semver.algebra_to_string(nested), ">=1.2.0 <1.3.0-0")
}

///|
test "unbounded inner ranges are not contained by bounded outer ranges" {
  assert_false(@moonbit-semver.subset(range_of(">=2.0.0"), range_of("1")))
  assert_false(@moonbit-semver.subset(range_of("*"), range_of("1")))
  assert_true(@moonbit-semver.subset(range_of("1"), range_of("*")))
}
