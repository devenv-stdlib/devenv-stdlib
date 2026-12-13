# Private category cardinality predicate: an error string when the enabled
# tool names break `node.cardinality`, else null. Not exported on
# lib.categories. exactly-one and zero-or-one allow at most one; zero fails
# only an exactly-one node under must-pick. A node's multiCardinality only
# relaxes the upper bound: it is the effective cardinality for "at most one",
# while the must-pick lower bound stays on the declared cardinality (harness
# is exactly-one with any-of; a multi-harness setup may enable more than one,
# but must-pick still expects one).
{
  node,
  enabled,
  mustPick ? false,
}:
let
  nEnabled = builtins.length enabled;
  # `multiCardinality = null` means absent, not "no cardinality".
  multi = node.multiCardinality or null;
  cardinality = if multi == null then node.cardinality else multi;
  exclusive = cardinality == "exactly-one" || cardinality == "zero-or-one";
  names = builtins.concatStringsSep ", " (builtins.sort (a: b: a < b) enabled);
in
if exclusive && nEnabled > 1 then
  "${cardinality} node allows at most one enabled tool (got ${toString nEnabled}: ${names})"
else if node.cardinality == "exactly-one" && mustPick && nEnabled == 0 then
  "exactly-one node requires one enabled tool (must-pick; got 0)"
else
  null
