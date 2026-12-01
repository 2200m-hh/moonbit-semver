// Configurable release gating policy.
//
// `audit.mbt` classifies a change and says whether it is breaking under one
// fixed convention. A release pipeline needs the next step: decide what is
// allowed for this project. This module turns that decision into an explicit,
// parseable policy and produces a PASS/FAIL decision with a readable reason
// for every adjacent version pair. moonsver has no policy or gate concept.

pub(all) struct ReleasePolicy {
  allow_major : Bool
  allow_minor : Bool
  allow_patch : Bool
  allow_prerelease : Bool
  allow_build : Bool
  allow_downgrade : Bool
  strict_zero_minor : Bool
}

/// Permissive policy: all forward changes are allowed, downgrades blocked.
pub fn default_policy() -> ReleasePolicy {
  ReleasePolicy::{
    allow_major: true,
    allow_minor: true,
    allow_patch: true,
    allow_prerelease: true,
    allow_build: true,
    allow_downgrade: false,
    strict_zero_minor: false,
  }
}

/// Conservative policy: major bumps blocked, 0.x minor bumps blocked too.
pub fn strict_policy() -> ReleasePolicy {
  ReleasePolicy::{
    allow_major: false,
    allow_minor: true,
    allow_patch: true,
    allow_prerelease: true,
    allow_build: true,
    allow_downgrade: false,
    strict_zero_minor: true,
  }
}

fn policy_is_space(code : Int) -> Bool {
  code == 32 || code == 9 || code == 13 || code == 10
}

fn policy_trim(text : String) -> String {
  let mut start = 0
  while start < text.length() && policy_is_space(text.unsafe_get(start).to_int()) {
    start = start + 1
  }
  let mut end = text.length()
  while end > start && policy_is_space(text.unsafe_get(end - 1).to_int()) {
    end = end - 1
  }
  text.unsafe_substring(start=start, end=end)
}

fn policy_bool(text : String, key : String) -> Result[Bool, String] {
  if text == "true" {
    Ok(true)
  } else if text == "false" {
    Ok(false)
  } else {
    Err("policy " + key + " must be true or false: " + text)
  }
}

fn policy_with(
  policy : ReleasePolicy,
  key : String,
  value : Bool,
) -> Result[ReleasePolicy, String] {
  if key == "allow_major" {
    Ok(ReleasePolicy::{
      allow_major: value,
      allow_minor: policy.allow_minor,
      allow_patch: policy.allow_patch,
      allow_prerelease: policy.allow_prerelease,
      allow_build: policy.allow_build,
      allow_downgrade: policy.allow_downgrade,
      strict_zero_minor: policy.strict_zero_minor,
    })
  } else if key == "allow_minor" {
    Ok(ReleasePolicy::{
      allow_major: policy.allow_major,
      allow_minor: value,
      allow_patch: policy.allow_patch,
      allow_prerelease: policy.allow_prerelease,
      allow_build: policy.allow_build,
      allow_downgrade: policy.allow_downgrade,
      strict_zero_minor: policy.strict_zero_minor,
    })
  } else if key == "allow_patch" {
    Ok(ReleasePolicy::{
      allow_major: policy.allow_major,
      allow_minor: policy.allow_minor,
      allow_patch: value,
      allow_prerelease: policy.allow_prerelease,
      allow_build: policy.allow_build,
      allow_downgrade: policy.allow_downgrade,
      strict_zero_minor: policy.strict_zero_minor,
    })
  } else if key == "allow_prerelease" {
    Ok(ReleasePolicy::{
      allow_major: policy.allow_major,
      allow_minor: policy.allow_minor,
      allow_patch: policy.allow_patch,
      allow_prerelease: value,
      allow_build: policy.allow_build,
      allow_downgrade: policy.allow_downgrade,
      strict_zero_minor: policy.strict_zero_minor,
    })
  } else if key == "allow_build" {
    Ok(ReleasePolicy::{
      allow_major: policy.allow_major,
      allow_minor: policy.allow_minor,
      allow_patch: policy.allow_patch,
      allow_prerelease: policy.allow_prerelease,
      allow_build: value,
      allow_downgrade: policy.allow_downgrade,
      strict_zero_minor: policy.strict_zero_minor,
    })
  } else if key == "allow_downgrade" {
    Ok(ReleasePolicy::{
      allow_major: policy.allow_major,
      allow_minor: policy.allow_minor,
      allow_patch: policy.allow_patch,
      allow_prerelease: policy.allow_prerelease,
      allow_build: policy.allow_build,
      allow_downgrade: value,
      strict_zero_minor: policy.strict_zero_minor,
    })
  } else if key == "strict_zero_minor" {
    Ok(ReleasePolicy::{
      allow_major: policy.allow_major,
      allow_minor: policy.allow_minor,
      allow_patch: policy.allow_patch,
      allow_prerelease: policy.allow_prerelease,
      allow_build: policy.allow_build,
      allow_downgrade: policy.allow_downgrade,
      strict_zero_minor: value,
    })
  } else {
    Err("unknown policy key: " + key)
  }
}

