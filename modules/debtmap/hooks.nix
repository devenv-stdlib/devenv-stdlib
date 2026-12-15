{
  pkgs,
  lib,
  config,
  stdlib,
  ...
}:
let
  inherit (stdlib) project;
  nonNix = stdlib.catalog;
  # A missing catalog package disables the hook instead of failing evaluation
  # (the catalog itself throws a descriptive error when resolved directly).
  resolved = builtins.tryEval (nonNix.resolvedByName pkgs "debtmap");
  debtmapEntry = if resolved.success then resolved.value else null;
  # The catalog CLI is a Nix package now; there is no mise fallback.
  debtmapPkg = if debtmapEntry == null then null else debtmapEntry.package;
  enabled =
    if config ? stdlib.lang then
      stdlib.debtmap.languagesFromPresets config.stdlib.lang
    else
      project.debtmapLanguages (config.languages or { });
  gate = lib.attrByPath [ "debtmap" "enable" ] true config;
  on = gate && enabled != [ ] && debtmapPkg != null;
in
{
  # mkIf keeps disabled hooks inert: the package thunk is never forced.
  git-hooks.hooks.debtmap = lib.mkIf on {
    enable = true;
    name = "debtmap";
    description = "Analyze technical debt for enabled languages";
    package = debtmapPkg;
    entry = "${lib.getExe debtmapPkg} analyze . --no-tui --quiet";
    files = project.debtmapFiles (
      lib.genAttrs enabled (_: {
        enable = true;
      })
    );
    pass_filenames = false;
  };
}
