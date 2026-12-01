// CI gate CLI for a downstream consumer of moonbit-semver.
//
// Usage:
//   moon run src --target js -- solve <manifest.json>
//   moon run src --target js -- check <manifest.json> <lockfile>
//   moon run src --target js -- policy <version,version,...>
//   moon run src --target js -- all <manifest.json> <lockfile> <series>
//
// In CI, file contents are passed as arguments because the JS target has no
// filesystem access; see ../ci.sh for the wrapper that reads the real files.

fn usage() -> Unit {
  println("usage:")
  println("  solve <manifest>")
  println("  check <manifest> <lockfile>")
  println("  policy <v1,v2,...>")
  println("  all <manifest> <lockfile> <series>")
}

fn expect(args : Array[String], index : Int, label : String) -> String {
  if args.length() > index {
    args[index]
  } else {
    println("missing argument: " + label)
    usage()
    @env.exit(2)
  }
}

fn run_solve(args : Array[String]) -> Unit {
  let text = expect(args, 3, "manifest")
  match @gate.solve_manifest(text) {
    Ok(lockfile) => println(lockfile)
    Err(e) => {
      println(e)
      @env.exit(1)
    }
  }
}

fn run_check(args : Array[String]) -> Unit {
  let manifest = expect(args, 3, "manifest")
  let lockfile = expect(args, 4, "lockfile")
  let mut failed = false
  match @gate.check_lockfile(manifest, lockfile) {
    Ok(report) => println(report)
    Err(report) => {
      println(report)
      failed = true
    }
  }
  match @gate.check_reproducible(manifest, lockfile) {
    Ok(report) => println(report)
    Err(report) => {
      println(report)
      failed = true
    }
  }
  if failed {
    @env.exit(1)
  }
}

fn run_policy(args : Array[String]) -> Unit {
  let series = expect(args, 3, "series")
  match @gate.check_release_series(series) {
    Ok(report) => println(report)
    Err(report) => {
      println(report)
      @env.exit(1)
    }
  }
}

fn run_all(args : Array[String]) -> Unit {
  let manifest = expect(args, 3, "manifest")
  let lockfile = expect(args, 4, "lockfile")
  let series = expect(args, 5, "series")
  let mut failed = false
  match @gate.check_lockfile(manifest, lockfile) {
    Ok(report) => println(report)
    Err(report) => {
      println(report)
      failed = true
    }
  }
  match @gate.check_reproducible(manifest, lockfile) {
    Ok(report) => println(report)
    Err(report) => {
      println(report)
      failed = true
    }
  }
  match @gate.check_release_series(series) {
    Ok(report) => println(report)
    Err(report) => {
      println(report)
      failed = true
    }
  }
  if failed {
    println("GATE: FAIL")
    @env.exit(1)
  }
  println("GATE: PASS")
}

fn main {
  let args = @env.args()
  let command = expect(args, 2, "command")
  if command == "solve" {
    run_solve(args)
  } else if command == "check" {
    run_check(args)
  } else if command == "policy" {
    run_policy(args)
  } else if command == "all" {
    run_all(args)
  } else {
    println("unknown command: " + command)
    usage()
    @env.exit(2)
  }
}
