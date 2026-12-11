# Unrelated-participation warnings (#215 decision 5). Private to the loader;
# not exported on lib. Wired by stdlib/category-warnings.nix.
#
# An enabled tool or applied preset that names a policy in `categoryPolicy`
# while its category / attrpath lies outside that policy's `related` prefixes
# warns (path-prefix heuristic). Leaves without an explicit string
# `categoryPolicy` (path-derived, or `false`) are never checked. Off with
# stdlib.categories.warnings.unrelatedParticipation.enable = false, or per
# policy with stdlib.categories.policies.<id>.unrelatedParticipation.warn.
#
# `categoryPolicy` is the loader's policy lib (overlay and discovered ids).
{
  lib,
  categoryPolicy,
}:
let
  inherit (import ./private/category-prefix.nix { inherit lib; }) pathHasPrefix categoryHasPrefix;

  optionPathOf = id: if lib.hasInfix "." id then "\"${id}\"" else id;

  unrelatedMessage =
    {
      id,
      leaf,
      field,
      at,
      expected,
    }:
    "category policy ${id}: ${leaf} participates via categoryPolicy but its ${field} ${at} looks unrelated (expected under ${
      if expected == [ ] then
        "no category path that names this policy"
      else
        lib.concatStringsSep ", " expected
    }); set stdlib.categories.policies.${optionPathOf id}.unrelatedParticipation.warn = false to silence";

  policyWarns =
    config: id:
    ((config.stdlib.categories.policies or { }).${id} or { }).unrelatedParticipation.warn or true;

  unrelatedWarnings =
    {
      config,
      toolSpecs ? [ ],
      presetDecls ? [ ],
    }:
    let
      explicit = leaf: builtins.isString (leaf.categoryPolicy or null);
      checked = policy: policy != null && policy ? related && policyWarns config policy.id;
      toolWarnings = lib.concatMap (
        spec:
        map
          (
            policy:
            unrelatedMessage {
              inherit (policy) id;
              leaf = "tool ${spec.name}";
              field = "category";
              at = spec.category;
              expected = policy.related.tools;
            }
          )
          (
            lib.filter (
              policy:
              checked policy && !(lib.any (prefix: categoryHasPrefix prefix spec.category) policy.related.tools)
            ) (categoryPolicy.toolPolicies spec.categoryPolicy)
          )
      ) (lib.filter (spec: explicit spec && (config.tools.${spec.name}.enable or false)) toolSpecs);
      presetWarnings =
        lib.concatMap
          (
            decl:
            let
              policy = categoryPolicy.forId decl.categoryPolicy;
            in
            lib.optional
              (checked policy && !(lib.any (prefix: pathHasPrefix prefix decl.path) policy.related.presets))
              (unrelatedMessage {
                inherit (policy) id;
                leaf = "preset ${decl.name}";
                field = "attrpath";
                at = decl.name;
                expected = map (lib.concatStringsSep ".") policy.related.presets;
              })
          )
          (
            lib.filter (
              decl:
              explicit decl
              && lib.attrByPath (
                decl.path
                ++ [
                  "result"
                  "applied"
                ]
              ) false (config.presets or { })
            ) presetDecls
          );
    in
    toolWarnings ++ presetWarnings;
in
{
  inherit unrelatedWarnings;
}
