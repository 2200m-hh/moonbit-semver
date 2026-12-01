// CLI demo for the release gate: configurable policy and lockfile verification.
//
// The two successful paths are safe to run in CI. The "bad" path is kept as
// a demonstration of a failing gate and is intentionally not wired into CI.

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

fn scenario_policy() -> Unit {
  let policy = @semver.strict_policy()
  let versions = ["1.0.0", "1.1.0", "1.1.1"]
  match @semver.evaluate_series(policy, versions) {
    Err(e) => {
      println("policy error: " + e)
      @env.exit(1)
    }
    Ok(decisions) => {
      println("# release gate")
      println(@semver.format_policy_report(decisions))
      if !@semver.all_allowed(decisions) {
        @env.exit(1)
      }
    }
  }
}

fn scenario_verify(lockfile : String) -> Unit {
  match @semver.verify_lockfile(gate_manifest(), lockfile) {
    Err(e) => {
      println("verify error: " + e)
      @env.exit(1)
    }
    Ok(issues) => {
      println(@semver.format_verify_report(issues))
      if issues.length() > 0 {
        @env.exit(1)
      }
    }
  }
}

fn main {
  let args = @env.args()
  if args.length() > 2 && args[2] == "verify" {
    scenario_verify("http = \"2.1.0\"\nweb = \"1.2.0\"\n")
  } else if args.length() > 2 && args[2] == "bad" {
    scenario_verify("web = \"2.0.0\"\nhttp = \"2.1.0\"\n")
  } else {
    scenario_policy()
  }
}
