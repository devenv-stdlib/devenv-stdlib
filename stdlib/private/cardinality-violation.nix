# Private category cardinality predicate: an error string when `enabled`
# breaks `node.cardinality`, else null. Not exported on lib.categories.
node: enabled:
let
  nEnabled = builtins.length enabled;
in
if node.cardinality == "exactly-one" && nEnabled != 1 then
  "exactly-one node requires one enabled tool (got ${toString nEnabled})"
else if node.cardinality == "zero-or-one" && nEnabled > 1 then
  "zero-or-one node allows at most one enabled tool (got ${toString nEnabled})"
else
  null
