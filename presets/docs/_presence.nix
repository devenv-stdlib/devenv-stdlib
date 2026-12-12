# docs presence test: true when the project root looks like it has docs.
# Reads the root from the filesystem at evaluation time, so it is only
# meaningful in impure evaluation: under pure evaluation (nix flake check)
# builtins.pathExists returns false for the project root outside the store
# (tryEval cannot catch the restricted-path error from readDir itself),
# `readable` is false and the preset stays off.
#
# Only the root is read. Top-level entries are never descended into:
# readDir's I/O errors (a dangling symlink, a symlink to a file, an
# unreadable directory) are not catchable in Nix, and pathExists itself can
# throw under a permission-denied directory. A permission-denied root is the
# same Nix limitation; it is documented, not handled.
#
# Named directories and prose files count at the root; root markdown counts
# at the top level. `parts` is for the report and tests.
{
  lib,
  trigger ? import ./_triggers.nix,
}:
root:
let
  rootEntries =
    if builtins.pathExists root then
      builtins.tryEval (builtins.readDir root)
    else
      {
        success = false;
        value = { };
      };
  names = if rootEntries.success then builtins.attrNames rootEntries.value else [ ];
  parts = {
    # False when the root cannot be read (pure evaluation, missing path).
    readable = rootEntries.success;
    anyFile = lib.any (name: builtins.elem name trigger.fileNames) names;
    anyDir = lib.any (name: builtins.elem name trigger.dirNames) names;
    anyRootMarkdown = trigger.rootMarkdown && lib.any (name: lib.hasSuffix ".md" name) names;
  };
in
parts
// {
  any = parts.anyFile || parts.anyDir || parts.anyRootMarkdown;
}
