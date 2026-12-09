// Tests for the range, bump, inspect and format modules. Expectations are
// derived from SemVer 2.0.0 precedence and the documented range semantics.

fn ver(text : String) -> @moonbit-semver.Version {
  @moonbit-semver.parse(text).unwrap()
}

fn ok_range(text : String) -> @moonbit-semver.Range {
  @moonbit-semver.parse_range(text).unwrap()
}

fn fits(range_text : String, version_text : String) -> Bool {
  @moonbit-semver.satisfies_text(range_text, version_text).unwrap()
}

test "comparator ranges use SemVer precedence" {
  assert_true(fits(">=1.2.3 <2.0.0", "1.9.9"))
  assert_true(fits(">=1.2.3 <2.0.0", "1.2.3"))
  assert_false(fits(">=1.2.3 <2.0.0", "2.0.0"))
  assert_false(fits(">=1.2.3 <2.0.0", "1.2.3-alpha"))
  assert_true(fits(">1.0.0", "1.0.1"))
  assert_false(fits(">1.0.0", "1.0.0+build"))
}

test "caret ranges stop at the leftmost non-zero component" {
  assert_true(fits("^1.2.3", "1.9.0"))
  assert_false(fits("^1.2.3", "2.0.0"))
  assert_true(fits("^0.2.3", "0.2.9"))
  assert_false(fits("^0.2.3", "0.3.0"))
  assert_true(fits("^0.0.3", "0.0.3"))
  assert_false(fits("^0.0.3", "0.0.4"))
}

test "tilde and partial versions" {
  assert_true(fits("~1.2.3", "1.2.9"))
  assert_false(fits("~1.2.3", "1.3.0"))
  assert_true(fits("1.2", "1.2.7"))
  assert_false(fits("1.2", "1.3.0"))
  assert_true(fits("1", "1.99.99"))
  assert_false(fits("1", "2.0.0"))
  assert_true(fits("1.2.3", "1.2.3"))
  assert_false(fits("1.2.3", "1.2.4"))
}

test "partial caret, tilde and comparator ranges name a whole series" {
  assert_eq(@moonbit-semver.range_to_string(ok_range("^0")), ">=0.0.0 <1.0.0-0")
  assert_eq(@moonbit-semver.range_to_string(ok_range("^0.0")), ">=0.0.0 <0.1.0-0")
  assert_eq(@moonbit-semver.range_to_string(ok_range("~1")), ">=1.0.0 <2.0.0-0")
  assert_eq(@moonbit-semver.range_to_string(ok_range(">1.2")), ">=1.3.0")
  assert_eq(@moonbit-semver.range_to_string(ok_range("<=1.2")), "<1.3.0-0")
  assert_eq(@moonbit-semver.range_to_string(ok_range("=1.2")), ">=1.2.0 <1.3.0-0")
  assert_eq(@moonbit-semver.range_to_string(ok_range("1.2.3 - 2.3")), ">=1.2.3 <2.4.0-0")
}

test "bare prerelease versions are exact pins" {
  assert_eq(@moonbit-semver.range_to_string(ok_range("1.2.3-beta")), "=1.2.3-beta")
  assert_true(fits("1.2.3-beta", "1.2.3-beta"))
  assert_false(fits("1.2.3-beta", "1.2.3-beta.1"))
}

test "prereleases need an opt-in comparator on the same core" {
  assert_false(fits(">=1.0.0", "1.5.0-beta"))
  assert_false(fits("*", "1.2.3-alpha"))
  assert_true(fits(">=1.2.3-alpha", "1.2.3-beta"))
  assert_false(fits(">=1.2.3-alpha", "1.2.4-beta"))
}

test "wildcard, hyphen and alternatives" {
  assert_true(fits("*", "99.0.0"))
  assert_true(fits("1.x", "1.7.0"))
  assert_false(fits("1.x", "2.0.0"))
  assert_true(fits("1.2.3 - 2.3.4", "2.0.0"))
  assert_false(fits("1.2.3 - 2.3.4", "2.3.5"))
  assert_true(fits("^1.0.0 || >=3.0.0", "1.5.0"))
  assert_false(fits("^1.0.0 || >=3.0.0", "2.0.0"))
  assert_true(fits("^1.0.0 || >=3.0.0", "3.1.0"))
}

test "range parsing rejects malformed input" {
  assert_true(@moonbit-semver.parse_range(">= nope") is Err(_))
  assert_true(@moonbit-semver.parse_range("1.2.3 - ") is Err(_))
  assert_true(@moonbit-semver.parse_range("||") is Err(_))
  assert_eq(@moonbit-semver.range_group_count(ok_range("^1.0.0 || >=3.0.0")), 2)
  assert_true(@moonbit-semver.range_to_string(ok_range("1.2.3")).length() > 0)
}

test "bump helpers produce canonical releases" {
  assert_eq(@moonbit-semver.to_string(@moonbit-semver.bump_major(ver("1.2.3-alpha+build"))), "2.0.0")
  assert_eq(@moonbit-semver.to_string(@moonbit-semver.bump_minor(ver("1.2.3-alpha"))), "1.3.0")
  assert_eq(@moonbit-semver.to_string(@moonbit-semver.bump_patch(ver("1.2.3"))), "1.2.4")
  assert_eq(@moonbit-semver.to_string(@moonbit-semver.release(ver("1.0.0-rc.1"))), "1.0.0")
}

