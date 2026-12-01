// Tests for JSON manifest validation and manifest-driven resolution.

fn valid_manifest() -> String {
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

fn must_parse_manifest(text : String) -> @moonbit-semver.Manifest {
  @moonbit-semver.parse_manifest(text).unwrap()
}

fn has_error(text : String, fragment : String) -> Bool {
  match @moonbit-semver.parse_manifest(text) {
    Ok(_) => false
    Err(e) => e.contains(fragment)
  }
}

test "manifest parses requirements and catalog" {
  let manifest = must_parse_manifest(valid_manifest())
  assert_eq(manifest.requirements.length(), 1)
  assert_eq(manifest.requirements[0].text, "web >=1.0.0")
  assert_eq(manifest.catalog.length(), 2)
  assert_eq(manifest.catalog[0].name, "web")
  assert_eq(manifest.catalog[0].releases.length(), 2)
  assert_eq(manifest.catalog[0].releases[0].version, "1.2.0")
  assert_eq(manifest.catalog[0].releases[0].deps[0], "http >=2.0.0")
}

test "manifest allows omitted deps" {
  let text = "{\"requirements\":[],\"catalog\":[{\"name\":\"a\",\"releases\":[{\"version\":\"1.0.0\"}]}]}"
  let manifest = must_parse_manifest(text)
  assert_eq(manifest.catalog[0].releases[0].deps.length(), 0)
}

test "manifest rejects invalid JSON" {
  assert_true(has_error("{", "invalid JSON"))
}

test "manifest rejects missing fields" {
  assert_true(has_error("{\"requirements\":[]}", "missing field: catalog"))
  assert_true(has_error("{\"catalog\":[]}", "missing field: requirements"))
  assert_true(has_error("{\"requirements\":[],\"catalog\":[{\"releases\":[]}]}", "missing field: name"))
  assert_true(has_error("{\"requirements\":[],\"catalog\":[{\"name\":\"a\"}]}", "missing field: releases"))
}

test "manifest rejects wrong field types" {
  assert_true(has_error("{\"requirements\":{},\"catalog\":[]}", "requirements must be an array"))
  assert_true(has_error("{\"requirements\":[1],\"catalog\":[]}", "must be a string"))
  assert_true(has_error("{\"requirements\":[],\"catalog\":{}}", "catalog must be an array"))
}

test "manifest rejects bad requirement syntax" {
  assert_true(has_error("{\"requirements\":[\"web\"],\"catalog\":[]}", "must be 'name <range>'"))
  assert_true(has_error("{\"requirements\":[\"web =>1\"],\"catalog\":[]}", "invalid range"))
}

test "manifest rejects bad versions and duplicate names" {
  assert_true(has_error("{\"requirements\":[],\"catalog\":[{\"name\":\"a\",\"releases\":[{\"version\":\"1.0\",\"deps\":[]}]}]}", "version"))
  assert_true(has_error("{\"requirements\":[],\"catalog\":[{\"name\":\"a\",\"releases\":[]},{\"name\":\"a\",\"releases\":[]}]}", "duplicate package: a"))
  assert_true(has_error("{\"requirements\":[],\"catalog\":[{\"name\":\"a\",\"releases\":[{\"version\":\"1.0.0\",\"deps\":[]},{\"version\":\"1.0.0\",\"deps\":[]}]}]}", "duplicate version"))
}

test "manifest rejects bad dependency ranges" {
  assert_true(has_error("{\"requirements\":[],\"catalog\":[{\"name\":\"a\",\"releases\":[{\"version\":\"1.0.0\",\"deps\":[\"b ~~1\"]}]}]}", "invalid range"))
}

test "manifest-driven resolution selects the newest compatible pair" {
  match @moonbit-semver.resolve_manifest(valid_manifest()) {
    Err(_) => assert_true(false)
    Ok(solution) => {
      let mut web = ""
      let mut http = ""
      for item in solution {
        if item.name == "web" {
          web = item.version
        }
        if item.name == "http" {
          http = item.version
        }
      }
      assert_eq(web, "2.0.0")
      assert_eq(http, "3.0.0")
    }
  }
}

test "manifest-driven resolution reports a minimal conflict" {
  let text = "{\n" +
    "  \"requirements\": [\"web >=2.0.0\", \"web <2.0.0\", \"extra >=1.0.0\"],\n" +
    "  \"catalog\": [\n" +
    "    {\"name\": \"web\", \"releases\": [{\"version\": \"1.0.0\", \"deps\": []}, {\"version\": \"2.0.0\", \"deps\": []}]},\n" +
    "    {\"name\": \"extra\", \"releases\": [{\"version\": \"1.0.0\", \"deps\": []}]}\n" +
    "  ]\n" +
    "}"
  match @moonbit-semver.resolve_manifest(text) {
    Ok(_) => assert_true(false)
    Err(reason) => {
      assert_true(reason.contains("web >=2.0.0"))
      assert_true(reason.contains("web <2.0.0"))
      assert_true(!reason.contains("extra >=1.0.0"))
    }
  }
}
