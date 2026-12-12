# Preset helpers for the devenv loader (stdlib/devenv.nix): attrpath refs,
# tool-ref normalization, and realize (when vs requires, strict flag, category
# cardinality). Presets are thin declarations; there is no preset constructor.
# Preset identity is a nested attrpath (python.lint.ruff), not a flat string.
# Composability: one preset per tool by default; bundle only when tools must
# ship together (e.g. a compile cache and its cleaner). Multi-tool language stacks
# belong in consumer compositions (see presets/examples/).
{
  lib,
  categories ? import ./categories.nix { inherit lib; },
  toolLib ? import ./tool.nix { inherit lib; },
}:
let
  categoriesTree = categories.tree or categories;

  load = import ./load.nix { inherit lib; };

  # Attrpath segments for a preset. Accept a list, or a single undotted leaf name.
  normalizePath =
    value:
    if builtins.isList value then
      assert lib.assertMsg (
        value != [ ] && lib.all builtins.isString value
      ) "preset path: expected a non-empty list of attrpath segments";
      value
    else if builtins.isString value then
      assert lib.assertMsg (
        value != "" && !(lib.hasInfix "." value)
      ) "preset path: use a segment list (e.g. [ \"python\" \"lint\" \"ruff\" ]), not a dotted string";
      [ value ]
    else
      throw "preset path: expected attrpath segments (list of strings) or one leaf name";

  pathString = path: lib.concatStringsSep "." path;

  mkRef = path: {
    _type = "preset-ref";
    path = normalizePath path;
  };

  # Nested attrset of refs so callers write `presets.python.lint.ruff`.
  refsFromPaths =
    paths:
    lib.foldl' (
      tree: path: lib.recursiveUpdate tree (lib.setAttrByPath (normalizePath path) (mkRef path))
    ) { } paths;

  getPresetAttr =
    cfg: path: attr:
    lib.attrByPath (path ++ [ attr ]) null (cfg.presets or { });

  isExclusive = cardinality: cardinality == "exactly-one" || cardinality == "zero-or-one";

  indexTree =
    tree:
    let
      walk =
        path: node:
        let
          here = {
            inherit path;
            tools = node.tools or [ ];
          };
          children = node.children or { };
          below = lib.concatLists (lib.mapAttrsToList (name: child: walk (path ++ [ name ]) child) children);
        in
        [ here ] ++ below;
    in
    lib.concatLists (lib.mapAttrsToList (name: node: walk [ name ] node) tree);

  # Tool names live on mkTool specs. A few nodes also list `tools` in
  # categories.nix. Siblings are names that share one category path.
  registry =
    let
      fromTree = lib.concatMap (
        node:
        map (name: {
          inherit name;
          category = lib.concatStringsSep "." node.path;
        }) node.tools
      ) (indexTree categoriesTree);
      fromSpecs = map (found: {
        inherit (found.spec) name category;
      }) (toolLib.specs (load.discover [ ../tools ]));
    in
    fromTree ++ fromSpecs;

  grouped = lib.groupBy (entry: entry.category) registry;

  resolveCategory = dotted: if categories ? resolve then categories.resolve dotted else null;

  # A preset that selects more than one tool on an exactly-one / zero-or-one
  # node fails its requirements.
  registryFailures =
    presetName: selectedNames:
    lib.concatLists (
      lib.mapAttrsToList (
        category: entries:
        let
          names = lib.unique (map (entry: entry.name) entries);
          chosen = lib.filter (name: builtins.elem name selectedNames) names;
          node = resolveCategory category;
        in
        lib.optional (node != null && isExclusive node.cardinality && builtins.length chosen > 1) {
          assertion = false;
          message = "preset ${presetName}: category ${category} is ${node.cardinality} but selects ${lib.concatStringsSep ", " chosen}";
        }
      ) grouped
    );

  # Tool ref path: the reserved `_ref` payload wins over the top-level field,
  # which a nested tool can shadow (#184). Keep the payload layout in sync with
  # stdlib/tool.nix refsFromSpecs and stdlib/tasks.nix refPayload.
  refPath =
    item:
    let
      raw =
        if builtins.isAttrs item && item ? _ref && item._ref ? path then
          item._ref.path
        else if builtins.isAttrs item && item ? path then
          item.path
        else
          throw "preset tools: tool ref has no path; a loader ref carries it under the reserved `_ref` payload, so read the ref through exportTasks instead of tools.<...>.path";
    in
    toolLib.normalizePath raw;

  # tools= takes tool attrpath refs (same nesting as categories / presets),
  # never bare string literals like "pyright".
  normalizeTool =
    item:
    # A loader ref is recognized by its payload before any meta heuristic: a
    # child tool named `name` or `category` must not make the ref look like a
    # mkTool declaration (#184).
    if builtins.isAttrs item && item ? _ref && builtins.isAttrs item._ref && item._ref ? path then
      let
        path = toolLib.normalizePath item._ref.path;
      in
      {
        inherit path;
        name = lib.last path;
      }
    else if builtins.isAttrs item && item._type or null == "tool-ref" then
      let
        path = refPath item;
      in
      {
        inherit path;
        name = lib.last path;
      }
    else if builtins.isAttrs item && item ? path && !(item ? name && item ? category) then
      let
        path = refPath item;
      in
      {
        inherit path;
        name = lib.last path;
      }
    else if builtins.isList item then
      let
        path = toolLib.normalizePath item;
      in
      {
        inherit path;
        name = lib.last path;
      }
    else if builtins.isAttrs item && item ? name then
      let
        built =
          if item ? category && builtins.isAttrs (item.install or null) && item ? upgrade then
            toolLib.meta item
          else
            item;
        path =
          if built ? path then
            toolLib.normalizePath built.path
          else if built ? category then
            toolLib.pathFromCategory built.category built.name
          else
            [ built.name ];
      in
      {
        inherit (built) name;
        inherit path;
      }
    else if builtins.isString item then
      throw "preset tools: use attrpath refs (e.g. tools = [ tools.python.lint.pyright ]), not string literals"
    else
      throw "preset tools: expected a tool attrpath ref or mkTool attrset";

  normalizeTools =
    cfg: raw:
    let
      items = if builtins.isFunction raw then raw cfg else raw;
    in
    map normalizeTool items;

  predicate = cfg: value: if builtins.isFunction value then value cfg else value;

  checkRequires =
    cfg: reqs:
    map (
      req:
      let
        raw = req.assertion or false;
      in
      {
        assertion = if builtins.isFunction raw then raw cfg else raw;
        message = req.message or "preset requirement failed";
      }
    ) reqs;

  realize =
    {
      name,
      cfg ? { },
      enable ? true,
      strict ? true,
      globalStrict ? true,
      when ? (_: true),
      requires ? [ ],
      tools ? [ ],
    }:
    let
      triggered = enable && predicate cfg when;
      normalized = if triggered then normalizeTools cfg tools else [ ];
      selectedNames = map (tool: tool.name) normalized;
      checked =
        if triggered then checkRequires cfg (requires ++ registryFailures name selectedNames) else [ ];
      failed = lib.filter (req: !req.assertion) checked;
      useStrict = strict && globalStrict;
      strictFail = triggered && failed != [ ] && useStrict;
      applied = triggered && failed == [ ];
      inert = !applied;
      warnings =
        if triggered && !useStrict && failed != [ ] then
          map (req: "preset ${name} is inert: ${req.message}") failed
        else
          [ ];
      decision = {
        inherit
          name
          triggered
          applied
          inert
          warnings
          ;
        assertions = if triggered && useStrict then checked else [ ];
        includeTools = if applied then selectedNames else [ ];
      };
    in
    if strictFail then
      throw ''
        preset ${name} requirements failed:
        ${lib.concatMapStringsSep "\n" (req: "- ${req.message}") failed}
      ''
    else
      decision;
in
{
  inherit
    realize
    normalizePath
    pathString
    mkRef
    refsFromPaths
    normalizeTool
    normalizeTools
    getPresetAttr
    ;
}
