# Private category cardinality predicate: an error string when the enabled
# tool names break `node.cardinality`, else null. Not exported on
# lib.categories. exactly-one and zero-or-one allow at most one; zero fails
# only an exactly-one node under must-pick. A node's multiCardinality is the
# effective cardinality: harness is exactly-one, and a multi-harness setup
# switches it to any-of.
{
  node,
  enabled,
  mustPick ? false,
}:
let
  nEnabled = builtins.length enabled;
  cardinality = node.multiCardinality or node.cardinality;
  exclusive = cardinality == "exactly-one" || cardinality == "zero-or-one";
  names = builtins.concatStringsSep ", " (builtins.sort (a: b: a < b) enabled);
in
if exclusive && nEnabled > 1 then
  "${cardinality} node allows at most one enabled tool (got ${toString nEnabled}: ${names})"
else if cardinality == "exactly-one" && mustPick && nEnabled == 0 then
  "exactly-one node requires one enabled tool (must-pick; got 0)"
else
  null
