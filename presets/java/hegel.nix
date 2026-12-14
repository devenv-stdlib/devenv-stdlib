# Opt-in Hegel: property-based tests for Java with dev.hegel:hegel.
# when inherits java category policy (languages.java.enable or override).
{ tools, ... }:
{
  path = [
    "java"
    "hegel"
  ];
  description = "Hegel property-based testing when Java is available.";
  defaultEnable = false;
  tools = [ tools.java.hegel-java ];
}
