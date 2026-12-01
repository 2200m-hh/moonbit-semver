// Tests for lockfile and manifest consistency checks.

fn gate_manifest() -> String {
  "{\n" +
  "  \"requirements\": [\"web >=1.0.0\"],\n" +
  "  \"catalog\": [\n" +
  "    {\"name\": \"web\", \"releases\": [\n" +
  "      {\"version\": \"1.2.0\", \"deps\": [\"http >=2.0.0\"]},\n" +
  "      {\"version\": \"2.0.0\", \"deps\": [\"http >=3.0.0\"]}\n" +
  "    ]},\n" +
  "    {\"name\": \"http\", \"releases\": [\n" +
  "      {\"version\": \"2.1.0\", \"deps\": []},\n" +
  "      {\"version\": \"3.0.0\", \"deps\": []}\n" +
  "    ]}\n" +
  "  ]\n" +
  "}"
}

fn gate_issues(lockfile : String) -> Array[@moonbit-semver.VerifyIssue] {
  @moonbit-semver.verify_lockfile(gate_manifest(), lockfile).unwrap()
}

test "consistent lockfile produces no issues" {
  let lock = "# generated\nhttp = \"2.1.0\"\nweb = \"1.2.0\"\n"
  let issues = gate_issues(lock)
  assert_eq(issues.length(), 0)
  assert_true(@moonbit-semver.verify_lockfile_ok(gate_manifest(), lock).unwrap())
  assert_true(@moonbit-semver.format_verify_report(issues).contains("OK: no issues found"))
}

test "wrong version is reported against root requirement" {
  let issues = gate_issues("web = \"1.2.0\"\nhttp = \"2.1.0\"\n")
  assert_eq(issues.length(), 0)
  let bad = gate_issues("web = \"2.0.0\"\nhttp = \"2.1.0\"\n")
  assert_true(bad.length() > 0)
  let mut found = false
  for issue in bad {
    if issue.message.contains("does not satisfy") {
      found = true
    }
  }
  assert_true(found)
}

test "missing dependency and unknown package are reported" {
  let missing = gate_issues("web = \"1.2.0\"\n")
  assert_true(missing.length() > 0)
  let mut has_missing = false
  for issue in missing {
    if issue.message.contains("missing from lockfile") {
      has_missing = true
    }
  }
  assert_true(has_missing)

  let unknown = gate_issues("web = \"1.2.0\"\nhttp = \"2.1.0\"\nghost = \"1.0.0\"\n")
  let mut has_unknown = false
  for issue in unknown {
    if issue.message.contains("unknown package") {
      has_unknown = true
    }
  }
  assert_true(has_unknown)
}

test "unreachable lockfile entry is reported" {
  let issues = gate_issues("web = \"2.0.0\"\nhttp = \"3.0.0\"\nextra = \"1.0.0\"\n")
  let mut has_unreachable = false
  for issue in issues {
    if issue.message.contains("unreachable") {
      has_unreachable = true
    }
  }
  assert_true(has_unreachable)
}

test "parse_lockfile accepts comments and rejects duplicates" {
  let parsed = @moonbit-semver.parse_lockfile("# hi\nweb = \"1.2.0\"\n\n").unwrap()
  assert_eq(parsed.length(), 1)
  assert_eq(parsed[0].name, "web")
  assert_eq(parsed[0].version, "1.2.0")

  let duplicate = @moonbit-semver.parse_lockfile("web = \"1.2.0\"\nweb = \"1.2.0\"\n")
  assert_true(match duplicate {
    Err(e) => e.contains("duplicate lockfile entry")
    Ok(_) => false
  })
}

test "parse_lockfile rejects malformed lines and bad versions" {
  let no_equal = @moonbit-semver.parse_lockfile("web 1.2.0")
  assert_true(match no_equal {
    Err(e) => e.contains("name =")
    Ok(_) => false
  })
  let unquoted = @moonbit-semver.parse_lockfile("web = 1.2.0")
  assert_true(match unquoted {
    Err(e) => e.contains("must be quoted")
    Ok(_) => false
  })
  let invalid = @moonbit-semver.parse_lockfile("web = \"01.2.0\"")
  assert_true(match invalid {
    Err(e) => e.contains("leading zeros")
    Ok(_) => false
  })
}
