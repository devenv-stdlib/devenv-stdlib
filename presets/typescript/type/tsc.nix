{ tools, ... }:
{
  description = "tsc --noEmit type-check hook when TypeScript is available. Opt-in.";
  defaultEnable = false;
  tools = [ tools.typescript.lint.tsc ];
}
