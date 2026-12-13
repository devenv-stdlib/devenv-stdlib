# Exclusive cardinality and opt-in must-pick (#215 decisions 3 / 3a).
# Private to the loader; not exported on lib.
#
# An exactly-one or zero-or-one node fails when more than one loaded tool on
# that exact category path is enabled (child nodes count separately). Zero is
# fine unless must-pick covers the node: stdlib.categories.mustPick.languages
# and .fixtures ("all", one id, or a list of ids; fixtures are devenv
# services.* ids) require one enabled tool on every exactly-one node under
# lang.<id> / services.<id> while that language or fixture is available.
{ lib }:
let
  cardinalityViolation = import ./private/cardinality-violation.nix;

  isExclusive = cardinality: cardinality == "exactly-one" || cardinality == "zero-or-one";

  # multiCardinality is the effective cardinality for the upper bound.
  effectiveCardinality =
    node:
    let
      multi = node.multiCardinality or null;
    in
    if multi == null then node.cardinality else multi;

  scopeOption =
    kind: example:
    lib.mkOption {
      type = lib.types.either (lib.types.enum [ "all" ]) (
        lib.types.coercedTo lib.types.str lib.singleton (lib.types.listOf lib.types.str)
      );
      default = [ ];
      inherit example;
      description = ''
        Must-pick scope for ${kind}: "all", one id, or a list of ids. Each
        exactly-one category node under a scoped, available ${kind} id must
        have one enabled tool. Empty (the default) keeps zero enabled valid.
      '';
    };

  optionsModule = _: {
    options.stdlib.categories.mustPick = {
      languages = scopeOption "languages" "python";
      fixtures = scopeOption "fixtures (devenv services)" [ "postgres" ];
    };
  };

  module =
    {
      categories,
      categoryPolicy,
      toolSpecs,
    }:
    { config, ... }:
    let
      cfg = config.stdlib.categories.mustPick;
      inherit (categories) supported;

      idsOf = known: value: if value == "all" then known else value;
      unknownOf = known: value: if value == "all" then [ ] else lib.subtractLists known value;

      scopeRoots =
        map (id: {
          root = "lang.${id}";
          policy = id;
        }) (idsOf supported.languages cfg.languages)
        ++ map (id: {
          root = "services.${id}";
          policy = "services.${id}";
        }) (idsOf supported.services cfg.fixtures);
      availableRoots = lib.filter (
        scope:
        let
          policy = categoryPolicy.forId scope.policy;
        in
        policy != null && policy.available config
      ) scopeRoots;
      mustPickAt =
        path: lib.any (scope: path == scope.root || lib.hasPrefix "${scope.root}." path) availableRoots;

      enabledAt =
        path:
        map (spec: spec.name) (
          lib.filter (spec: spec.category == path && (config.tools.${spec.name}.enable or false)) toolSpecs
        );

      # Include a path when either the declared or the effective cardinality
      # is exclusive: a relaxing multi still needs the must-pick lower bound,
      # and a tightening multi still needs the upper-bound assertion.
      exclusivePaths = lib.filter (
        path:
        let
          node = categories.resolve path;
        in
        isExclusive node.cardinality || isExclusive (effectiveCardinality node)
      ) categories.paths;

      nodeAssertion =
        path:
        let
          node = categories.resolve path;
          violation = cardinalityViolation {
            inherit node;
            enabled = enabledAt path;
            mustPick = node.cardinality == "exactly-one" && mustPickAt path;
          };
        in
        {
          assertion = violation == null;
          message = "stdlib.categories: category ${path}: ${toString violation}";
        };

      unknownAssertion =
        option: kind: known: value:
        let
          unknown = unknownOf known value;
        in
        {
          assertion = unknown == [ ];
          message = "stdlib.categories.mustPick.${option}: unknown ${kind} id(s): ${lib.concatStringsSep ", " unknown}";
        };
    in
    {
      config.assertions = map nodeAssertion exclusivePaths ++ [
        (unknownAssertion "languages" "language" supported.languages cfg.languages)
        (unknownAssertion "fixtures" "fixture" supported.services cfg.fixtures)
      ];
    };
in
{
  inherit optionsModule module;
}
