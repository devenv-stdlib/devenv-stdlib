# Tool files always receive `skills` (empty when the caller passes none).
{ skills, ... }:
{
  # Forces the argument through a field the ref reader touches: a list
  # caller must still hand down an empty attrset.
  name = if skills == { } then "shape-skills-arg" else "other";
  category = "cache";
  install.kind = "project";
}
