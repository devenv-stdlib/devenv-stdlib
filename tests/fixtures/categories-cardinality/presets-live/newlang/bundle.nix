# Selects a live-discovered tool as a mkTool attrset (not a tool ref).
{
  description = "Bundle that names newlang-lint inline.";
  tools = [
    {
      name = "newlang-lint";
      category = "lang.newlang.linters";
      install.kind = "project";
      upgrade = "none";
    }
  ];
}