/// Parse a line-oriented policy file.
///
/// Each non-empty, non-comment line is `key=value`. Unknown keys, missing
/// `=`, and non-boolean values are rejected instead of being silently
/// ignored, so a CI gate cannot be disabled by a typo in the config.
pub fn parse_policy(text : String) -> Result[ReleasePolicy, String] {
  let mut policy = default_policy()
  for line in text.split("\n") {
    let clean = policy_trim(line.to_owned())
    if clean.length() > 0 && !clean.has_prefix("#") {
      match clean.find("=") {
        None => return Err("policy line must be 'key=value': " + clean)
        Some(index) => {
          let key = policy_trim(clean.unsafe_substring(start=0, end=index))
          let raw = policy_trim(clean.unsafe_substring(start=index + 1, end=clean.length()))
          let value = match policy_bool(raw, key) {
            Ok(parsed) => parsed
            Err(e) => return Err(e)
          }
          match policy_with(policy, key, value) {
            Ok(next) => policy = next
            Err(e) => return Err(e)
          }
        }
      }
    }
  }
  Ok(policy)
}

pub(all) struct PolicyDecision {
  before : String
  after : String
  kind : String
  allowed : Bool
  reason : String
}

/// Decide whether one version transition is allowed by `policy`.
pub fn evaluate_change(
  policy : ReleasePolicy,
  before_text : String,
  after_text : String,
) -> Result[PolicyDecision, String] {
  let before = match parse(before_text) {
    Ok(value) => value
    Err(e) => return Err("before: " + e)
  }
  let after = match parse(after_text) {
    Ok(value) => value
    Err(e) => return Err("after: " + e)
  }
  let kind = classify_change(before, after)
  if kind == "none" {
    Ok(PolicyDecision::{
      before: before_text,
      after: after_text,
      kind: kind,
      allowed: true,
      reason: "no change",
    })
  } else {
    let zero_minor_blocked = kind == "minor" && policy.strict_zero_minor && before.major == "0"
    let allowed = if kind == "major" {
      policy.allow_major
    } else if kind == "minor" {
      if zero_minor_blocked { false } else { policy.allow_minor }
    } else if kind == "patch" {
      policy.allow_patch
    } else if kind == "prerelease" {
      policy.allow_prerelease
    } else if kind == "build" {
      policy.allow_build
    } else {
      policy.allow_downgrade
    }
    let pair = before_text + " -> " + after_text
    let reason = if allowed {
      "allowed " + kind + ": " + pair
    } else if zero_minor_blocked {
      "blocked minor change on 0.x: " + pair
    } else {
      "blocked " + kind + " change: " + pair
    }
    Ok(PolicyDecision::{
      before: before_text,
      after: after_text,
      kind: kind,
      allowed: allowed,
      reason: reason,
    })
  }
}

/// Evaluate every adjacent pair in an ordered version series.
pub fn evaluate_series(
  policy : ReleasePolicy,
  versions : Array[String],
) -> Result[Array[PolicyDecision], String] {
  let decisions : Array[PolicyDecision] = []
  for index = 0; index + 1 < versions.length(); index = index + 1 {
    match evaluate_change(policy, versions[index], versions[index + 1]) {
      Ok(decision) => decisions.push(decision)
      Err(e) => return Err("version " + (index + 2).to_string() + ": " + e)
    }
  }
  Ok(decisions)
}

/// Whether every decision passed. Empty series passes.
pub fn all_allowed(decisions : Array[PolicyDecision]) -> Bool {
  for decision in decisions {
    if !decision.allowed {
      return false
    }
  }
  true
}

/// Render decisions as a stable CI log block.
pub fn format_policy_report(decisions : Array[PolicyDecision]) -> String {
  let mut out = ""
  for decision in decisions {
    if out.length() > 0 {
      out = out + "\n"
    }
    let flag = if decision.allowed { "PASS" } else { "FAIL" }
    out = out + flag + " " + decision.before + " -> " + decision.after +
      " [" + decision.kind + "] " + decision.reason
  }
  out
}
