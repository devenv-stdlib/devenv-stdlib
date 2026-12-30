# The catalog's package metadata lowered into the devenv shell `packages`:
# enabling a linter installs the CLI on PATH itself, without requiring any
# languages.<lang>.enable, and disabling it installs nothing.
{ lib, stdlib, ... }:
let
  host = import ../../lib/devenv-host.nix { inherit lib stdlib; };

  catalog = stdlib.linters.catalog;
  packageNames = lib.unique (
    lib.filter (name: name != null) (map (name: catalog.${name}.package) (builtins.attrNames catalog))
  );
  stubPkgs = lib.genAttrs packageNames (name: "/pkgs/${name}") // {
    writeShellScriptBin = name: _: "/${name}";
  };

  evalWithPkgs =
    pkgs: extra:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        { config = extra; }
        (stdlib.devenv.load { })
      ];
    }).config;

  eval = evalWithPkgs stubPkgs;

  msgPkgs =
    cfg:
    map (a: a.message) (
      lib.filter (a: !a.assertion && lib.hasPrefix "stdlib.assert.pkgs:" a.message) cfg.assertions
    );
in
{
  # Nothing is installed until a linter is turned on. Accessing packages
  # must not force pkgs at all in that case (stub-pkgs unit fixtures).
  testDisabledLintersInstallNoPackages = {
    expr =
      let
        cfg = eval { };
      in
      {
        inherit (cfg) packages;
        lazy = (evalWithPkgs (throw "pkgs must stay lazy while linters are off") { }).packages;
        messages = msgPkgs cfg;
      };
    expected = {
      packages = [ ];
      lazy = [ ];
      messages = [ ];
    };
  };

  # Enabling any package-backed catalog entry installs its package in the
  # shell, whether the backend is treefmt or prek.
  testAllEnabledLintersInstallTheirPackages = {
    expr =
      let
        cfg = eval {
          linters = lib.genAttrs (builtins.attrNames catalog) (_: {
            enable = true;
          });
        };
      in
      {
        inherit (cfg) packages;
        messages = msgPkgs cfg;
      };
    expected = {
      packages = map (name: "/pkgs/${name}") packageNames;
      messages = [ ];
    };
  };

  # The reported bug: enabling linters.nixfmt puts pkgs.nixfmt on PATH even
  # though languages.nix stays off (the dogfood shell edits TypeScript, not
  # Nix language tooling).
  testNixfmtLinterInstallsNixfmtWithoutLanguage = {
    expr =
      let
        cfg = eval { linters.nixfmt.enable = true; };
      in
      {
        inherit (cfg) packages;
        nixLanguage = cfg.languages.nix.enable;
        messages = msgPkgs cfg;
      };
    expected = {
      packages = [ "/pkgs/nixfmt" ];
      nixLanguage = false;
      messages = [ ];
    };
  };

  # Disabling nixfmt omits it even when another linter is on.
  testDisabledNixfmtLinterInstallsNothing = {
    expr =
      (eval {
        linters.nixfmt.enable = false;
        linters.typos.enable = true;
      }).packages;
    expected = [ "/pkgs/typos" ];
  };

  # taplo and taplo-lint share pkgs.taplo; the shell package appears once.
  testSharedLinterPackageIsInstalledOnce = {
    expr =
      (eval {
        linters.taplo.enable = true;
        linters.taplo-lint.enable = true;
      }).packages;
    expected = [ "/pkgs/taplo" ];
  };

  # A prek-backed linter installs its CLI too.
  testPrekLinterInstallsItsPackage = {
    expr = (eval { linters.gitleaks.enable = true; }).packages;
    expected = [ "/pkgs/gitleaks" ];
  };

  # Missing packages fail through MSG-PKGS instead of an evaluation crash,
  # and install nothing.
  testMissingLinterPackageReportsMsgPkgs = {
    expr =
      let
        cfg = evalWithPkgs { } { linters.nixfmt.enable = true; };
      in
      {
        inherit (cfg) packages;
        messages = msgPkgs cfg;
      };
    expected = {
      packages = [ ];
      messages = [ "stdlib.assert.pkgs: linters.nixfmt.enable requires pkgs.nixfmt to exist" ];
    };
  };
}
