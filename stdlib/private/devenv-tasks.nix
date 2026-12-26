# Combines exportTasks and workflows from every applied preset into one set of
# devenv task definitions. An enabled tool remains the source of its own body;
# presets add only the fields and before/after edges that are missing.
{
  lib,
  stdlib,
  tasksLib,
}:
{
  decls,
  discoveredTools,
}:
{
  config,
  pkgs ? { },
  options,
  ...
}@moduleArgs:
let
  # Forward the module arguments that function-valued task declarations expect.
  taskArgs = moduleArgs // {
    inherit pkgs options;
  };
  taskDecls = lib.filter (decl: decl ? exportTasks || decl ? workflows) decls;
  applied = lib.filter (
    decl:
    lib.attrByPath (
      decl.path
      ++ [
        "result"
        "applied"
      ]
    ) false (config.presets or { })
  ) taskDecls;

  isProp =
    types: value:
    builtins.isAttrs value
    && value ? _type
    && builtins.isString value._type
    && builtins.elem value._type types;

  # Flatten module properties. `ordered` marks mkBefore/mkAfter/mkOrder values,
  # which keep their original definition.
  flatten =
    priority: value:
    if isProp [ "if" ] value then
      lib.optionals value.condition (flatten priority value.content)
    else if isProp [ "merge" ] value then
      lib.concatMap (flatten priority) value.contents
    else if isProp [ "override" ] value then
      flatten value.priority value.content
    else if isProp [ "order" ] value then
      [
        {
          inherit priority;
          inherit value;
          ordered = true;
        }
      ]
    else
      [
        {
          inherit priority value;
          ordered = false;
        }
      ];

  same =
    a: b:
    let
      result = builtins.tryEval (a == b);
    in
    result.success && result.value;

  uniqueDefs = lib.foldl' (
    acc: def: if lib.any (other: same other def) acc then acc else acc ++ [ def ]
  ) [ ];

  wrap = priority: value: if priority == 100 then value else lib.mkOverride priority value;

  combine = values: if builtins.length values == 1 then builtins.head values else lib.mkMerge values;

  toolTasks = lib.zipAttrsWith (_: bodies: lib.concatLists bodies) (
    map (
      d:
      lib.mapAttrs
        (
          _: body:
          map (def: def.value) (
            lib.filter (def: builtins.isAttrs def.value && !def.ordered) (flatten 100 body)
          )
        )
        (
          tasksLib.lower {
            inherit (d.spec) name tasks;
            moduleArgs = {
              inherit stdlib;
            }
            // taskArgs;
          }
        )
    ) (lib.filter (d: config.tools.${d.spec.name}.enable or false) discoveredTools)
  );

  entries = lib.concatMap (
    decl:
    let
      exported = tasksLib.export {
        items = decl.exportTasks or [ ];
        discovered = discoveredTools;
        moduleArgs = taskArgs;
      };
      composed = tasksLib.workflows (decl.workflows or [ ]);
    in
    lib.mapAttrsToList (id: body: {
      ${id} = [
        {
          inherit body;
          priority = 1000;
          workflow = false;
        }
      ];
    }) exported
    ++ lib.mapAttrsToList (id: body: {
      ${id} = [
        {
          inherit body;
          # Edges on a task this preset exports share the exported body's
          # default priority. Other workflow edges may target devenv tasks,
          # whose own definition would drop a default edge.
          priority = if builtins.hasAttr id exported then 1000 else 100;
          workflow = true;
        }
      ];
    }) composed
  ) applied;

  byTask = lib.zipAttrsWith (_: lists: lib.concatLists lists) entries;

  renderBody =
    toolDefs: defs:
    let
      toolPriority =
        if toolDefs == [ ] then null else lib.foldl' lib.min 9999 (map (d: d.priority) toolDefs);
      remaining = lib.filter (
        def: !(toolPriority != null && toolPriority < 1000 && def.priority == 1000)
      ) defs;
    in
    map (def: wrap def.priority def.value) (uniqueDefs remaining);

  renderEdges =
    toolDefs: defs:
    let
      plain = def: !def.ordered && builtins.isList def.value;
    in
    if lib.all plain (toolDefs ++ defs) then
      let
        toolPriority =
          if toolDefs == [ ] then null else lib.foldl' lib.min 9999 (map (d: d.priority) toolDefs);
        # Workflow edges add to an enabled tool's edges instead of being
        # discarded by the tool's higher priority.
        adjusted = map (
          def:
          if toolPriority != null && (def.workflow or false) then def // { priority = toolPriority; } else def
        ) defs;
        all = toolDefs ++ adjusted;
        priority = lib.foldl' lib.min 9999 (map (d: d.priority) all);
        toolEdges = lib.concatMap (d: d.value) (lib.filter (d: d.priority == priority) toolDefs);
        presetEdges = lib.concatMap (d: d.value) (lib.filter (d: d.priority == priority) adjusted);
        edges = lib.unique (lib.filter (edge: !(builtins.elem edge toolEdges)) presetEdges);
      in
      lib.optional (edges != [ ] || (toolDefs == [ ] && adjusted != [ ])) (wrap priority edges)
    else
      map (def: wrap def.priority def.value) (
        uniqueDefs (map (def: removeAttrs def [ "workflow" ]) defs)
      );

  renderTask =
    id: taskEntries:
    let
      fields = lib.unique (lib.concatMap (e: builtins.attrNames e.body) taskEntries);
      rendered = map (
        field:
        let
          defs = lib.concatMap (
            e:
            lib.optionals (e.body ? ${field}) (
              map (d: d // { inherit (e) workflow; }) (flatten e.priority e.body.${field})
            )
          ) taskEntries;
          toolDefs = lib.concatMap (body: lib.optionals (body ? ${field}) (flatten 100 body.${field})) (
            toolTasks.${id} or [ ]
          );
          values =
            if field == "before" || field == "after" then
              renderEdges toolDefs defs
            else
              renderBody toolDefs (map (d: removeAttrs d [ "workflow" ]) defs);
        in
        lib.optionalAttrs (values != [ ]) { ${field} = combine values; }
      ) fields;
    in
    lib.foldl' (a: b: a // b) { } rendered;
in
{
  config = lib.optionalAttrs (tasksLib.hostHasTasks taskArgs) {
    tasks = lib.mapAttrs renderTask byTask;
  };
}
