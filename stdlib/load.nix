# File discovery for tool directories. stdlib/devenv.nix lowers the
# discovered tools/**/*.nix into devenv modules.
# Missing roots still return [].
{ lib }:
rec {
  discoverOne =
    dir:
    if !builtins.pathExists dir then
      [ ]
    else
      let
        listing = builtins.tryEval (builtins.readDir dir);
      in
      if !listing.success then
        [ ]
      else
        lib.concatMap (
          name:
          let
            path = dir + "/${name}";
            typ = listing.value.${name};
          in
          if lib.hasPrefix "_" name then
            [ ]
          else if typ == "directory" then
            # Colocated unit/integration suites live under tests/; never tools.
            if name == "tests" then [ ] else discoverOne path
          else if typ == "regular" && lib.hasSuffix ".nix" name then
            [ path ]
          else
            [ ]
        ) (builtins.attrNames listing.value);

  # Sorted store paths of *.nix files under each root. Skips names that
  # start with `_` (same idea as import-tree's `/_` filter) and any
  # `tests/` directory (per-tool / per-preset suites).
  discover = roots: lib.sort (a: b: toString a < toString b) (lib.concatMap discoverOne roots);
}
