// CLI demo for the dependency resolver.
//
// Two built-in scenarios show the two things a resolver must do: produce a
// reproducible selection, and identify exactly which declarations conflict
// when no selection exists. Both use the library API, not duplicated logic.

fn scenario_ok() -> Unit {
  let catalog = [
    @semver.Package::{
      name: "web-framework",
      releases: [
        @semver.PkgRelease::{ version: "1.4.0", deps: ["http-client >=2.0.0"] },
        @semver.PkgRelease::{ version: "1.5.0", deps: ["http-client >=2.0.0"] },
      ],
    },
    @semver.Package::{
      name: "http-client",
      releases: [
        @semver.PkgRelease::{ version: "2.1.0", deps: [] },
        @semver.PkgRelease::{ version: "2.3.0", deps: [] },
      ],
    },
  ]
  let requirements = [
    @semver.Requirement::{ text: "web-framework >=1.0.0" },
  ]
  match @semver.resolve_detailed(requirements, catalog) {
    Err(report) => {
      println("unexpected failure: " + report.reason)
      @env.exit(1)
    }
    Ok(solution) => {
      println("# resolved lockfile")
      let text = @semver.format_lockfile(solution)
      let lines = text.split("\n")
      for line in lines {
        if line.length() > 0 {
          println(line)
        }
      }
    }
  }
}

fn scenario_conflict() -> Unit {
  let catalog = [
    @semver.Package::{
      name: "web-framework",
      releases: [
        @semver.PkgRelease::{ version: "1.4.0", deps: [] },
        @semver.PkgRelease::{ version: "2.0.0", deps: [] },
      ],
    },
    @semver.Package::{
      name: "unrelated",
      releases: [@semver.PkgRelease::{ version: "1.0.0", deps: [] }],
    },
  ]
  let requirements = [
    @semver.Requirement::{ text: "web-framework >=2.0.0" },
    @semver.Requirement::{ text: "web-framework <2.0.0" },
    @semver.Requirement::{ text: "unrelated >=1.0.0" },
  ]
  match @semver.resolve_detailed(requirements, catalog) {
    Ok(_) => {
      println("unexpected success")
      @env.exit(1)
    }
    Err(report) => {
      println("# conflict report")
      println(report.reason)
    }
  }
}

fn scenario_manifest(json_text : String) -> Unit {
  match @semver.resolve_manifest(json_text) {
    Err(e) => {
      println(e)
      @env.exit(1)
    }
    Ok(solution) => {
      println("# resolved lockfile")
      let text = @semver.format_lockfile(solution)
      for line in text.split("\n") {
        if line.length() > 0 {
          println(line)
        }
      }
    }
  }
}

fn main {
  let args = @env.args()
  if args.length() > 3 && args[2] == "manifest" {
    scenario_manifest(args[3])
  } else if args.length() > 2 && args[2] == "conflict" {
    scenario_conflict()
  } else {
    scenario_ok()
  }
}
