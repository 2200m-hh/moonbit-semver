// Tests for transitive dependency version resolution.

fn release(v : String, deps : Array[String]) -> @moonbit-semver.PkgRelease {
  @moonbit-semver.PkgRelease::{ version: v, deps: deps }
}

fn pkg(name : String, releases : Array[@moonbit-semver.PkgRelease]) -> @moonbit-semver.Package {
  @moonbit-semver.Package::{ name: name, releases: releases }
}

fn requirement(text : String) -> @moonbit-semver.Requirement {
  @moonbit-semver.Requirement::{ text: text }
}

fn selected(solution : Array[@moonbit-semver.Selection], name : String) -> String {
  for item in solution {
    if item.name == name {
      return item.version
    }
  }
  ""
}

test "resolver picks the newest compatible release" {
  let catalog = [
    pkg("a", [release("1.0.0", []), release("1.2.0", []), release("2.0.0", [])]),
  ]
  let solution = @moonbit-semver.resolve([requirement("a >=1.0.0 <2.0.0")], catalog).unwrap()
  assert_eq(solution.length(), 1)
  assert_eq(selected(solution, "a"), "1.2.0")
}

test "resolver follows transitive dependencies" {
  let catalog = [
    pkg("a", [release("1.2.0", ["b >=1.0.0"])]),
    pkg("b", [release("1.1.0", [])]),
  ]
  let solution = @moonbit-semver.resolve([requirement("a >=1.0.0")], catalog).unwrap()
  assert_eq(solution.length(), 2)
  assert_eq(selected(solution, "a"), "1.2.0")
  assert_eq(selected(solution, "b"), "1.1.0")
}

test "resolver reports an unsatisfiable dependency" {
  let catalog = [
    pkg("a", [release("1.2.0", ["b >=2.0.0"])]),
    pkg("b", [release("1.1.0", [])]),
  ]
  match @moonbit-semver.resolve([requirement("a >=1.0.0")], catalog) {
    Ok(_) => assert_true(false)
    Err(_) => assert_true(true)
  }
}

test "resolver backtracks from a newer incompatible release" {
  let catalog = [
    pkg("a", [
      release("1.0.0", ["b >=1.0.0"]),
      release("2.0.0", ["b >=2.0.0"]),
    ]),
    pkg("b", [release("1.1.0", [])]),
  ]
  let solution = @moonbit-semver.resolve([requirement("a >=1.0.0")], catalog).unwrap()
  assert_eq(selected(solution, "a"), "1.0.0")
  assert_eq(selected(solution, "b"), "1.1.0")
}

test "resolver terminates on dependency cycles" {
  let catalog = [
    pkg("a", [release("1.0.0", ["b >=1.0.0"])]),
    pkg("b", [release("1.0.0", ["a >=1.0.0"])]),
  ]
  let solution = @moonbit-semver.resolve([requirement("a >=1.0.0")], catalog).unwrap()
  assert_eq(solution.length(), 2)
  assert_eq(selected(solution, "a"), "1.0.0")
  assert_eq(selected(solution, "b"), "1.0.0")
}

test "detailed resolver keeps the successful path" {
  let catalog = [pkg("a", [release("1.2.0", [])])]
  match @moonbit-semver.resolve_detailed([requirement("a >=1.0.0")], catalog) {
    Err(_) => assert_true(false)
    Ok(solution) => assert_eq(selected(solution, "a"), "1.2.0")
  }
}

test "detailed resolver shrinks the conflict to the necessary declarations" {
  let catalog = [
    pkg("a", [release("0.9.0", []), release("1.0.0", []), release("2.0.0", [])]),
    pkg("unrelated", [release("1.0.0", [])]),
  ]
  match @moonbit-semver.resolve_detailed(
    [requirement("a >=1.0.0"), requirement("unrelated >=1.0.0"), requirement("a <1.0.0")],
    catalog,
  ) {
    Ok(_) => assert_true(false)
    Err(report) => {
      // The unrelated package must be dropped; both "a" ranges are required
      // to make the graph unsatisfiable.
      assert_eq(report.requirements.length(), 2)
      assert_eq(report.requirements[0], "a >=1.0.0")
      assert_eq(report.requirements[1], "a <1.0.0")
      assert_true(report.reason.contains("conflicting declarations"))
      assert_true(report.reason.contains("range algebra"))
      assert_true(report.reason.contains("disjoint"))
    }
  }
}

test "detailed resolver keeps every member of a three-way conflict" {
  let catalog = [
    pkg("a", [release("1.0.0", []), release("2.0.0", [])]),
    pkg("b", [release("1.0.0", []), release("2.0.0", [])]),
  ]
  match @moonbit-semver.resolve_detailed(
    [requirement("a >=2.0.0"), requirement("a <2.0.0"), requirement("b >=2.0.0")],
    catalog,
  ) {
    Ok(_) => assert_true(false)
    Err(report) => assert_eq(report.requirements.length(), 2)
  }
}

test "lockfile rendering is sorted and stable" {
  let first = [
    @moonbit-semver.Selection::{ name: "zeta", version: "1.0.0" },
    @moonbit-semver.Selection::{ name: "alpha", version: "2.1.0" },
  ]
  let second = [
    @moonbit-semver.Selection::{ name: "alpha", version: "2.1.0" },
    @moonbit-semver.Selection::{ name: "zeta", version: "1.0.0" },
  ]
  let expected = "alpha = \"2.1.0\"\nzeta = \"1.0.0\"\n"
  assert_eq(@moonbit-semver.format_lockfile(first), expected)
  assert_eq(@moonbit-semver.format_lockfile(second), expected)
}

test "lockfile rendering of an empty solution is empty" {
  let empty : Array[@moonbit-semver.Selection] = []
  assert_eq(@moonbit-semver.format_lockfile(empty), "")
}
