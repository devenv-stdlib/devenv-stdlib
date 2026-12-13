# load.categories overlays (#215 Form A / Form B). Private to the loader;
# not exported on lib.
#
# The argument is a path (imported; a function receives `lib` and `stdlib`),
# an attrset, or such a function:
#   Form A — a tree:                 { lang.python.spikes.lab = { }; }
#   Form B — keys within tree/policies:
#     { tree.rnd.lab.categoryPolicy = "rl-training";
#       policies.rl-training = stdlib.categories.policy.mkOverlayPolicy { … }; }
# A Form A root named `tree` or `policies` must be written as Form B.
#
# Overlay node fields are `cardinality` (default bundle), `multiCardinality`,
# `description`, `categoryPolicy` and `tools` (registered tool names, see
# stdlib/category-registry.nix); every other attribute is a child node. Pin nodes may only
# be passed through to add children: an overlay path that ends at a pin node,
# or sets a field on one, and a policy id the pin defines both fail with
# MSG-LOAD-OVERLAY.
{ lib }:
let
  leafLib = import ./leaf.nix { inherit lib; };
  discovery = import ./category-discovery.nix { inherit lib; };

  nodeFields = [
    "cardinality"
    "multiCardinality"
    "description"
    "categoryPolicy"
    "tools"
  ];

  # Locked MSG-LOAD-OVERLAY template (stdlib/assert/messages.nix, #203).
  collision = detail: "stdlib.assert.loader: categories overlay collision: ${detail}";
  loadError = detail: "stdlib.devenv.load: categories overlay: ${detail}";

  childrenOf = node: removeAttrs node nodeFields;
  join = prefix: name: if prefix == "" then name else "${prefix}.${name}";

  read =
    arg: leafArgs:
    let
      raw = if builtins.isPath arg then import arg else arg;
    in
    if builtins.isFunction raw then leafLib.call raw { } ({ inherit lib; } // leafArgs) else raw;

  split =
    decl:
    if
      decl != { }
      && lib.all (
        key:
        builtins.elem key [
          "tree"
          "policies"
        ]
      ) (builtins.attrNames decl)
    then
      {
        tree = decl.tree or { };
        policies = decl.policies or { };
      }
    else
      {
        tree = decl;
        policies = { };
      };

  policyProblems =
    pinPolicy:
    lib.mapAttrsToList (
      id: decl:
      if pinPolicy.policies ? ${id} then
        collision "policy id ${id} is a pin policy"
      else if lib.hasInfix "." id then
        loadError "policy id ${id} must not contain a dot"
      else if (decl._type or null) != "stdlib-overlay-policy" then
        loadError "policies.${id} must come from stdlib.categories.policy.mkOverlayPolicy"
      else
        null
    );

  show = value: if builtins.isString value then value else "a ${builtins.typeOf value}";

  nodeProblems = cardinalities: knownIds: path: node: [
    (
      if node ? cardinality && !(builtins.elem node.cardinality cardinalities) then
        loadError "${path}: bad cardinality ${show node.cardinality}"
      else
        null
    )
    (
      if
        node ? multiCardinality
        && node.multiCardinality != null
        && !(builtins.elem node.multiCardinality cardinalities)
      then
        loadError "${path}: bad multiCardinality ${show node.multiCardinality}"
      else
        null
    )
    (
      if node ? categoryPolicy && !(builtins.elem node.categoryPolicy knownIds) then
        loadError "${path} names categoryPolicy ${show node.categoryPolicy}, which is neither a pin nor an overlay policy id"
      else
        null
    )
    (
      if node ? description && !(builtins.isString node.description) then
        loadError "${path}: description must be a string, got ${show node.description}"
      else
        null
    )
    (
      if !(node ? tools) then
        null
      else if !(builtins.isList node.tools && lib.all builtins.isString node.tools) then
        loadError "${path}: tools must be a list of tool names"
      else if node.tools != lib.unique node.tools then
        loadError "${path}: tools lists a name twice"
      else
        null
    )
  ];

  # `pinKids` are the pin children at this level ({ } below the pin).
  treeProblems =
    cardinalities: knownIds: prefix: pinKids: kids:
    lib.concatLists (
      lib.mapAttrsToList (
        name: node:
        let
          path = join prefix name;
          inPin = pinKids ? ${name};
        in
        if !(builtins.isAttrs node) then
          [ (loadError "${path} must be a category node (an attrset)") ]
        else if inPin && (childrenOf node == { } || childrenOf node != node) then
          [ (collision "path ${path} is a pin category; an overlay may only add child paths under it") ]
        else
          lib.optionals (!inPin) (nodeProblems cardinalities knownIds path node)
          ++ treeProblems cardinalities knownIds path (if inPin then pinKids.${name}.children else { }) (
            childrenOf node
          )
      ) kids
    );

  # Overlay syntax → categories.nix node shape.
  toNode =
    node:
    {
      cardinality = node.cardinality or "bundle";
      description = node.description or "";
      tools = node.tools or [ ];
      children = lib.mapAttrs (_: toNode) (childrenOf node);
    }
    // lib.optionalAttrs (node ? categoryPolicy) { inherit (node) categoryPolicy; }
    // lib.optionalAttrs (node ? multiCardinality) { inherit (node) multiCardinality; };

  # Pin children are already nodes; only new overlay children are converted.
  toOverlayTree =
    pinKids: kids:
    lib.mapAttrs (
      name: node:
      if pinKids ? ${name} then
        { children = toOverlayTree pinKids.${name}.children (childrenOf node); }
      else
        toNode node
    ) kids;

  # Category tree and policy libs for one load.categories value (null = pin)
  # over the ids from `devenvModules` (null = snapshot), plus the first
  # problem as the message to throw, or null.
  scopeWith =
    devenvModules: arg: leafArgs:
    let
      supported = discovery.ids devenvModules;
      pin = import ./categories.nix { inherit lib supported; };
      pinPolicy = import ./category-policy.nix {
        inherit lib;
        categories = pin;
      };
      pinOnly = problem: {
        inherit problem;
        categories = pin;
        categoryPolicy = pinPolicy;
      };
      decl = read arg leafArgs;
      overlay = split decl;
    in
    if arg == null then
      pinOnly null
    else if !(builtins.isPath arg || builtins.isAttrs arg || builtins.isFunction arg) then
      pinOnly (
        loadError "categories is a path or an attrset (a Form A tree, or Form B { tree, policies }), got a ${builtins.typeOf arg}"
      )
    else if !(builtins.isAttrs decl) then
      pinOnly (loadError "expected an attrset, got a ${builtins.typeOf decl}")
    else if !(builtins.isAttrs overlay.tree) then
      pinOnly (loadError "tree must be an attrset, got a ${builtins.typeOf overlay.tree}")
    else if !(builtins.isAttrs overlay.policies) then
      pinOnly (loadError "policies must be an attrset, got a ${builtins.typeOf overlay.policies}")
    else
      let
        knownIds = pinPolicy.policyIds ++ builtins.attrNames overlay.policies;
        problems = lib.filter (problem: problem != null) (
          policyProblems pinPolicy overlay.policies
          ++ treeProblems pin.cardinalities knownIds "" pin.tree overlay.tree
        );
        categories = import ./categories.nix {
          inherit lib supported;
          overlayTree = toOverlayTree pin.tree overlay.tree;
        };
      in
      {
        problem = if problems == [ ] then null else lib.head problems;
        inherit categories;
        categoryPolicy = import ./category-policy.nix {
          inherit lib categories;
          overlayPolicies = overlay.policies;
        };
      };
in
{
  inherit scopeWith;
  scope = scopeWith null;
}
