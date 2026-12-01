# ci-gate: downstream consumer example

A runnable example of a **downstream MoonBit project** using `moonbit-semver`
as a dependency. It models the case the competition review asked for: not
"another SemVer library" but a concrete project that uses version constraints
to keep its own builds reproducible.

## Scenario

`checkout-api` depends on `web >=1.0.0`, which in turn depends on `http`.
The project commits:

- `manifest.json` — its root requirements plus the release catalog it trusts.
- `lockfile.txt` — the exact versions CI should build.
- this gate package — a MoonBit CLI that checks the two files agree.

On every push, CI answers three questions:

1. Does the manifest resolve at all? (`solve`)
2. Is the committed lockfile consistent **and** reproducible from the manifest? (`check`)
3. Does the version series obey the release policy? (`policy`)

A plain range check cannot answer 2 or 3. That is the gap this toolchain fills;
`moonsver` evaluates one version against one range and has no manifest,
lockfile, resolver, conflict report or policy concept.

## Running it

The example is a workspace member of the parent repo (`moon.work`), so it can
be built from the repo root or from this directory:

```bash
cd examples/ci-gate
bash ci.sh
```

`ci.sh` runs type check, tests, all four CLI modes, and exits non-zero on any
gate failure. It passes file contents as arguments because the JS target has
no filesystem API; swapping in native file reads when `-target native` is
available does not change the MoonBit validation logic.

Manual CLI usage:

```bash
MOON=$HOME/.moon/bin/moon
$MOON run src --target js -- solve "$(cat manifest.json)"
$MOON run src --target js -- check "$(cat manifest.json)" "$(cat lockfile.txt)"
$MOON run src --target js -- policy '1.0.0,1.1.0,1.1.1'
$MOON run src --target js -- all "$(cat manifest.json)" "$(cat lockfile.txt)" '1.0.0,1.1.0,1.1.1'
```

## Demonstrated failures

The tests in `src/gate/gate_test.mbt` assert the gate fails (not merely prints)
for:

| Case | Command equivalent | Result |
|---|---|---|
| Lockfile selects a version not in the catalog | `check` with `http = "4.0.0"` | non-zero |
| Lockfile is valid but stale | `check` with `http = "2.1.0", web = "1.2.0"` | non-zero |
| Release has a major bump | `policy '1.0.0,2.0.0'` | non-zero |
| Release is a downgrade | `policy '1.2.0,1.1.0'` | non-zero |

## Files

| File | Role |
|---|---|
| `moon.mod` | independent module, consumes the library through `moon.work` |
| `src/gate/` | the four composed checks, plus 7 tests |
| `src/main.mbt` | CLI entrypoint with `solve` / `check` / `policy` / `all` |
| `manifest.json` | example downstream dependency manifest |
| `lockfile.txt` | committed build artifact |
| `ci.sh` | the CI script that wires it together |
