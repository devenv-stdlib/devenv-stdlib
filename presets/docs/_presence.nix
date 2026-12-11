# docs presence test: true when the project root looks like it has docs.
# Directories count anywhere; prose file names count at any depth; root
# markdown only at the top level. `parts` is for the report and tests.
{
  lib,
  trigger ? import ./_triggers.nix,
}:
root:
let
  readNames =
    dir:
    let
      entries = builtins.tryEval (builtins.readDir dir);
    in
    if entries.success then builtins.attrNames entries.value else [ ];

  rootEntries = builtins.tryEval (builtins.readDir root);
  names = if rootEntries.success then builtins.attrNames rootEntries.value else [ ];
  # One level down: a docs/ directory can sit under any top-level folder
  # (documentation/, site/docs/), and prose files deeper than that are
  # normally under such a directory. Only directories are read.
  childNames = lib.concatMap (
    dir: if rootEntries.value.${dir} == "directory" then readNames (root + "/${dir}") else [ ]
  ) names;

  allNames = names ++ childNames;
  parts = {
    anyFile = lib.any (name: builtins.elem name trigger.fileNames) allNames;
    anyDir = lib.any (name: builtins.elem name trigger.dirNames) allNames;
    anyRootMarkdown = trigger.rootMarkdown && lib.any (name: lib.hasSuffix ".md" name) names;
  };
in
parts
// {
  any = parts.anyFile || parts.anyDir || parts.anyRootMarkdown;
}
