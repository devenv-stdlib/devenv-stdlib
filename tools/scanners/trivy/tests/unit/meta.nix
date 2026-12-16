{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/scanners/trivy.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  trivy = byName.trivy.spec;
in
{
  testStdlibTrivyIsANixScanner = {
    expr = {
      inherit (trivy)
        category
        upgrade
        defaultEnable
        path
        ;
      inherit (trivy.install) kind attr;
    };
    expected = {
      category = "scanners";
      upgrade = "flake";
      defaultEnable = false;
      kind = "nix";
      attr = "trivy";
      path = [
        "scanners"
        "trivy"
      ];
    };
  };
}
