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
