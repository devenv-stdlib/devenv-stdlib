# A consumer's own bundle: includes a framework preset and lists one of the
# consumer's own tools.
{ presets, tools, ... }:
{
  description = "Acme baseline";
  categoryPolicy = false;
  when = _: true;
  includes = [ presets.ci.github_actions.anti-slop ];
  tools = [ tools.cache.acme-cache ];
}
