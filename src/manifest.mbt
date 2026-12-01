// JSON manifest loading for the dependency resolver.
//
// A resolver that only accepts hand-built MoonBit values is not usable in a
// release pipeline. This module validates a JSON manifest describing root
// requirements and a release catalog, then feeds it to `resolve_detailed`.
// Validation happens before solving so a malformed manifest produces a clear
// error instead of a misleading "no compatible version" message.

pub(all) struct Manifest {
  requirements : Array[Requirement]
  catalog : Array[Package]
}

fn field(object : Map[String, @json.Json], key : String) -> Result[@json.Json, String] {
  match object.get(key) {
    Some(value) => Ok(value)
    None => Err("missing field: " + key)
  }
}

fn as_string(value : @json.Json, label : String) -> Result[String, String] {
  match value {
    @json.String(text) => Ok(text)
    _ => Err(label + " must be a string")
  }
}

fn as_array(value : @json.Json, label : String) -> Result[Array[@json.Json], String] {
  match value {
    @json.Array(items) => Ok(items)
    _ => Err(label + " must be an array")
  }
}

fn as_object(value : @json.Json, label : String) -> Result[Map[String, @json.Json], String] {
  match value {
    @json.Object(object) => Ok(object)
    _ => Err(label + " must be an object")
  }
}

fn check_requirement(text : String, label : String) -> Result[Unit, String] {
  match text.find(" ") {
    None => Err(label + " must be 'name <range>': " + text)
    Some(index) => {
      let name = text.unsafe_substring(start=0, end=index)
      let range_text = text.unsafe_substring(start=index + 1, end=text.length())
      if name.length() == 0 || range_text.length() == 0 {
        Err(label + " must be 'name <range>': " + text)
      } else {
        match parse_range(range_text) {
          Ok(_) => Ok(())
          Err(e) => Err(label + " has invalid range: " + e)
        }
      }
    }
  }
}

fn contains(names : Array[String], name : String) -> Bool {
  for existing in names {
    if existing == name {
      return true
    }
  }
  false
}

/// Parse and validate a JSON dependency manifest.
///
/// Expected shape:
/// ```json
/// {
///   "requirements": ["web >=1.0.0"],
///   "catalog": [
///     {"name": "web", "releases": [
///       {"version": "1.2.0", "deps": ["http >=2.0.0"]}
///     ]}
///   ]
/// }
/// ```
/// Every requirement, release version and dependency range is validated up
/// front. Duplicate package names and duplicate versions within a package
/// are rejected, because a solver cannot make a deterministic choice from an
/// ambiguous catalog.
pub fn parse_manifest(text : String) -> Result[Manifest, String] {
  let root_value = try {
    @json.parse(text)
  } catch {
    error => return Err("invalid JSON: " + error.to_string())
  }
  let root = match as_object(root_value, "manifest") {
    Ok(object) => object
    Err(e) => return Err(e)
  }
  let requirements_value = match field(root, "requirements") {
    Ok(value) => value
    Err(e) => return Err(e)
  }
  let requirement_items = match as_array(requirements_value, "requirements") {
    Ok(items) => items
    Err(e) => return Err(e)
  }
  let requirements : Array[Requirement] = []
  for index = 0; index < requirement_items.length(); index = index + 1 {
    let raw = match as_string(requirement_items[index], "requirements[" + index.to_string() + "]") {
      Ok(value) => value
      Err(e) => return Err(e)
    }
    let label = "requirements[" + index.to_string() + "]"
    match check_requirement(raw, label) {
      Ok(_) => ()
      Err(e) => return Err(e)
    }
    requirements.push(Requirement::{ text: raw })
  }

  let catalog_value = match field(root, "catalog") {
    Ok(value) => value
    Err(e) => return Err(e)
  }
  let package_items = match as_array(catalog_value, "catalog") {
    Ok(items) => items
    Err(e) => return Err(e)
  }
  let catalog : Array[Package] = []
  let package_names : Array[String] = []
  for index = 0; index < package_items.length(); index = index + 1 {
    let label = "catalog[" + index.to_string() + "]"
    let object = match as_object(package_items[index], label) {
      Ok(value) => value
      Err(e) => return Err(e)
    }
    let name_value = match field(object, "name") {
      Ok(value) => value
      Err(e) => return Err(label + "." + e)
    }
    let name = match as_string(name_value, label + ".name") {
      Ok(value) => value
      Err(e) => return Err(e)
    }
    if name.length() == 0 {
      return Err(label + ".name must not be empty")
    }
    if contains(package_names, name) {
      return Err("duplicate package: " + name)
    }
    package_names.push(name)

    let releases_value = match field(object, "releases") {
      Ok(value) => value
      Err(e) => return Err(label + "." + e)
    }
    let release_items = match as_array(releases_value, label + ".releases") {
      Ok(value) => value
      Err(e) => return Err(e)
    }
    let releases : Array[PkgRelease] = []
    let versions : Array[String] = []
    for release_index = 0; release_index < release_items.length(); release_index = release_index + 1 {
      let release_label = label + ".releases[" + release_index.to_string() + "]"
      let release_object = match as_object(release_items[release_index], release_label) {
        Ok(value) => value
        Err(e) => return Err(e)
      }
      let version_value = match field(release_object, "version") {
        Ok(value) => value
        Err(e) => return Err(release_label + "." + e)
      }
      let version = match as_string(version_value, release_label + ".version") {
        Ok(value) => value
        Err(e) => return Err(e)
      }
      match parse(version) {
        Ok(_) => ()
        Err(e) => return Err(release_label + ".version: " + e)
      }
      if contains(versions, version) {
        return Err("duplicate version " + version + " for package " + name)
      }
      versions.push(version)

      let deps : Array[String] = []
      match field(release_object, "deps") {
        Ok(deps_value) => {
          let dep_items = match as_array(deps_value, release_label + ".deps") {
            Ok(value) => value
            Err(e) => return Err(e)
          }
          for dep_index = 0; dep_index < dep_items.length(); dep_index = dep_index + 1 {
            let dep_label = release_label + ".deps[" + dep_index.to_string() + "]"
            let dep = match as_string(dep_items[dep_index], dep_label) {
              Ok(value) => value
              Err(e) => return Err(e)
            }
            match check_requirement(dep, dep_label) {
              Ok(_) => ()
              Err(e) => return Err(e)
            }
            deps.push(dep)
          }
        }
        Err(_) => ()
      }
      releases.push(PkgRelease::{ version: version, deps: deps })
    }
    catalog.push(Package::{ name: name, releases: releases })
  }
  Ok(Manifest::{ requirements: requirements, catalog: catalog })
}

/// Parse a manifest, resolve it, and return either a solution or a conflict
/// report. This is the entry point used by the CLI and CI gate.
pub fn resolve_manifest(
  text : String,
) -> Result[Array[Selection], String] {
  let manifest = match parse_manifest(text) {
    Ok(value) => value
    Err(e) => return Err("manifest error: " + e)
  }
  match resolve_detailed(manifest.requirements, manifest.catalog) {
    Ok(solution) => Ok(solution)
    Err(report) => Err(report.reason)
  }
}
