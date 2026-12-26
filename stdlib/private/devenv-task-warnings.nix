# Warnings for workflow anchors missing from the merged task graph and for
# cycles among before/after edges. Evaluation continues; devenv reports cycles
# as errors when it runs the task graph.
{ lib, tasksLib }:
{ decls }:
{
  config,
  options,
  ...
}:
let
  tasks = config.tasks or { };
  processes = config.processes or { };

  target =
    ref:
    let
      m = builtins.match "(.*)@(started|ready|succeeded|completed)" ref;
    in
    if m == null then ref else builtins.head m;

  exists =
    id:
    tasks ? ${id}
    || (
      lib.hasPrefix "devenv:processes:" id
      && options ? processes
      && processes ? ${lib.removePrefix "devenv:processes:" id}
    );

  applied = lib.filter (
    decl:
    decl ? workflows
    && lib.attrByPath (
      decl.path
      ++ [
        "result"
        "applied"
      ]
    ) false (config.presets or { })
  ) decls;

  anchorWarnings = lib.unique (
    lib.concatMap (
      decl:
      lib.concatMap (
        workflow:
        let
          anchor = target (tasksLib.normalizeTaskId workflow.around);
          hasEdges = (workflow.before or [ ]) != [ ] || (workflow.after or [ ]) != [ ];
        in
        lib.optional (hasEdges && !(exists anchor))
          "preset ${decl.name}: workflow anchor ${anchor} is not a defined task; define tasks.\"${anchor}\" or change the workflow"
      ) decl.workflows
    ) applied
  );

  edges =
    task: field:
    let
      value = if builtins.isAttrs task then task.${field} or [ ] else [ ];
    in
    if builtins.isList value then map target (lib.filter builtins.isString value) else [ ];

  # Each edge points from a task to one that must run after it.
  pairs = lib.concatLists (
    lib.mapAttrsToList (
      id: task:
      map (next: {
        from = id;
        to = next;
      }) (edges task "before")
      ++ map (prev: {
        from = prev;
        to = id;
      }) (edges task "after")
    ) tasks
  );

  graph = lib.zipAttrsWith (_: values: lib.unique (lib.concatLists values)) (
    map (p: {
      ${p.from} = [ p.to ];
    }) pairs
  );
  successors = id: graph.${id} or [ ];
  nodes = builtins.attrNames graph;

  reachable =
    start:
    lib.listToAttrs (
      map (x: lib.nameValuePair x.key true) (
        builtins.genericClosure {
          startSet = map (key: { inherit key; }) (successors start);
          operator = x: map (key: { inherit key; }) (successors x.key);
        }
      )
    );
  reach = lib.genAttrs nodes reachable;

  # A path from `start` back to `start`, following only nodes in its component.
  cyclePath =
    start: component:
    let
      walk =
        seen: node:
        if node == start && seen != [ ] then
          [ start ]
        else if builtins.elem node seen || !(builtins.elem node component) then
          null
        else
          let
            found = lib.findFirst (p: p != null) null (map (walk (seen ++ [ node ])) (successors node));
          in
          if found == null then null else [ node ] ++ found;
      found = lib.findFirst (p: p != null) null (map (walk [ start ]) (successors start));
    in
    [ start ] ++ (if found == null then [ start ] else found);

  cyclic = lib.filter (id: reach.${id} ? ${id}) nodes;

  components = lib.foldl' (
    acc: id:
    if lib.any (component: builtins.elem id component) acc then
      acc
    else
      acc
      ++ [
        (lib.filter (other: other == id || (reach.${id} ? ${other} && reach.${other} ? ${id})) cyclic)
      ]
  ) [ ] cyclic;

  cycleWarnings = map (
    component:
    "stdlib tasks: before/after cycle: ${lib.concatStringsSep " -> " (cyclePath (builtins.head component) component)}"
  ) components;
in
{
  config = lib.optionalAttrs ((options ? tasks) && (options ? warnings)) {
    warnings = anchorWarnings ++ cycleWarnings;
  };
}
