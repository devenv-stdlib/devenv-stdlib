# Shared JS/TS linter. Uses javascript-or-typescript category policy.
{ tools, ... }:
{
  description = "Biome lint for JavaScript and TypeScript. Opt-in.";
  categoryPolicy = "javascript-or-typescript";
  defaultEnable = false;
  tools = [ tools.javascript.lint.biome ];
}
