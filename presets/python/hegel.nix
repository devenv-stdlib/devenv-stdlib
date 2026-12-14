# Opt-in Hegel: property-based tests for Python with the hegeltest package.
# when inherits python category policy (languages.python.enable or override).
{ tools, ... }:
{
  path = [
    "python"
    "hegel"
  ];
  description = "Hegel property-based testing when Python is available.";
  defaultEnable = false;
  tools = [ tools.python.hegel-python ];
}
