# mkTool — public tool constructor.
#
# One API for every tool. A tool file is a devenv module: its `project`
# payload is devenv config applied when tools.<leaf>.enable is set. Inclusion
# uses nested attrpath refs (tools.python.lint.pyright), same idea as presets.
#
# Call a tool file with `__stdlibMeta = true` to read the declaration without
# evaluating the module body.
#
# Categories and the loader live on stdlib/default.nix; this file is the
# tool schema.
{ lib }:
let
  categories = import ./categories.nix { inherit lib; };
  categoryPolicy = import ./category-policy.nix { inherit lib; };
  tasksLib = import ./tasks.nix { inherit lib; };

  installKinds = [
    "nix"
    "catalog"
    "vscode-extension"
    "docker-image"
    # In-repo binary (fetchzip / non-nixpkgs); install.package builds it.
    "binary"
    # Hook or project config only, with no discrete package pin.
    "project"
  ];

  upgradeKinds = [
    "flake"
    "catalog"
    "self"
    # No pin to bump; hook or project config only.
    "none"
  ];

  require = cond: message: if cond then true else throw message;

  # Attrpath segments for a tool. Accept a list, or a single undotted leaf.
  normalizePath =
    value:
    if builtins.isList value then
      assert lib.assertMsg (
        value != [ ] && lib.all builtins.isString value
      ) "mkTool path: expected a non-empty list of attrpath segments";
      value
    else if builtins.isString value then
      assert lib.assertMsg (
        value != "" && !(lib.hasInfix "." value)
      ) "mkTool path: use a segment list (e.g. [ \"python\" \"lint\" \"pyright\" ]), not a dotted string";
      [ value ]
    else
      throw "mkTool path: expected attrpath segments (list of strings) or one leaf name";

  pathString = path: lib.concatStringsSep "." path;

  # Public inclusion path from category + leaf name:
  # lang.python.linters + pyright → python.lint.pyright
  # cache + mr-boxington → cache.mr-boxington
  # profilers.cpu + samply → profilers.cpu.samply
  pathFromCategory =
    category: name:
    let
      segs = lib.splitString "." category;
      withoutLang = if segs != [ ] && builtins.head segs == "lang" then builtins.tail segs else segs;
      mapped = map (s: if s == "linters" then "lint" else s) withoutLang;
    in
    mapped ++ [ name ];

  mkRef = path: {
    _type = "tool-ref";
    path = normalizePath path;
  };

  # Nested attrset of refs so callers write `tools = [ tools.python.lint.pyright ]`.
  refsFromPaths =
    paths:
    lib.foldl' (
      tree: path: lib.recursiveUpdate tree (lib.setAttrByPath (normalizePath path) (mkRef path))
    ) { } paths;

  # Like refsFromPaths, but attach `name` + `tasks` from each spec so preset
  # `exportTasks` can lower leaves even when devenv.load omitted tool roots
  # (discoveredTools empty). Inclusion still keys only on `_type` + `path`.
  refsFromSpecs =
    discovered:
    let
      paths = map (d: d.spec.path) discovered;
      ids = map pathString paths;
      dupes = lib.unique (lib.filter (id: lib.count (x: x == id) ids > 1) ids);
    in
    if dupes != [ ] then
      throw "mkTool: duplicate tool attrpaths: ${toString dupes}"
    else
      lib.foldl' (
        tree: d:
        lib.recursiveUpdate tree (
          lib.setAttrByPath (normalizePath d.spec.path) (
            (mkRef d.spec.path)
            // {
              name = d.spec.name;
              tasks = d.spec.tasks or { };
            }
          )
        )
      ) { } discovered;

  meta =
    spec:
    let
      name = spec.name or (throw "mkTool: name is required");
      category = spec.category or (throw "mkTool ${name}: category is required");
      install = spec.install or (throw "mkTool ${name}: install is required");
      kind = install.kind or (throw "mkTool ${name}: install.kind is required");
      upgrade = spec.upgrade or (throw "mkTool ${name}: upgrade is required");
      # categories.resolve throws on an unknown path.
      node = categories.resolve category;
      path = if spec ? path then normalizePath spec.path else pathFromCategory category name;
    in
    assert require (builtins.elem kind installKinds)
      "mkTool ${name}: install.kind ${kind} is not one of ${toString installKinds}";
    assert require (builtins.elem upgrade upgradeKinds)
      "mkTool ${name}: upgrade ${upgrade} is not one of ${toString upgradeKinds}";
    assert require (node ? cardinality) "mkTool ${name}: unknown category ${category}";
    assert require (
      kind != "nix" || (install ? attr && builtins.isString install.attr && install.attr != "")
    ) "mkTool ${name}: install.kind = nix requires install.attr (a nixpkgs attribute name)";
    assert require (
      kind != "catalog" || (install ? name && builtins.isString install.name && install.name != "")
    ) "mkTool ${name}: install.kind = catalog requires install.name";
    assert require
      (
        kind != "vscode-extension"
        || (
          install ? publisher
          && builtins.isString install.publisher
          && install.publisher != ""
          && install ? extension
          && builtins.isString install.extension
          && install.extension != ""
        )
      )
      "mkTool ${name}: install.kind = vscode-extension requires install.publisher and install.extension";
    # Non-nixpkgs binary: tool owns the recipe via install.package (pkgs → drv).
    # Prefer binaryLeaf + stdlib/binary.nix builders over ad-hoc stdlib package modules.
    assert require (
      kind != "binary" || (install ? package && builtins.isFunction install.package)
    ) "mkTool ${name}: install.kind = binary requires install.package (a pkgs → derivation function)";
    assert require (
      lib.last path == name
    ) "mkTool ${name}: path ${pathString path} must end with the tool leaf name";
    spec
    // {
      inherit
        name
        category
        path
        ;
      categoryNode = node;
      dependsOn = spec.dependsOn or [ ];
      # Declared devenv task leaves (unqualified). Empty means none.
      # Attrset or moduleArgs → attrset; lowered as "<name>:<leaf>".
      tasks = spec.tasks or { };
    };

  enableOption =
    checked:
    lib.mkOption {
      type = lib.types.bool;
      default = checked.defaultEnable or false;
      description = "Enable the ${checked.name} tool (${checked.category}).";
    };

  # Argument for categoryPolicy.toolAssertions from a tool spec/meta.
  # Explicit `categoryPolicy` (including false = unbound) always wins —
  # Nix `or` only falls through on null/missing, so false is preserved.
  # Otherwise only dotted tool categories (lang.* / services.*) bind — bare
  # organizational categories like "shell" must not collide with language
  # policy ids after the devenv language scaffold.
  policyArgOf =
    checked:
    checked.categoryPolicy or (
      if builtins.isString checked.category && lib.hasInfix "." checked.category then
        checked.category
      else
        null
    );

  # devenv module for one tool: tools.<name>.enable gates the `project` payload.
  # When the tool declares `tasks` and the host has options.tasks, those leaves
  # are lowered automatically on enable (presets may also export/compose).
  applyLocal =
    moduleArgs: spec:
    let
      checked = meta spec;
      cfgEnable = moduleArgs.config.tools.${checked.name}.enable;
      raw = spec.project or { };
      rendered = if builtins.isFunction raw then raw moduleArgs else raw;
      deps = checked.dependsOn;
      policyAssertions = categoryPolicy.toolAssertions moduleArgs.config (policyArgOf checked);
      # Static `tasks` key: mkIf pushes down attr names even when disabled, so
      # testing the lowered value here would evaluate disabled declarations.
      taskConfig =
        if tasksLib.hostHasTasks moduleArgs then
          {
            tasks = tasksLib.lower {
              inherit (checked) name tasks;
              inherit moduleArgs;
            };
          }
        else
          { };
    in
    {
      imports = spec.imports or [ ];
      options = {
        tools.${checked.name}.enable = enableOption checked;
      }
      // (spec.options or { });
      config = lib.mkIf cfgEnable (
        lib.mkMerge [
          (lib.optionalAttrs (deps != [ ]) {
            tools = lib.genAttrs deps (_: {
              enable = true;
            });
          })
          {
            assertions =
              (map (dep: {
                assertion = moduleArgs.config.tools.${dep}.enable;
                message = "tools.${checked.name}.enable requires tools.${dep}.enable";
              }) deps)
              ++ policyAssertions;
          }
          rendered
          taskConfig
        ]
      );
    };

  # Nix package leaf: install.kind = nix, package is pkgs.<attr>.
  # Enabling the tool adds the package to the devenv shell. A `project`
  # payload from the caller replaces that default.
  nixLeaf =
    args: spec:
    let
      base = {
        inherit (spec) name category;
        install = {
          kind = "nix";
          inherit (spec) attr;
        };
        upgrade = spec.upgrade or "flake";
        defaultEnable = spec.defaultEnable or false;
        dependsOn = spec.dependsOn or [ ];
        project =
          spec.project or (
            { pkgs, ... }:
            {
              packages = [ pkgs.${spec.attr} ];
            }
          );
      }
      // lib.optionalAttrs (spec ? path) { inherit (spec) path; }
      // lib.optionalAttrs (spec ? categoryPolicy) { inherit (spec) categoryPolicy; }
      // lib.optionalAttrs (spec ? tasks) { inherit (spec) tasks; };
    in
    if args.__stdlibMeta or false then meta base else applyLocal args base;

  # Non-nixpkgs binary leaf: install.kind = binary, install.package = pkgs → drv.
  # Builders live in stdlib/binary.nix; the tool file supplies pins/hashes.
  # Enabling the tool adds the package to the devenv shell. A `project`
  # payload from the caller replaces that default.
  binaryLeaf =
    args: spec:
    let
      package = spec.package or (throw "binaryLeaf ${spec.name or "<unnamed>"}: package is required");
      base = {
        inherit (spec) name category;
        install = {
          kind = "binary";
          inherit package;
        };
        upgrade = spec.upgrade or "self";
        defaultEnable = spec.defaultEnable or false;
        dependsOn = spec.dependsOn or [ ];
        project =
          spec.project or (
            { pkgs, ... }:
            {
              packages = [ (package pkgs) ];
            }
          );
      }
      // lib.optionalAttrs (spec ? path) { inherit (spec) path; }
      // lib.optionalAttrs (spec ? categoryPolicy) { inherit (spec) categoryPolicy; }
      // lib.optionalAttrs (spec ? tasks) { inherit (spec) tasks; }
      // lib.optionalAttrs (spec ? imports) { inherit (spec) imports; };
    in
    if args.__stdlibMeta or false then meta base else applyLocal args base;

  # Read tool declarations without evaluating the devenv module bodies.
  specs =
    files:
    let
      discovered = map (file: {
        inherit file;
        spec = import file {
          inherit lib;
          # Tool files name pkgs and config in their signature. The meta
          # probe never reads these.
          pkgs = { };
          config = { };
          __stdlibMeta = true;
        };
      }) files;
      names = map (d: d.spec.name) discovered;
      dupes = lib.unique (lib.filter (n: lib.count (x: x == n) names > 1) names);
    in
    if dupes != [ ] then throw "mkTool: duplicate tool name(s): ${toString dupes}" else discovered;
in
{
  inherit
    meta
    applyLocal
    nixLeaf
    binaryLeaf
    specs
    installKinds
    upgradeKinds
    policyArgOf
    normalizePath
    pathString
    pathFromCategory
    mkRef
    refsFromPaths
    refsFromSpecs
    ;
  # Re-export for callers that only import tool.nix.
  tasks = tasksLib;
}
