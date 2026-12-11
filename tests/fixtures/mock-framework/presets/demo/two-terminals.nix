# Selects two tools of the exactly-one `terminal` category: one preset may
# not do that.
{ tools, ... }:
{
  path = [
    "demo"
    "two-terminals"
  ];
  description = "Mock preset that selects two tools of one exactly-one category.";
  categoryPolicy = false;
  defaultEnable = false;
  when = _: true;
  tools = [
    tools.terminal.mock-term
    tools.terminal.mock-alt
  ];
}
