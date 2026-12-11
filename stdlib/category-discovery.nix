# Language and service ids for the category tree (#215 hybrid discovery).
# Private to the loader; not exported on lib.
#
# `ids null` is the stdlib/devenv-supported.nix snapshot (tests, path-free
# lib). `ids devenvModules` also reads devenv's module tree: `languages/` and
# `services/` under the given directory (or its `src/modules/`), one id per
# `<id>.nix` file or `<id>/default.nix` directory (`default.nix`, `_*` and
# dotted names are skipped). Snapshot ids are kept so framework leaves on
# them always resolve.
{ lib }:
let
  snapshot = import ./devenv-supported.nix;

  loadError = detail: "stdlib.devenv.load: devenvModules ${detail}";

  idsIn =
    dir:
    let
      entries = if builtins.pathExists dir then builtins.readDir dir else { };
    in
    lib.concatLists (
      lib.mapAttrsToList (
        name: type:
        let
          id = if type == "regular" then lib.removeSuffix ".nix" name else name;
        in
        if lib.hasPrefix "_" name || name == "default.nix" || lib.hasInfix "." id then
          [ ]
        else if type == "regular" && lib.hasSuffix ".nix" name then
          [ id ]
        else if type == "directory" && builtins.pathExists (dir + "/${name}/default.nix") then
          [ id ]
        else
          [ ]
      ) entries
    );

  merge = a: b: lib.sort (x: y: x < y) (lib.unique (a ++ b));

  rootOf =
    arg:
    let
      given =
        if builtins.isPath arg then
          arg
        else if builtins.isString arg || (builtins.isAttrs arg && arg ? outPath) then
          toString arg
        else
          throw (
            loadError "is the devenv modules directory (a path, or the devenv input), got a ${builtins.typeOf arg}"
          );
    in
    if builtins.pathExists (given + "/languages") then
      given
    else if builtins.pathExists (given + "/src/modules/languages") then
      given + "/src/modules"
    else
      throw (
        loadError "${toString given} has no languages/ directory (pass devenv's src/modules or the devenv input)"
      );

  ids =
    devenvModules:
    if devenvModules == null then
      snapshot // { source = "snapshot"; }
    else
      let
        root = rootOf devenvModules;
      in
      {
        source = "live";
        languages = merge snapshot.languages (idsIn (root + "/languages"));
        services = merge snapshot.services (idsIn (root + "/services"));
      };
in
{
  inherit ids;
}
