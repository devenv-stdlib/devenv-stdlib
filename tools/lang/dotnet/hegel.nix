# Hegel for .NET: property-based tests with the Hegel NuGet packages for
# C# (Hegel, Hegel.Xunit) and F# (Hegel.FSharp).
# Hegel is a library, not a CLI: the project pulls it with NuGet, so this
# leaf installs nothing. The preset is what enables it.
_: {
  name = "hegel-dotnet";
  category = "lang.dotnet";
  description = "Hegel property-based testing for .NET (Hegel, Hegel.Xunit, Hegel.FSharp)";
  install.kind = "project";
  requiresSkills = [ "hegel" ];
}
