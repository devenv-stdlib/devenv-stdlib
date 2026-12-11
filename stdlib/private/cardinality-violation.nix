# Private category cardinality predicate: an error string when the enabled
# tool names break `node.cardinality`, else null. Not exported on
# lib.categories. exactly-one and zero-or-one allow at most one; zero fails
# only an exactly-one node under must-pick.
{
  node,
  enabled,
  mustPick ? false,
}:
let
  nEnabled = builtins.length enabled;
  exclusive = node.cardinality == "exactly-one" || node.cardinality == "zero-or-one";
  names = builtins.concatStringsSep ", " (builtins.sort (a: b: a < b) enabled);
in
if exclusive && nEnabled > 1 then
  "${node.cardinality} node allows at most one enabled tool (got ${toString nEnabled}: ${names})"
else if node.cardinality == "exactly-one" && mustPick && nEnabled == 0 then
  "exactly-one node requires one enabled tool (must-pick; got 0)"
else
  null
