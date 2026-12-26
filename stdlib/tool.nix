# Tool declarations: the schema, its validation, and the devenv module the
# loader builds from one.
#
# A tool file returns a declaration: an attrset, or a function of `lib` and
# `stdlib` that returns one. Its `project` payload is devenv config applied
# when tools.<leaf>.enable is set. Inclusion uses nested attrpath refs
# (tools.python.lint.pyright), same idea as presets.
#
# Categories and the loader live on stdlib/default.nix.
{
  lib,
  # The published attrset, handed to tool files that name `stdlib`.
  # stdlib/default.nix passes itself.
  stdlib ? import ./default.nix { inherit lib; },
  # Category tree and policies that tool categories resolve against. The
  # loader passes the pin merged with a load.categories overlay.
  categories ? import ./categories.nix { inherit lib; },
  categoryPolicy ? import ./category-policy.nix { inherit lib categories; },
  # Obligation ids a declaration may provide. The loader passes the pin table
  # plus consumer extra ids (stdlib/obligations.nix).
  obligationTable ? import ./obligations.nix { inherit lib; },
}:
let
  leafLib = import ./leaf.nix { inherit lib; };
  tasksLib = import ./tasks.nix { inherit lib; };
  versionLib = import ./tool-version.nix { inherit lib; };
  execLib = import ./assert/exec.nix { inherit lib; };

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

  # Fields a tool file may declare. Anything else is an error.
  declarationFields = [
    "name"
    "category"
    "description"
    "install"
    "upgrade"
    "project"
    "tasks"
    "dependsOn"
    "requiresSkills"
    "provides"
    "defaultEnable"
    "categoryPolicy"
    "options"
    "imports"
    "gitignore"
    "minVersion"
  ];

  # Arguments a tool file may name.
  leafArgs = { inherit lib stdlib; };

  require = cond: message: if cond then true else throw message;

  # `gitignore` is a list of strings: patterns, comments or negations this
  # tool adds to the managed .gitignore section while it is enabled.
  checkGitignore =
    name: entries:
    if builtins.isList entries && lib.all builtins.isString entries then
      entries
    else
      throw "mkTool ${name}: gitignore must be a list of strings";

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

  # Like refsFromPaths, but attach a reserved `_ref` payload ({ path; name;
  # tasks }) to each tool so preset `exportTasks` can lower leaves even when
  # devenv.load omitted tool roots (discoveredTools empty).
  #
  # The payload is the only thing a ref carries: a nested tool named `tasks`,
  # `name`, `path` or `_type` cannot overwrite it (#184), and `_ref` itself is
  # reserved and rejected as a path segment. Inclusion still keys on the
  # payload's path. Keep the payload layout in sync with stdlib/tasks.nix
  # refPayload and stdlib/preset.nix refPath.
  refsFromSpecs =
    discovered:
    let
      paths = map (d: d.spec.path) discovered;
      ids = map pathString paths;
      dupes = lib.unique (lib.filter (id: lib.count (x: x == id) ids > 1) ids);
      reserved = lib.filter (path: builtins.elem "_ref" path) paths;
    in
    if dupes != [ ] then
      throw (
        (import ./assert/messages.nix { inherit lib; })."MSG-LOAD-DUP".format {
          path = lib.concatStringsSep ", " dupes;
        }
      )
    else if reserved != [ ] then
      throw "mkTool: _ref is reserved and cannot be a tool path segment: ${toString reserved}"
    else
      lib.foldl' (
        tree: d:
        let
          path = normalizePath d.spec.path;
        in
        lib.recursiveUpdate tree (
          lib.setAttrByPath path {
            _ref = {
              inherit (d.spec) name;
              inherit path;
              tasks = d.spec.tasks or { };
            };
          }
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
      # Skill refs (skills.<name>) or plain names this tool needs.
      requiresSkills = map (
        item:
        if builtins.isString item then
          item
        else if builtins.isAttrs item && item._type or null == "skill-ref" then
          item.name
        else
          throw "mkTool ${name}: requiresSkills takes skill refs (skills.<name>) or names"
      ) (spec.requiresSkills or [ ]);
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
    # Prefer the stdlib/binary.nix builders over ad-hoc stdlib package modules.
    assert require (
      kind != "binary" || (install ? package && builtins.isFunction install.package)
    ) "mkTool ${name}: install.kind = binary requires install.package (a pkgs → derivation function)";
    assert require (
      lib.last path == name
    ) "mkTool ${name}: path ${pathString path} must end with the tool leaf name";
    # Version gates (#216): minVersion must be parseable and only on kinds with
    # a probeable CLI. The probe itself runs in applyLocal, when enabled.
    assert require
      (
        !(spec ? minVersion)
        || (
          builtins.isString spec.minVersion
          && spec.minVersion != ""
          && versionLib.parse spec.minVersion != null
        )
      )
      "mkTool ${name}: minVersion must be a parseable version string (e.g. \"1.2.0\"), got ${
        toString (spec.minVersion or null)
      }";
    assert require
      (
        !(spec ? minVersion)
        || builtins.elem kind [
          "nix"
          "binary"
          "catalog"
        ]
      )
      "mkTool ${name}: minVersion needs an install kind with a CLI to probe (nix, binary or catalog), not ${kind}";
    spec
    // {
      inherit
        name
        category
        path
        ;
      categoryNode = node;
      defaultEnable = spec.defaultEnable or false;
      dependsOn = spec.dependsOn or [ ];
      inherit requiresSkills;
      # Obligation ids this tool covers while it is enabled.
      provides = spec.provides or [ ];
      # Declared devenv task leaves (unqualified). Empty means none.
      # Attrset or moduleArgs → attrset; lowered as "<name>:<leaf>".
      tasks = spec.tasks or { };
      # Lines this tool contributes to the managed .gitignore section.
      gitignore = checkGitignore name (spec.gitignore or [ ]);
    };

  enableOption =
    checked:
    lib.mkOption {
      type = lib.types.bool;
      default = checked.defaultEnable;
      description =
        "Enable the ${checked.name} tool (${checked.category})"
        + (if checked ? description then ": ${checked.description}" else ".");
    };

  # Argument for categoryPolicy.toolAssertions from a tool spec/meta.
  # Explicit `categoryPolicy` (including false = unbound) always wins —
  # Nix `or` only falls through on null/missing, so false is preserved.
  # Otherwise only dotted tool categories (lang.* / services.*) bind — bare
  # organizational categories like "shell" must not collide with language
  # policy ids after the devenv language scaffold. A bare category binds only
  # a `categoryPolicy` annotated on its own node (overlay nodes; pin bare
  # nodes have none).
  policyArgOf =
    checked:
    checked.categoryPolicy or (
      if builtins.isString checked.category && lib.hasInfix "." checked.category then
        checked.category
      else
        (checked.categoryNode or { }).categoryPolicy or null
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
      # A required skill must be declared by the loaded catalog and enabled.
      # `options.skills` is static: checking it does not read config. Callers
      # that evaluate applyLocal without `options` (unit fixtures) just get
      # the assertion.
      skillDeps = checked.requiresSkills;
      hostOptions = moduleArgs.options or { };
      skillDeclared = dep: (hostOptions.skills or { }) ? ${dep};
      # Only define skills.* when the host has the options (the assertion
      # below carries the friendly message otherwise).
      skillEnable =
        let
          enabled = lib.filter skillDeclared skillDeps;
        in
        lib.optionalAttrs ((hostOptions ? skills) && enabled != [ ]) {
          # Default priority: a user's explicit false wins and the
          # assertion below then carries the friendly message.
          skills = lib.genAttrs enabled (_: {
            enable = lib.mkDefault true;
          });
        };
      skillAssertions = map (dep: {
        assertion = skillDeclared dep && moduleArgs.config.skills.${dep}.enable;
        message =
          if skillDeclared dep then
            "tools.${checked.name}.enable requires skills.${dep}.enable"
          else
            "tools.${checked.name}.enable requires skill ${dep}, but no skill declaration named ${dep} is loaded";
      }) skillDeps;
      policyAssertions = categoryPolicy.toolAssertions moduleArgs.config (policyArgOf checked);
      # Exec asserts are opt-in (#216, #306): one formula with the option
      # module (stdlib/assert/exec.nix); the env path is impure, so in pure
      # evaluation only the option enables probing.
      execEnabled = execLib.effectiveEnable {
        enable = moduleArgs.config.stdlib."assert".exec.enable or false;
      };
      versionAssertions = versionLib.gate {
        inherit execEnabled;
        pkgs = moduleArgs.pkgs or { };
        spec = checked;
      };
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
      # The managed .gitignore section is an optional host surface (declared by
      # stdlib.gitignore.optionsModule). Only lower a non-empty declaration.
      gitignoreConfig =
        if (moduleArgs.options.stdlib or { }) ? gitignore && checked.gitignore != [ ] then
          {
            stdlib.gitignore.declarations = [
              {
                inherit (checked) name gitignore;
                entries = checked.gitignore;
              }
            ];
          }
        else
          { };
    in
    {
      # A spec's own `options` ride in as their own module: merging them here
      # with `//` would let a spec that declares tools.<name>.<knob> replace
      # the whole `tools` attrset and drop the generated enable option.
      # Inline modules inherit the outer `_file`, so declarations still point
      # at the tool file.
      imports = (spec.imports or [ ]) ++ lib.optional (spec ? options) { inherit (spec) options; };
      options = {
        tools.${checked.name}.enable = enableOption checked;
      };
      config = lib.mkIf cfgEnable (
        lib.mkMerge [
          (lib.optionalAttrs (deps != [ ]) {
            tools = lib.genAttrs deps (_: {
              enable = true;
            });
          })
          skillEnable
          {
            assertions =
              (map (dep: {
                assertion = moduleArgs.config.tools.${dep}.enable;
                message = "tools.${checked.name}.enable requires tools.${dep}.enable";
              }) deps)
              ++ skillAssertions
              ++ policyAssertions
              ++ versionAssertions;
          }
          rendered
          taskConfig
          gitignoreConfig
        ]
      );
    };

  # What a declaration gets from install.kind when it leaves a field out.
  # nix and binary tools add their package to the devenv shell unless the
  # declaration brings its own `project`.
  withKindDefaults =
    decl:
    let
      kind = (decl.install or { }).kind or null;
    in
    if kind == "nix" then
      {
        upgrade = "flake";
        project =
          { pkgs, ... }:
          {
            packages = [ pkgs.${decl.install.attr} ];
          };
      }
      // decl
    else if kind == "binary" then
      {
        upgrade = "self";
        project =
          { pkgs, ... }:
          {
            packages = [ (decl.install.package pkgs) ];
          };
      }
      // decl
    else if kind == "project" then
      { upgrade = "none"; } // decl
    else
      decl;

  # The checked spec for one declaration. `file` names it in error messages.
  fromDeclaration =
    file: decl:
    let
      checked = leafLib.checkFields {
        what = "tool";
        inherit file;
        known = declarationFields;
      } decl;
      provides = obligationTable.checkProvides {
        what = "tool";
        inherit file;
      } (checked.provides or [ ]);

      spec = meta (withKindDefaults (checked // { inherit provides; }));
    in
    {
      inherit file;
      # seq: an unknown obligation id or a malformed gitignore declaration
      # fails when the tool is read, not when something first asks for it.
      spec = builtins.seq provides (builtins.seq spec.gitignore spec);
    };

  # Read one tool file without evaluating any devenv module. `skills` are the
  # nested skill refs of the loaded catalog (stdlib.skills.refsFromSpecs), so a
  # declaration can write `requiresSkills = [ skills.egm-lite ]`.
  readLeaf =
    {
      skills ? { },
    }:
    file:
    let
      raw = import file;
      named = if builtins.isFunction raw then builtins.functionArgs raw else { };
      decl =
        if builtins.isFunction raw then leafLib.call raw { } (leafArgs // { inherit skills; }) else raw;
    in
    if named ? config || named ? pkgs || named ? options then
      throw ''
        tool ${toString file}: this file is written as a devenv module (it names config, pkgs or options).
        A tool file returns a declaration: an attrset, or `{ lib, stdlib, ... }: { name = …; category = …; install = …; }`.
        Read config, pkgs and options in the `project` function.''
    else if !(builtins.isAttrs decl) then
      throw "tool ${toString file}: expected a declaration (an attrset), got ${builtins.typeOf decl}"
    else
      fromDeclaration file decl;

  # Read tool declarations without evaluating any devenv module.
  specsWith =
    {
      skills ? { },
    }:
    files:
    let
      discovered = map (readLeaf { inherit skills; }) files;
      names = map (d: d.spec.name) discovered;
      dupes = lib.unique (lib.filter (n: lib.count (x: x == n) names > 1) names);
    in
    if dupes != [ ] then
      throw (
        (import ./assert/messages.nix { inherit lib; })."MSG-LOAD-DUP".format {
          path = lib.concatStringsSep ", " (
            lib.unique (
              map (d: pathString d.spec.path) (lib.filter (d: builtins.elem d.spec.name dupes) discovered)
            )
          );
        }
      )
    else
      discovered;

  specs = specsWith { };

  # devenv module for one discovered tool. Project and task functions also
  # receive the arguments a tool file may name. `_file` makes the module
  # system report the tool file as the source of its definitions.
  moduleOf =
    d:
    {
      config,
      pkgs,
      options,
      ...
    }@moduleArgs:
    applyLocal (leafArgs // moduleArgs // { inherit config pkgs options; }) d.spec
    // {
      _file = toString d.file;
    };
in
{
  inherit
    meta
    applyLocal
    declarationFields
    fromDeclaration
    specs
    specsWith
    moduleOf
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
  # Version-gate helpers (#216).
  version = versionLib;
  # Re-export for callers that only import tool.nix.
  tasks = tasksLib;
}
