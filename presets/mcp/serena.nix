# serena preset: manage this repository's .serena/project.yml.
# The tool leaf (tools/mcp/serena.nix) owns the generated config; the
# language_servers default follows the languages this repository enables.
{ tools, ... }:
{
  path = [
    "mcp"
    "serena"
  ];
  description = "Serena code-intelligence MCP server with a Nix-managed .serena/project.yml.";
  defaultEnable = false;
  categoryPolicy = false;
  when = _: true;
  tools = [ tools.mcp.serena ];
}
