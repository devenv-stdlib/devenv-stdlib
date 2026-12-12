# docs presence test: true when the project root looks like it has docs.
# Reads the root from the filesystem at evaluation time, so it is only
# meaningful in impure evaluation: under pure evaluation (nix flake check)
# builtins.pathExists returns false for the project root outside the store
# (tryEval cannot catch the restricted-path error from readDir itself),
# `readable` is false and the preset stays off. Named directories and prose
# files count at the root and one level down; root markdown counts at the top
# level. `parts` is for the report and tests.
{
  lib,
  trigger ? import ./_triggers.nix,
}:
root:
let
  readNames =
    dir:
    if !(builtins.pathExists dir) then
      [ ]
    else
      let
        entries = builtins.tryEval (builtins.readDir dir);
      in
      if entries.success then builtins.attrNames entries.value else [ ];

  rootEntries =
    if builtins.pathExists root then
      builtins.tryEval (builtins.readDir root)
    else
      {
        success = false;
        value = { };
      };
  names = if rootEntries.success then builtins.attrNames rootEntries.value else [ ];
  # One level down: a docs/ directory can sit under any top-level folder
  # (documentation/, site/docs/), and prose files deeper than that are
  # normally under such a directory. Only directories (or symlinks to them)
  # are read.
  childNames = lib.concatMap (
    dir:
    if
      builtins.elem rootEntries.value.${dir} [
        "directory"
        "symlink"
      ]
    then
      readNames (root + "/${dir}")
    else
      [ ]
  ) names;

  allNames = names ++ childNames;
  parts = {
    # False when the root cannot be read (pure evaluation, permissions).
    readable = rootEntries.success;
    anyFile = lib.any (name: builtins.elem name trigger.fileNames) allNames;
    anyDir = lib.any (name: builtins.elem name trigger.dirNames) allNames;
    anyRootMarkdown = trigger.rootMarkdown && lib.any (name: lib.hasSuffix ".md" name) names;
  };
in
parts
// {
  any = parts.anyFile || parts.anyDir || parts.anyRootMarkdown;
}
