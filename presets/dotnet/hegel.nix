# Opt-in Hegel: property-based tests for .NET (C# and F#) with the Hegel
# NuGet packages. when inherits dotnet category policy
# (languages.dotnet.enable or override).
{ tools, ... }:
{
  path = [
    "dotnet"
    "hegel"
  ];
  description = "Hegel property-based testing when .NET is available.";
  defaultEnable = false;
  tools = [ tools.dotnet.hegel-dotnet ];
}
