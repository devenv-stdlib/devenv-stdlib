# Opt-in Hegel: property-based tests for Go with hegel.dev/go/hegel.
# when inherits go category policy (languages.go.enable or override).
{ tools, ... }:
{
  path = [
    "go"
    "hegel"
  ];
  description = "Hegel property-based testing when Go is available.";
  defaultEnable = false;
  tools = [ tools.go.hegel-go ];
}
