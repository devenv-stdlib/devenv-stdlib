# The devenv options that the loader's modules and the production catalog
# write to. A module for tests that evaluate the published loader without
# devenv itself.
{ lib, stdlib }:
let
  enableOpt = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
  };
  anything = lib.mkOption {
    type = lib.types.lazyAttrsOf lib.types.anything;
    default = { };
  };
in
{
  options = {
    assertions = lib.mkOption {
      type = lib.types.listOf lib.types.anything;
      default = [ ];
    };
    warnings = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
    enterShell = lib.mkOption {
      type = lib.types.lines;
      default = "";
    };
    name = lib.mkOption {
      type = lib.types.str;
      default = "host";
    };
    packages = lib.mkOption {
      type = lib.types.listOf lib.types.raw;
      default = [ ];
    };
    env = anything;
    scripts = anything;
    files = anything;
    git-hooks = anything;
    treefmt = anything;
    processes = anything;
    # Like devenv's task submodules, evaluate each task field independently.
    tasks = lib.mkOption {
      type = lib.types.lazyAttrsOf (lib.types.lazyAttrsOf lib.types.anything);
      default = { };
    };
    # rust.mold is upstream rust's linker option, written by presets.rust.mold.
    languages = lib.genAttrs stdlib.devenvSupported.languages (_: enableOpt) // {
      rust = enableOpt // {
        mold = enableOpt;
      };
    };
    services = lib.genAttrs stdlib.devenvSupported.services (_: enableOpt);
  };
}
