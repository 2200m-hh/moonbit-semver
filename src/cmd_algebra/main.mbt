// CLI for the range algebra layer.
//
// The parser lives in range.mbt; this executable only asks algebraic questions
// about the resulting ranges. Exit codes are CI-friendly:
//   0 = non-empty / true / overlap
//   1 = empty / false / disjoint
//   2 = usage or parse error

///|
fn usage_and_exit() -> Unit {
  println(
    "usage: range-algebra <intersect|overlaps|subset|explain> <left-range> <right-range>",
  )
  @env.exit(2)
}

///|
fn parse_one(text : String) -> @semver.Range {
  match @semver.parse_range(text) {
    Ok(range) => range
    Err(message) => {
      println("error: " + message)
      @env.exit(2)
      panic()
    }
  }
}

///|
fn main {
  let args = @env.args()
  if args.length() < 5 {
    usage_and_exit()
    return
  }
  let command = args[args.length() - 3]
  let left_text = args[args.length() - 2]
  let right_text = args[args.length() - 1]
  let left = parse_one(left_text)
  let right = parse_one(right_text)
  if command == "intersect" {
    let common = @semver.intersect(left, right)
    println(@semver.algebra_to_string(common))
    if @semver.is_empty_range(common) {
      @env.exit(1)
    }
  } else if command == "overlaps" {
    let answer = @semver.overlaps(left, right)
    println(if answer { "true" } else { "false" })
    if !answer {
      @env.exit(1)
    }
  } else if command == "subset" {
    let answer = @semver.subset(left, right)
    println(if answer { "true" } else { "false" })
    if !answer {
      @env.exit(1)
    }
  } else if command == "explain" {
    println(@semver.explain(left, right))
  } else {
    usage_and_exit()
  }
}
