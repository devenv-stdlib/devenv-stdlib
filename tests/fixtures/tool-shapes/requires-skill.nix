# Tool files receive the loaded catalog's skill refs as `skills`.
{ skills, ... }:
{
  name = "shape-requires-skill";
  category = "cache";
  install.kind = "project";
  requiresSkills = [ skills.demo-skill ];
}
