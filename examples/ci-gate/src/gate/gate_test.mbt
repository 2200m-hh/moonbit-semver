// Tests for the downstream gate composition. These verify the example
// actually fails CI when it should, not just prints text.

fn test_manifest() -> String {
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

fn is_ok(result : Result[String, String]) -> Bool {
  match result {
    Ok(_) => true
    Err(_) => false
  }
}

test "solve returns deterministic lockfile" {
  match @gate.solve_manifest(test_manifest()) {
    Ok(text) => assert_eq(text, "http = \"3.0.0\"\nweb = \"2.0.0\"\n")
    Err(_) => assert_true(false)
  }
}

test "consistent lockfile passes both checks" {
  let lock = "http = \"3.0.0\"\nweb = \"2.0.0\"\n"
  assert_true(is_ok(@gate.check_lockfile(test_manifest(), lock)))
  assert_true(is_ok(@gate.check_reproducible(test_manifest(), lock)))
}

test "lockfile with unsupported version is rejected" {
  let lock = "http = \"4.0.0\"\nweb = \"2.0.0\"\n"
  assert_true(!is_ok(@gate.check_lockfile(test_manifest(), lock)))
}

test "stale lockfile is rejected" {
  let lock = "http = \"2.1.0\"\nweb = \"1.2.0\"\n"
  assert_true(is_ok(@gate.check_lockfile(test_manifest(), lock)))
  assert_true(!is_ok(@gate.check_reproducible(test_manifest(), lock)))
}

test "release policy passes forward patches and minors" {
  assert_true(is_ok(@gate.check_release_series("1.0.0,1.1.0,1.1.1")))
}

test "release policy rejects a major bump" {
  assert_true(!is_ok(@gate.check_release_series("1.0.0,2.0.0")))
}

test "release policy rejects a downgrade" {
  assert_true(!is_ok(@gate.check_release_series("1.2.0,1.1.0")))
}
