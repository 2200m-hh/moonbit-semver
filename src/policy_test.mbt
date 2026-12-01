// Tests for configurable release gating.

fn gate_policy(text : String) -> @moonbit-semver.ReleasePolicy {
  @moonbit-semver.parse_policy(text).unwrap()
}

fn gate_decision(
  policy : @moonbit-semver.ReleasePolicy,
  before : String,
  after : String,
) -> @moonbit-semver.PolicyDecision {
  @moonbit-semver.evaluate_change(policy, before, after).unwrap()
}

test "default policy allows forward changes and blocks downgrade" {
  let policy = @moonbit-semver.default_policy()
  assert_true(gate_decision(policy, "1.0.0", "2.0.0").allowed)
  assert_true(gate_decision(policy, "1.0.0", "1.1.0").allowed)
  assert_true(gate_decision(policy, "1.0.0-alpha", "1.0.0").allowed)
  assert_false(gate_decision(policy, "2.0.0", "1.9.9").allowed)
  assert_true(gate_decision(policy, "1.0.0", "1.0.0").allowed)
}

test "strict policy blocks major and 0.x minor" {
  let policy = @moonbit-semver.strict_policy()
  assert_false(gate_decision(policy, "1.0.0", "2.0.0").allowed)
  assert_false(gate_decision(policy, "0.2.0", "0.3.0").allowed)
  assert_true(gate_decision(policy, "1.0.0", "1.1.0").allowed)
  let reason = gate_decision(policy, "0.2.0", "0.3.0").reason
  assert_true(reason.contains("blocked minor change on 0.x"))
}

test "policy file parses keys, comments and whitespace" {
  let policy = gate_policy("# release gate\n  allow_major = false  \nstrict_zero_minor=true\n")
  assert_false(policy.allow_major)
  assert_true(policy.strict_zero_minor)
  assert_true(policy.allow_patch)
}

test "policy file rejects typos and bad values" {
  let bad_key = @moonbit-semver.parse_policy("allow_magor=false")
  assert_true(match bad_key {
    Err(e) => e.contains("unknown policy key")
    Ok(_) => false
  })
  let bad_value = @moonbit-semver.parse_policy("allow_major=yes")
  assert_true(match bad_value {
    Err(e) => e.contains("must be true or false")
    Ok(_) => false
  })
  let missing_equal = @moonbit-semver.parse_policy("allow_major")
  assert_true(match missing_equal {
    Err(e) => e.contains("key=value")
    Ok(_) => false
  })
}

test "series evaluation reports each transition" {
  let policy = @moonbit-semver.strict_policy()
  let versions = ["1.0.0", "1.1.0", "1.1.1"]
  let decisions = @moonbit-semver.evaluate_series(policy, versions).unwrap()
  assert_eq(decisions.length(), 2)
  assert_true(@moonbit-semver.all_allowed(decisions))
  let report = @moonbit-semver.format_policy_report(decisions)
  assert_true(report.contains("PASS 1.0.0 -> 1.1.0 [minor]"))
  assert_true(report.contains("PASS 1.1.0 -> 1.1.1 [patch]"))
}

test "series evaluation rejects invalid versions with an index" {
  let policy = @moonbit-semver.default_policy()
  let result = @moonbit-semver.evaluate_series(policy, ["1.0.0", "01.0.0"])
  assert_true(match result {
    Err(e) => e.contains("version 2")
    Ok(_) => false
  })
}
