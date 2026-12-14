# Opt-in Hegel: property-based tests for TypeScript with @hegeldev/hegel.
# when inherits typescript category policy (languages.typescript.enable or override).
{ tools, ... }:
{
  path = [
    "typescript"
    "hegel"
  ];
  description = "Hegel property-based testing when TypeScript is available.";
  defaultEnable = false;
  tools = [ tools.typescript.hegel-typescript ];
}
