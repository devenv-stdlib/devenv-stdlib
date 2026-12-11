# Category registry knobs (#215 decision 7). Private to the loader; not
# exported on lib.
#
# A category node's `tools` list names the tools registered on it, and may
# stay empty. stdlib.categories.categoryRegistry.autofill adds every loaded
# tool's name to its category node, after the hand-listed names.
# requireCensus fails when a loaded tool's name is missing from its node.
# The effective lists are the read-only categoryRegistry.nodes.
{ lib }:
let
  optionsModule = _: {
    options.stdlib.categories.categoryRegistry = {
      autofill = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Register every loaded tool's name on its category node.";
      };
      requireCensus = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Fail when a loaded tool's name is not on its category node's tools
          list (hand-listed, or added by autofill).
        '';
      };
      nodes = lib.mkOption {
        type = lib.types.attrsOf (lib.types.listOf lib.types.str);
        readOnly = true;
        description = ''
          Registered tool names per category path, for every node with at
          least one: the node's own tools list, plus loaded tools when
          autofill is on.
        '';
      };
    };
  };

  module =
    { categories, toolSpecs }:
    { config, ... }:
    let
      cfg = config.stdlib.categories.categoryRegistry;
      handListed = lib.listToAttrs (
        lib.concatMap (
          path:
          let
            inherit (categories.resolve path) tools;
          in
          lib.optional (tools != [ ]) (lib.nameValuePair path tools)
        ) categories.paths
      );
      autofilled = lib.mapAttrs (_: map (spec: spec.name)) (lib.groupBy (spec: spec.category) toolSpecs);
      nodes = lib.zipAttrsWith (_: lists: lib.unique (lib.concatLists lists)) (
        [ handListed ] ++ lib.optional cfg.autofill autofilled
      );
      missing = lib.sort (a: b: a.name < b.name) (
        lib.filter (spec: !(lib.elem spec.name (nodes.${spec.category} or [ ]))) toolSpecs
      );
    in
    {
      config.stdlib.categories.categoryRegistry.nodes = nodes;
      config.assertions = [
        {
          assertion = !cfg.requireCensus || missing == [ ];
          message = "stdlib.categories.categoryRegistry: requireCensus: tools missing from their category node: ${
            lib.concatMapStringsSep ", " (spec: "${spec.name} (${spec.category})") missing
          }. List them in the node's tools, or set stdlib.categories.categoryRegistry.autofill = true.";
        }
      ];
    };
in
{
  inherit optionsModule module;
}
