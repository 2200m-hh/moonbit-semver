// Tests for release compatibility and multi-constraint audit helpers.

fn audit_ver(text : String) -> @moonbit-semver.Version {
  @moonbit-semver.parse(text).unwrap()
}

test "classify change covers every transition kind" {
  let classify = @moonbit-semver.classify_change
  assert_eq(classify(audit_ver("1.2.3"), audit_ver("2.0.0")), "major")
  assert_eq(classify(audit_ver("1.2.3"), audit_ver("1.3.0")), "minor")
  assert_eq(classify(audit_ver("1.2.3"), audit_ver("1.2.4")), "patch")
  assert_eq(classify(audit_ver("1.0.0-alpha"), audit_ver("1.0.0")), "prerelease")
  assert_eq(classify(audit_ver("1.0.0+a"), audit_ver("1.0.0+b")), "build")
  assert_eq(classify(audit_ver("1.0.0"), audit_ver("1.0.0")), "none")
  assert_eq(classify(audit_ver("2.0.0"), audit_ver("1.0.0")), "downgrade")
}

test "breaking policy covers major downgrade and 0.x minor" {
  let breaking = @moonbit-semver.is_breaking
  assert_true(breaking(audit_ver("1.2.3"), audit_ver("2.0.0")))
  assert_true(breaking(audit_ver("2.0.0"), audit_ver("1.9.9")))
  assert_true(breaking(audit_ver("0.2.0"), audit_ver("0.3.0")))
  assert_false(breaking(audit_ver("1.2.3"), audit_ver("1.3.0")))
  assert_false(breaking(audit_ver("1.0.0-alpha"), audit_ver("1.0.0")))
  assert_false(breaking(audit_ver("1.0.0+a"), audit_ver("1.0.0+b")))
}

test "breaking reason explains the exact transition" {
  let reason = @moonbit-semver.breaking_reason(
    audit_ver("1.2.3"),
    audit_ver("2.0.0"),
  )
  assert_eq(reason, "major version changed: 1.2.3 -> 2.0.0")
  assert_eq(@moonbit-semver.breaking_reason(audit_ver("1.2.3"), audit_ver("1.2.4")), "")
}

test "change report reads a release series in order" {
  let versions = [audit_ver("1.0.0"), audit_ver("1.1.0"), audit_ver("1.1.1")]
  let report = @moonbit-semver.change_report(versions)
  assert_eq(report, "1.0.0 -> 1.1.0: minor / safe\n1.1.0 -> 1.1.1: patch / safe")
}

test "multi-constraint intersection keeps only compatible candidates" {
  let requirements = [">=1.0.0", "<2.0.0"]
  let candidates = ["0.9.0", "1.2.0", "2.1.0"]
  let result = @moonbit-semver.find_compatible_text(requirements, candidates).unwrap()
  assert_eq(result.length(), 1)
  assert_eq(result[0], "1.2.0")
}

test "excluded constraints report exact indices" {
  let requirements = [">=1.0.0", "<1.5.0"]
  let low = @moonbit-semver.excluded_by_text(requirements, "0.9.0").unwrap()
  assert_eq(low.length(), 1)
  assert_eq(low[0], 0)
  let high = @moonbit-semver.excluded_by_text(requirements, "1.7.0").unwrap()
  assert_eq(high.length(), 1)
  assert_eq(high[0], 1)
  assert_true(@moonbit-semver.satisfies_all_text(requirements, "1.2.0").unwrap())
  assert_false(@moonbit-semver.satisfies_all_text(requirements, "1.7.0").unwrap())
}
