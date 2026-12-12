{
  lib,
  ...
}:
let
  mock = import ../../lib/mock-framework.nix { inherit lib; };
  devenv = import ../../../stdlib/devenv.nix { inherit lib; };
  supported = import ../../../stdlib/devenv-supported.nix;
  rootNames = root: map baseNameOf (devenv.defaultRoots root);
in
{
  # ide/, host/ and terminal/ held global-only presets; they are no longer
  # category roots even when the directory exists.
  testDefaultRootsSkipRemovedCategories = {
    expr = lib.filter (name: lib.elem name (rootNames ../../../presets)) [
      "ide"
      "host"
      "terminal"
    ];
    expected = [ ];
  };

  testDefaultRootsIgnoreIdeHostTerminalDirectories = {
    expr = lib.filter (
      name:
      lib.elem name [
        "ide"
        "host"
        "terminal"
      ]
    ) (rootNames mock.presets);
    expected = [ ];
  };

  testDefaultRootsKeepNonLanguageCategories = {
    expr = lib.filter (name: !(lib.elem name supported.languages)) (rootNames ../../../presets);
    expected = [
      "services"
      "ci"
      "fixtures"
      "vcs"
      "scanners"
      "cache"
      "durability"
      "docs"
    ];
  };
}
