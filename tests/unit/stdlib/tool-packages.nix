# Tools whose custom `project` payload replaces install.kind's default
# package declaration must still put their CLI on PATH themselves.
{ lib, stdlib, ... }:
let
  packagesOf =
    file: pkgs:
    ((builtins.head (stdlib.mkTool.specs [ file ])).spec.project {
      inherit lib pkgs;
      options = { };
    }).packages;
  duraStub = {
    type = "derivation";
    outPath = "/pkgs/dura";
    meta.mainProgram = "dura";
  };
in
{
  testCustomProjectLintersInstallTheirPackages = {
    expr = {
      biome = packagesOf ../../../tools/lang/javascript/linters/biome.nix {
        biome = "/pkgs/biome";
      };
      prettier = packagesOf ../../../tools/lang/javascript/linters/prettier.nix {
        prettier = "/pkgs/prettier";
      };
      ruff = packagesOf ../../../tools/lang/python/linters/ruff.nix {
        ruff = "/pkgs/ruff";
      };
      ty = packagesOf ../../../tools/lang/python/linters/ty.nix {
        ty = "/pkgs/ty";
      };
      golangci-lint = packagesOf ../../../tools/lang/go/linters/golangci-lint.nix {
        golangci-lint = "/pkgs/golangci-lint";
      };
      dura = packagesOf ../../../tools/durability/dura.nix {
        dura = duraStub;
      };
    };
    expected = {
      biome = [ "/pkgs/biome" ];
      prettier = [ "/pkgs/prettier" ];
      ruff = [ "/pkgs/ruff" ];
      ty = [ "/pkgs/ty" ];
      golangci-lint = [ "/pkgs/golangci-lint" ];
      dura = [ duraStub ];
    };
  };
}
