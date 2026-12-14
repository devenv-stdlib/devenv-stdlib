{ lib, stdlib, ... }:
let
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/lang/rust/linters/apfmt.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  apfmt = byName."apfmt".spec;
  rustfmt = stdlib.mkTool.specs [ <devenv4monorepo/tools/lang/rust/linters/rustfmt.nix> ];
  rustfmtSpec = (lib.head rustfmt).spec;
in
{
  # apfmt and rustfmt must share one category: that shared node is what makes
  # them mutually exclusive, and the node must be zero-or-one.
  testApfmtDeclaration = {
    expr = {
      inherit (apfmt) category;
      sharesCategoryWithRustfmt = apfmt.category == rustfmtSpec.category;
      inherit ((stdlib.categories.resolve apfmt.category)) cardinality;
      kind = apfmt.install.kind;
      inherit (apfmt) provides;
      defaultEnable = apfmt.defaultEnable or false;
    };
    expected = {
      category = "lang.rust.linters.formatter";
      sharesCategoryWithRustfmt = true;
      cardinality = "zero-or-one";
      kind = "binary";
      provides = [ "rust.format" ];
      defaultEnable = false;
    };
  };

  # The shell gets the package. A custom project replaces the binary default,
  # so this leaf must add it itself; the treefmt entry needs the option.
  testApfmtAddsPackageAndSkipsTreefmtWithoutOption = {
    expr =
      let
        cfg = apfmt.project {
          pkgs = {
            apfmt = "apfmt-fixture";
          };
          options = { };
        };
      in
      {
        inherit (cfg) packages;
        hasTreefmt = cfg ? treefmt;
      };
    expected = {
      packages = [ "apfmt-fixture" ];
      hasTreefmt = false;
    };
  };

  # Files are formatted in place, for *.rs only.
  testApfmtFormatterIncludesRustOnly = {
    expr =
      let
        cfg = apfmt.project {
          pkgs = {
            apfmt = "apfmt-fixture";
            writeShellScript = name: _text: "script-${name}";
          };
          options.treefmt = { };
        };
      in
      cfg.treefmt.config.settings.formatter.apfmt.includes;
    expected = [ "*.rs" ];
  };
}