test "bump handles unbounded numeric identifiers" {
  let huge = ver("999999999999999999999.0.0")
  assert_eq(@moonbit-semver.to_string(@moonbit-semver.bump_major(huge)), "1000000000000000000000.0.0")
  assert_true(@moonbit-semver.canonicalize("01.2.3") is Err(_))
}

test "prerelease and build transformations" {
  assert_eq(@moonbit-semver.to_string(@moonbit-semver.with_prerelease(ver("1.0.0"), "alpha.1").unwrap()), "1.0.0-alpha.1")
  assert_eq(@moonbit-semver.to_string(@moonbit-semver.with_build(ver("1.0.0-alpha"), "build.01").unwrap()), "1.0.0-alpha+build.01")
  assert_eq(@moonbit-semver.to_string(@moonbit-semver.without_prerelease(ver("1.0.0-alpha+build"))), "1.0.0+build")
  assert_eq(@moonbit-semver.to_string(@moonbit-semver.without_build(ver("1.0.0-alpha+build"))), "1.0.0-alpha")
  assert_eq(@moonbit-semver.to_string(@moonbit-semver.next_prerelease(ver("1.0.0-alpha.1"), "alpha.1").unwrap()), "1.0.0-alpha.2")
  assert_true(@moonbit-semver.with_prerelease(ver("1.0.0"), "alpha.01") is Err(_))
  assert_true(@moonbit-semver.is_prerelease(ver("1.0.0-rc.1")))
  assert_true(@moonbit-semver.has_build(ver("1.0.0+meta")))
  assert_eq(@moonbit-semver.core_string(ver("1.2.3-alpha+meta")), "1.2.3")
}

test "ordering helpers" {
  let list = [ver("1.0.0"), ver("2.0.0"), ver("1.0.0-alpha")]
  let sorted = @moonbit-semver.sort_versions(list)
  assert_eq(@moonbit-semver.to_string(sorted[0]), "1.0.0-alpha")
  assert_eq(@moonbit-semver.to_string(@moonbit-semver.find_min(list).unwrap()), "1.0.0-alpha")
  assert_eq(@moonbit-semver.to_string(@moonbit-semver.find_max(list).unwrap()), "2.0.0")
  assert_eq(@moonbit-semver.monotonic_direction(sorted), -1)
  assert_eq(@moonbit-semver.monotonic_direction([]), 0)
  assert_true(@moonbit-semver.structurally_equal(ver("1.0.0+a"), ver("1.0.0+a")))
  assert_false(@moonbit-semver.structurally_equal(ver("1.0.0+a"), ver("1.0.0+b")))
  assert_eq(@moonbit-semver.to_string(@moonbit-semver.minimum(ver("1.0.0"), ver("1.0.1"))), "1.0.0")
}

test "filtering and grouping" {
  let list = [ver("1.0.0"), ver("1.5.0"), ver("2.0.0"), ver("1.0.0-alpha")]
  let filtered = @moonbit-semver.filter_satisfying_text(list, ">=1.0.0 <2.0.0").unwrap()
  assert_eq(filtered.length(), 2)
  assert_eq(@moonbit-semver.group_by_core(list).length(), 3)
  assert_eq(@moonbit-semver.count_prereleases(list), 1)
  assert_eq(@moonbit-semver.count_with_build(list), 0)
  assert_true(@moonbit-semver.has_duplicates([ver("1.0.0+a"), ver("1.0.0+b")]))
  assert_eq(@moonbit-semver.deduplicate([ver("1.0.0+a"), ver("1.0.0+b")]).length(), 1)
}

test "construction and rendering helpers" {
  assert_eq(@moonbit-semver.to_string(@moonbit-semver.from_components("1", "2", "3").unwrap()), "1.2.3")
  assert_eq(@moonbit-semver.to_string(@moonbit-semver.from_components_with("1", "2", "3", "rc.1", "build.7").unwrap()), "1.2.3-rc.1+build.7")
  assert_true(@moonbit-semver.from_components("01", "2", "3") is Err(_))
  assert_eq(@moonbit-semver.pad_left("7", 3), "  7")
  assert_eq(@moonbit-semver.to_slug(ver("1.2.3-rc.1")), "v1.2.3-rc-1")
  assert_true(@moonbit-semver.to_json(ver("1.2.3")).contains("\"core\":\"1.2.3\""))
  assert_true(@moonbit-semver.version_summary(ver("1.0.0-alpha")).contains("prerelease"))
  assert_true(@moonbit-semver.format_versions([ver("1.0.0"), ver("2.0.0")]).contains("2.0.0"))
}

test "batch comparison and validation" {
  let pairs = [["1.0.0", "2.0.0"], ["2.0.0", "1.0.0"]]
  let orders = @moonbit-semver.compare_texts_batch(pairs).unwrap()
  assert_eq(orders[0], -1)
  assert_eq(orders[1], 1)
  assert_true(@moonbit-semver.compare_texts_batch([["1.0.0"]]) is Err(_))
  assert_eq(@moonbit-semver.validate_all(["1.0.0", "2.0.0"]).unwrap().length(), 2)
  assert_true(@moonbit-semver.validate_all(["1.0.0", "bad"]) is Err(_))
  assert_eq(@moonbit-semver.bump_text("1.2.3-rc.1", "patch").unwrap(), "1.2.4")
  assert_true(@moonbit-semver.bump_text("1.2.3", "unknown") is Err(_))
}
