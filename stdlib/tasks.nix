# Tool-declared devenv tasks and preset composition helpers.
#
# Tools declare named task leaves on the mkTool spec (`tasks`). Leaf names are
# qualified as "<tool>:<leaf>" (e.g. mr-boxington:gc). Presets export those
# tasks into the devenv task graph and/or compose before/after edges around an
# anchor task to form development workflows.
#
# See docs (Context): docs/content/stdlib.md (tool `tasks`, preset `exportTasks`
# and `workflows`).
{ lib }:
let
  taskId = toolName: leaf: "${toolName}:${leaf}";

  mkTaskRef = toolName: leaf: {
    _type = "task-ref";
    id = taskId toolName leaf;
    tool = toolName;
    inherit leaf;
  };

  # Nested refs so callers write `tasks.mr-boxington.gc` after refsFromSpecs.
  # Pass moduleArgs: a function-valued tasks declaration is resolved before
  # its leaf names are listed. Attrset declarations ignore moduleArgs.
  refsFromSpecs =
    discovered: moduleArgs:
    lib.foldl' (
      tree: d:
      let
        inherit (d.spec) name;
        leaves = builtins.attrNames (resolve moduleArgs (d.spec.tasks or { }));
      in
      if leaves == [ ] then
        tree
      else
        lib.recursiveUpdate tree (
          lib.setAttrByPath [ name ] (
            lib.listToAttrs (map (leaf: lib.nameValuePair leaf (mkTaskRef name leaf)) leaves)
          )
        )
    ) { } discovered;

  normalizeTaskId =
    item:
    if builtins.isString item then
      item
    else if builtins.isAttrs item && item._type or null == "task-ref" then
      item.id
    else if builtins.isAttrs item && item ? id then
      item.id
    else
      throw "stdlib.tasks: expected a task id string or task-ref";

  # Resolve a tasks declaration (attrset or moduleArgs → attrset).
  resolve =
    moduleArgs: decl:
    if decl == null || decl == { } then
      { }
    else if builtins.isFunction decl then
      decl moduleArgs
    else if builtins.isAttrs decl then
      decl
    else
      throw "stdlib.tasks: expected an attrset or moduleArgs → attrset";

  # Keep only selected leaf names (unqualified). null = all.
  select =
    only: tasks:
    if only == null then tasks else lib.filterAttrs (leaf: _: builtins.elem leaf only) tasks;

  # Qualify leaf names under the tool namespace. Already-qualified keys pass through.
  qualify =
    toolName: tasks:
    lib.mapAttrs' (
      leaf: body:
      let
        id = if lib.hasInfix ":" leaf then leaf else taskId toolName leaf;
      in
      lib.nameValuePair id body
    ) tasks;

  # Build config.tasks attrs for one tool's declaration.
  lower =
    {
      name,
      tasks ? { },
      only ? null,
      moduleArgs ? { },
    }:
    qualify name (select only (resolve moduleArgs tasks));

  # The reserved payload a tool-ref carries (stdlib/tool.nix refsFromSpecs).
  # Nested refs merge around it, never into it. Keep the layout in sync with
  # stdlib/tool.nix refsFromSpecs and stdlib/preset.nix refPath.
  refPayload =
    item:
    if builtins.isAttrs item && item ? _ref && builtins.isAttrs item._ref then item._ref else null;

  # Tool paths reachable under a ref tree, used to explain a category export.
  leafPathsUnder =
    tree:
    if refPayload tree != null then
      [ (tree._ref.path or [ ]) ]
    else if builtins.isAttrs tree then
      lib.concatMap leafPathsUnder (builtins.attrValues tree)
    else
      [ ];

  categoryExport =
    item:
    let
      leaves = lib.filter (path: path != [ ]) (leafPathsUnder item);
    in
    "stdlib.tasks.export: that ref is a category, not a tool. Export one of its tools: ${
      lib.concatStringsSep ", " (map (path: lib.concatStringsSep "." path) leaves)
    }";

  # Normalize exportTasks items:
  #   - tool-ref (refsFromSpecs) → export all leaves from its `_ref` payload
  #   - { tool = <ref|name>; only = [ "gc" ]; } → subset
  #   - { name = <tool>; only? } / string tool name → export all
  # A category ref (a node holding tool refs) is an error: export a leaf.
  normalizeExport =
    item:
    if refPayload item != null then
      {
        inherit (refPayload item) name tasks;
        only = null;
      }
    else if builtins.isAttrs item && (item._type or null) == "tool-ref" then
      # Plain ref from mkRef/refsFromPaths: a leaf, no task payload.
      {
        name =
          if item ? path then
            lib.last item.path
          else
            throw "stdlib.tasks.export: tool-ref has no path; a loader ref carries it under the reserved `_ref` payload, so pass the ref itself instead of reading tools.<...>.path";
        only = null;
        tasks = null;
      }
    else if builtins.isAttrs item && item ? tool then
      let
        inherit (item) tool;
        payload = refPayload tool;
        isCategory = payload == null && builtins.isAttrs tool && leafPathsUnder tool != [ ];
        name =
          if payload != null then
            payload.name
          else if builtins.isAttrs tool && tool ? name then
            tool.name
          else if builtins.isString tool then
            tool
          else if builtins.isAttrs tool && tool ? path then
            lib.last tool.path
          else
            throw "stdlib.tasks.export: tool must be a tool-ref, mkTool meta, or name";
        tasks = if payload != null then payload.tasks else null;
      in
      if isCategory then
        throw (categoryExport tool)
      else
        {
          inherit name tasks;
          only = item.only or null;
        }
    else if builtins.isAttrs item && item ? name && !(builtins.isString item.name) then
      # A bare category node with a child tool named `name`: report the
      # category instead of coercing the child ref as an export item.
      throw (categoryExport item)
    else if builtins.isAttrs item && item ? name then
      {
        inherit (item) name;
        only = item.only or null;
        tasks = item.tasks or null;
      }
    else if builtins.isString item then
      {
        name = item;
        only = null;
        tasks = null;
      }
    else if builtins.isAttrs item then
      throw (categoryExport item)
    else
      throw "stdlib.tasks.export: expected a tool-ref or { tool, only? }";

  # Look up a discovered tool spec by leaf name.
  specByName =
    discovered: name:
    let
      hit = lib.findFirst (d: d.spec.name == name) null discovered;
    in
    if hit == null then null else hit.spec;

  # Lower exportTasks against discovered tool specs, or against tasks embedded
  # on tool-refs from refsFromSpecs (so load may omit tool roots).
  export =
    {
      items ? [ ],
      discovered ? [ ],
      moduleArgs ? { },
    }:
    let
      parts = map (
        raw:
        let
          item = normalizeExport raw;
          spec = specByName discovered item.name;
          tasks =
            if item.tasks != null then
              item.tasks
            else if spec != null then
              spec.tasks or { }
            else
              throw "stdlib.tasks.export: unknown tool ${item.name}";
        in
        lower {
          inherit (item) name only;
          inherit moduleArgs tasks;
        }
      ) items;
    in
    lib.foldl' lib.recursiveUpdate { } parts;

  # Merge task attrsets: concatenate/dedupe before/after edges; last-wins elsewhere.
  # Used by compose/workflows and when presets merge exported bodies with composed edges.
  mergeEdges =
    sets:
    lib.zipAttrsWith (
      _: bodies:
      lib.zipAttrsWith (
        key: values:
        if key == "before" || key == "after" then lib.unique (lib.concatLists values) else lib.last values
      ) bodies
    ) sets;

  # Compose before/after edges around an anchor task.
  # Satellite tasks declare the edge (doctor.before = [ build ], gc.after = [ build ]).
  compose =
    {
      around,
      before ? [ ],
      after ? [ ],
    }:
    let
      around' = normalizeTaskId around;
      before' = map normalizeTaskId before;
      after' = map normalizeTaskId after;
    in
    mergeEdges (
      map (b: {
        ${b}.before = [ around' ];
      }) before'
      ++ map (a: {
        ${a}.after = [ around' ];
      }) after'
    );

  # Lower a list of workflow attrs (same shape as compose).
  workflows = items: mergeEdges (map compose items);

  # True when the host module system declares `options.tasks` (devenv).
  hostHasTasks = moduleArgs: (moduleArgs.options or { }) ? tasks;
in
{
  inherit
    taskId
    mkTaskRef
    refsFromSpecs
    normalizeTaskId
    resolve
    select
    qualify
    lower
    normalizeExport
    specByName
    export
    mergeEdges
    compose
    workflows
    hostHasTasks
    ;
}
