# Preset and tool discovery for the devenv loader (see stdlib/devenv.nix).
{
  lib,
  stdlib,
  leafLib,
  obligations,
  presetLib,
  toolLib,
  loadLib,
}:
let
  leafArgs = { inherit stdlib; };
  messages = import ../assert/messages.nix { inherit lib; };
  # Collect .nix files with path segments relative to `root`, prefixed by the
  # root directory basename (presets/python/lint/ruff.nix → python.lint.ruff).
  collect =
    root: prefix:
    let
      entries = builtins.readDir root;
      names = lib.sort (a: b: a < b) (builtins.attrNames entries);
      files = lib.filter (
        name: entries.${name} == "regular" && lib.hasSuffix ".nix" name && !(lib.hasPrefix "_" name)
      ) names;
      # Skip colocated tests/ suites (tools|presets/**/tests/{unit,integration}).
      dirs = lib.filter (
        name: entries.${name} == "directory" && !(lib.hasPrefix "_" name) && name != "tests"
      ) names;
    in
    # default.nix is the directory attrpath (presets/<dir>/default.nix → <dir>).
    # Any other file adds its stem (presets/<dir>/<name>.nix → <dir>.<name>).
    map (
      name:
      let
        segment = lib.removeSuffix ".nix" name;
      in
      {
        file = root + "/${name}";
        path = if segment == "default" then prefix else prefix ++ [ segment ];
      }
    ) files
    ++ lib.concatMap (name: collect (root + "/${name}") (prefix ++ [ name ])) dirs;

  # Fields a preset file may declare. Anything else is an error.
  presetFields = [
    "path"
    "description"
    "when"
    "requires"
    "tools"
    "includes"
    "provides"
    "project"
    "module"
    "exportTasks"
    "workflows"
    "defaultEnable"
    "categoryPolicy"
    "extraOptions"
    "gitignore"
  ];

  # A preset file is a declaration: an attrset, or a function that returns
  # one. A function always receives `lib` and `tools` (tool refs); it may also
  # name `presets` (preset refs, for includes) and `stdlib`.
  loadEntry =
    entry: tools: presets:
    let
      raw = import entry.file;
      decl =
        if builtins.isFunction raw then
          leafLib.call raw { inherit lib tools; } (leafArgs // { inherit presets; })
        else
          raw;
      # The file location is the preset's identity, so `path` is optional. A
      # declared path must match it. Normalizing the location too rejects a
      # file name whose stem is empty or holds a dot: one segment is one level.
      location = presetLib.normalizePath entry.path;
      declared = presetLib.normalizePath decl.path;
      # Obligation ids this preset covers while it is applied.
      provides = obligations.checkProvides {
        what = "preset";
        inherit (entry) file;
      } (decl.provides or [ ]);
    in
    if !(builtins.isAttrs decl) then
      throw "stdlib.devenv.load: ${toString entry.file} must return a preset declaration (an attrset), got ${builtins.typeOf decl}"
    else if decl ? path && declared != entry.path then
      throw (
        "stdlib.devenv.load: ${toString entry.file} path ${presetLib.pathString declared} does not match file location ${presetLib.pathString entry.path}"
        # One category directory passed where a presets directory belongs
        # shows up as a declared path that only ends with the file location.
        + lib.optionalString (lib.hasSuffix ".${presetLib.pathString entry.path}" (presetLib.pathString declared)) "\nPass the directory that holds your category directories (./presets), not one category (./presets/${builtins.head declared})."
      )
    else
      # seq: an unknown obligation id fails when the preset is read.
      builtins.seq provides (
        leafLib.checkFields {
          what = "preset";
          inherit (entry) file;
          known = presetFields;
        } decl
        // {
          path = location;
          inherit provides;
          name = presetLib.pathString location;
          gitignore =
            if decl.gitignore or [ ] == [ ] then
              [ ]
            else if builtins.isList decl.gitignore && lib.all builtins.isString decl.gitignore then
              decl.gitignore
            else
              throw "stdlib.devenv.load: ${toString entry.file} gitignore must be a list of strings";
        }
      );

  # A tool may name skill refs (mkTool requiresSkills); pass them as
  # `{ toolRoots = [...]; skills = ...; }` or just the roots.
  refsOfTools =
    arg:
    let
      toolRoots = if builtins.isAttrs arg then arg.toolRoots else arg;
      skills = if builtins.isAttrs arg then arg.skills or { } else { };
    in
    toolLib.refsFromSpecs (toolLib.specsWith { inherit skills; } (loadLib.discover toolRoots));

  # A category root contributes its own directory name as the first segment
  # (presets/python → python.*).
  entriesOf =
    roots:
    lib.concatMap (
      root:
      let
        base = baseNameOf (toString root);
      in
      collect root [ base ]
    ) roots;

  # Attrpaths a preset includes. `includes` takes preset refs only.
  includePathsOf =
    decl:
    map (
      ref:
      if builtins.isAttrs ref && (ref._type or null) == "preset-ref" then
        presetLib.normalizePath ref.path
      else
        throw (
          messages."MSG-LOAD-INCLUDES".format {
            preset = decl.name;
            detail = "includes takes preset refs (for example presets.python.lint.ruff), not a ${builtins.typeOf ref}";
          }
        )
    ) (decl.includes or [ ]);

  includeIdsOf = decl: map presetLib.pathString (includePathsOf decl);

  # The first cycle among preset includes, as a list of ids, or null. Found
  # here because the module system would report it as infinite recursion.
  includeCycle =
    decls:
    let
      includedBy = lib.listToAttrs (map (decl: lib.nameValuePair decl.name (includeIdsOf decl)) decls);
      visit =
        seen: id:
        if lib.elem id seen then
          seen ++ [ id ]
        else
          lib.findFirst (found: found != null) null (map (visit (seen ++ [ id ])) (includedBy.${id} or [ ]));
    in
    lib.findFirst (found: found != null) null (map (visit [ ]) (builtins.attrNames includedBy));

  # What is wrong with one presets directory, as the message to throw, or
  # null. A presets directory holds category directories
  # (./presets/acme/baseline.nix → acme.baseline), so a preset file directly
  # inside it has no category. One category directory passed where the presets
  # directory belongs looks the same, and would load under names that lack
  # the category.
  presetDirProblem =
    dir:
    let
      direct = lib.filter (entry: toString (dirOf entry.file) == toString dir) (collect dir [ ]);
    in
    if direct == [ ] then
      null
    else
      ''
        stdlib.devenv.load: ${toString dir} holds preset files directly: ${
          lib.concatMapStringsSep ", " (entry: baseNameOf (toString entry.file)) direct
        }
        A presets directory holds one directory per category. Pass the directory that holds your category directories (./presets), not one category, or move the files into a category directory.'';

  entriesOfDirs =
    dirs:
    lib.concatMap (
      dir:
      let
        problem = presetDirProblem dir;
      in
      if problem != null then throw problem else collect dir [ ]
    ) dirs;

  declsOf = roots: declsFromEntries (entriesOf roots);

  declsFromEntries =
    entries: tools:
    let
      presets = presetLib.refsFromPaths (map (entry: entry.path) entries);
      decls = map (entry: loadEntry entry tools presets) entries;
      ids = map (decl: decl.name) decls;
      dupes = lib.filter (id: lib.count (x: x == id) ids > 1) (lib.unique ids);
      unknownIncludes = lib.filter (entry: entry.unknown != [ ]) (
        map (decl: {
          inherit decl;
          unknown = lib.filter (id: !(lib.elem id ids)) (includeIdsOf decl);
        }) decls
      );
      cycle = includeCycle decls;
    in
    if dupes != [ ] then
      throw (
        messages."MSG-LOAD-DUP".format {
          path = lib.concatStringsSep ", " dupes;
        }
      )
    else if unknownIncludes != [ ] then
      throw (
        lib.concatMapStringsSep "\n" (
          entry:
          messages."MSG-LOAD-INCLUDES".format {
            preset = entry.decl.name;
            detail = "includes name presets that are not loaded: ${lib.concatStringsSep ", " entry.unknown}";
          }
        ) unknownIncludes
      )
    else if cycle != null then
      throw (
        messages."MSG-LOAD-INCLUDES".format {
          preset = builtins.head cycle;
          detail = "includes form a cycle: ${lib.concatStringsSep " → " cycle}";
        }
      )
    else
      decls;

  # Nested preset refs from directory layout (no import — thin presets need tools).
  # loadEntry rejects declared paths that diverge from this filesystem identity.
  refsOf = roots: presetLib.refsFromPaths (map (entry: entry.path) (entriesOf roots));
in
{
  inherit
    collect
    presetFields
    loadEntry
    refsOfTools
    entriesOf
    includePathsOf
    includeIdsOf
    includeCycle
    presetDirProblem
    entriesOfDirs
    declsOf
    declsFromEntries
    refsOf
    ;
}
