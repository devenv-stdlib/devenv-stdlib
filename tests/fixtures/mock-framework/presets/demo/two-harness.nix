# The harness node is exactly-one with multiCardinality = any-of: a
# multi-harness preset may select more than one. No harness tool files exist,
# so the refs are written out.
{
  path = [
    "demo"
    "two-harness"
  ];
  description = "Mock multi-harness preset.";
  categoryPolicy = false;
  defaultEnable = false;
  when = _: true;
  tools = [
    {
      _type = "tool-ref";
      path = [
        "harness"
        "opencode"
      ];
    }
    {
      _type = "tool-ref";
      path = [
        "harness"
        "codex"
      ];
    }
  ];
}
