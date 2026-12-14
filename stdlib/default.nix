# devenv-stdlib. External flakes use this attrset (flake output `lib`).
# `nix-log` is a private implementation detail for stdlib.log — callers must
# not take inputs.nix-log; use stdlib.log only.
{
  lib,
  nix-log ? null,
}:
let
  versionInfo = import ./version.nix;
  load = import ./load.nix { inherit lib; };
  categories = import ./categories.nix { inherit lib; };
  log = import ./log.nix { inherit lib nix-log; };
  report = import ./report.nix { inherit lib log; };
in
lib.fix (self: {
  inherit (versionInfo) version apiVersion;

  inherit log report;
  generate = import ./generate.nix { inherit lib; };

  project = import ./project.nix { inherit lib; };
  # Provider-agnostic CI matrix IR + GHA backend (other providers out of scope for phase 1).
  ci = import ./ci { inherit lib; };
  versions =
    {
      catalog ? { },
    }:
    import ./versions.nix { inherit lib catalog; };
  # Release cycles per toolchain (latest patch, EOL), refreshed by
  # includes/toolchain-latest.py. Pass it to `versions` as `catalog`.
  toolchainCatalog =
    let
      file = ../modules/languages/catalog.json;
    in
    if builtins.pathExists file then builtins.fromJSON (builtins.readFile file) else { };
  debtmap = import ./debtmap.nix { inherit lib; };
  catalog = import ./catalog.nix { inherit lib; };
  # `assert` is reserved in Nix; quoted name keeps locked lib.assert.* attrpath.
  # parse.* reads JSON/TOML natively and YAML/HCL through converter IFD;
  # configFile turns one stdlib.assert.config entry into an assertion row,
  # and config.* holds the pure checking helpers behind it. ci holds the CI
  # schema asserts (step effect, runner OS and CPU/memory floors).
  "assert" =
    let
      configLib = import ./assert/config.nix { inherit lib; };
    in
    {
      messages = import ./assert/messages.nix { inherit lib; };
      parse = import ./assert/parse.nix { inherit lib; };
      augeas = import ./assert/augeas.nix { inherit lib; };
      ci = import ./assert/ci { inherit lib; };
      inherit (configLib) configFile;
      config = removeAttrs configLib [ "configFile" ];
    };

  # Category tree (tree, paths, resolve, …) plus `policy` and `warnings`.
  # Replaces the flat lib.categoryPolicy / lib.categoryWarnings (2.0).
  # Warnings walk helpers and policy toolPolicies are private;
  # stdlib/devenv.nix imports those files directly.
  categories = categories // {
    policy = removeAttrs (import ./category-policy.nix { inherit lib; }) [ "toolPolicies" ];
    warnings = removeAttrs (import ./category-warnings.nix { inherit lib; }) [
      "categoryHasPrefix"
      "pathHasPrefix"
      "siblingsOf"
      "unusedPaths"
      "unusedWarnings"
      "usageTools"
      "moduleFor"
    ];
  };
  # Managed .gitignore section from the enabled stack (templates + declarations).
  gitignore = import ./gitignore.nix { inherit lib; };
  # Flat lists of devenv languages.* / services.* ids (category scaffold source).
  devenvSupported = import ./devenv-supported.nix;
  harness = import ./harness.nix { inherit lib categories; };

  # First-class linter catalog (treefmt vs prek backends). Options live at
  # linters.* via modules/linters — parallel to languages.*.
  linters = import ./linters.nix { inherit lib; };

  # Skill declarations (stdlib/skills.nix): the schema, catalog reader, lock
  # checks and the skills:install / skills:update shell. stdlib.devenv.load
  # lowers a skills directory into skills.<name>.enable options + those tasks.
  skills = import ./skills.nix {
    inherit lib;
    stdlib = self;
  };

  # Tool declarations (stdlib/tool.nix): the schema, and what reads it.
  mkTool = {
    inherit
      (import ./tool.nix {
        inherit lib;
        stdlib = self;
      })
      meta
      applyLocal
      specs
      specsWith
      installKinds
      upgradeKinds
      policyArgOf
      normalizePath
      pathString
      pathFromCategory
      refsFromSpecs
      tasks
      ;
  };
  # Version-gate helpers (#216): parse/satisfies/assertMin + the minVersion gate.
  tool.version =
    (import ./tool.nix {
      inherit lib;
      stdlib = self;
    }).version;
  # Non-nixpkgs release fetch helpers for install.kind = binary.
  binary = import ./binary.nix { inherit lib; };
  # Tool-declared devenv tasks + preset export/compose helpers.
  tasks = import ./tasks.nix { inherit lib; };
  # Public nix-unit:test task id + module. JUnit reporter is private
  # (stdlib/private/nix-unit-junit.py) — run the task, not the script.
  nixUnit = import ./nix-unit.nix { inherit lib; };

  inherit (load) discover;
  # Fail-closed obligations: helpers and the devenv module declaring
  # stdlib.policy.*. Loaded by devenv.load; also exported for inspection.
  policy = import ./policy.nix { inherit lib; };
  # Tools + presets as devenv modules: stdlib/devenv.nix. The loader hands
  # this attrset to leaves and modules as `stdlib`.
  devenv.load =
    (import ./devenv.nix {
      inherit lib;
      stdlib = self;
    }).load;
})
