# The rustfmt leaf through the published loader: treefmt's rustfmt package
# follows the selected Rust toolchain (component, or a runtime wrapper for a
# toolchain file), a consumer definition wins, and the edition branches keep
# their emitted output.
{ lib, stdlib, ... }:
let
  host = import <devenv4monorepo/tests/lib/devenv-host.nix> { inherit lib stdlib; };

  # Real package-typed stubs: the host declares no pkgs, and the option shapes
  # below use lib.types.package like devenv does.
  stub = name: {
    type = "derivation";
    inherit name;
    outPath = "/pkgs/${name}";
  };
  pkgs = {
    rustfmt = stub "nixpkgs-rustfmt";
    toolchainRustfmt = stub "toolchain-rustfmt";
    rustToolchain = stub "rust-toolchain";
    writeShellScriptBin = name: text: (stub name) // { inherit text; };
  };
  pkgsStub = {
    _module.args = { inherit pkgs; };
  };

  # Mirrors devenv v2.4.0 rust.nix (src/modules/languages/rust.nix)
  # :199-218 (toolchain submodule, rustfmt nullOr package with a pkgs.rustfmt
  # default), :486-496 (toolchainFile path) and :242-248 (toolchainPackage
  # package). tests/lib/devenv-host.nix declares only languages.<lang>.enable.
  hostShapes = {
    options.languages.rust.toolchain = lib.mkOption {
      type = lib.types.submodule {
        freeformType = lib.types.attrsOf lib.types.package;
        options.rustfmt = lib.mkOption {
          type = lib.types.nullOr lib.types.package;
          default = pkgs.rustfmt;
        };
      };
      default = { };
    };
    options.languages.rust.toolchainFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
    };
    options.languages.rust.toolchainPackage = lib.mkOption {
      type = lib.types.package;
    };
  };

  eval =
    extra:
    (lib.evalModules {
      modules = [
        host
        pkgsStub
        (stdlib.devenv.load { })
        {
          languages.rust.enable = true;
          presets.rust.lint.rustfmt.enable = true;
        }
      ]
      ++ extra;
    }).config;

  rustfmtOf = cfg: cfg.treefmt.config.programs.rustfmt;
in
{
  # The toolchain rustfmt is what treefmt would run.
  testRustfmtPackageFollowsToolchain = {
    expr =
      (rustfmtOf (eval [
        hostShapes
        { languages.rust.toolchain.rustfmt = pkgs.toolchainRustfmt; }
      ])).package or null;
    expected = pkgs.toolchainRustfmt;
  };

  # A consumer's own plain definition wins over the framework's definition
  # (mkOverride 1250).
  testConsumerPackageWins = {
    expr =
      (rustfmtOf (eval [
        hostShapes
        { languages.rust.toolchain.rustfmt = pkgs.toolchainRustfmt; }
        { treefmt.config.programs.rustfmt.package = pkgs.rustfmt; }
      ])).package;
    expected = pkgs.rustfmt;
  };

  # A stock host (no `languages.rust.toolchain` option at all) is left alone,
  # so treefmt-nix's pkgs.rustfmt default applies in a real shell.
  testRustfmtPackageFallsBackWithoutToolchain = {
    expr = rustfmtOf (eval [ ]) ? package;
    expected = false;
  };

  # toolchainFile sets only toolchainPackage, so the package is a runtime
  # wrapper that prefers the profile's rustfmt and falls back to nixpkgs.
  # This branch wins over the explicit component also set here.
  testToolchainFileUsesRuntimeWrapper = {
    expr =
      let
        inherit
          (
            (rustfmtOf (eval [
              hostShapes
              {
                languages.rust.toolchain.rustfmt = pkgs.toolchainRustfmt;
                languages.rust.toolchainFile = ./default.nix;
                languages.rust.toolchainPackage = pkgs.rustToolchain;
              }
            ]))
          )
          package
          ;
      in
      {
        inherit (package) name text;
      };
    expected = {
      name = "rustfmt";
      text = ''
        if [ -x "${pkgs.rustToolchain.outPath}/bin/rustfmt" ]; then
          exec "${pkgs.rustToolchain.outPath}/bin/rustfmt" "$@"
        else
          exec "${pkgs.rustfmt.outPath}/bin/rustfmt" "$@"
        fi
      '';
    };
  };

  # The component options are nullOr package; null means no definition.
  testRustfmtPackageIgnoresNullComponent = {
    expr =
      rustfmtOf (eval [
        hostShapes
        { languages.rust.toolchain.rustfmt = null; }
      ])
      ? package;
    expected = false;
  };

  # A host that declares toolchainFile but no toolchainPackage falls through
  # to the component instead of building a wrapper with a missing path.
  testToolchainFileWithoutToolchainPackageFallsThrough = {
    expr =
      (rustfmtOf (eval [
        hostShapes
        {
          languages.rust.toolchainFile = ./default.nix;
          languages.rust.toolchain.rustfmt = pkgs.toolchainRustfmt;
        }
      ])).package or null;
    expected = pkgs.toolchainRustfmt;
  };

  # Edition set: the leaf asks treefmt-nix for --edition via this option.
  testEditionSetKeepsEditionOption = {
    expr =
      (rustfmtOf (eval [
        { supported.rust.edition = "2021"; }
      ])).edition;
    expected = "2021";
  };

  # Edition unset: the leaf forces the skip_children-only options.
  testEditionUnsetKeepsSkipChildrenOptions = {
    expr =
      (eval [
        { supported.rust.edition = null; }
      ]).treefmt.config.settings.formatter.rustfmt.options;
    expected = [
      "--config"
      "skip_children=true"
    ];
  };

  # The shipped combination: edition set plus the toolchain component keeps
  # enable, edition and package on the merged programs.rustfmt.
  testEditionSetMergesPackageAndEnable = {
    expr = rustfmtOf (eval [
      hostShapes
      {
        supported.rust.edition = "2021";
        languages.rust.toolchain.rustfmt = pkgs.toolchainRustfmt;
      }
    ]);
    expected = {
      enable = true;
      edition = "2021";
      package = pkgs.toolchainRustfmt;
    };
  };

  # Mirror of the other arm: edition unset plus the component keeps enable and
  # package, and the skip_children-only options.
  testEditionUnsetMergesPackageAndEnable = {
    expr =
      let
        cfg = eval [
          hostShapes
          {
            supported.rust.edition = null;
            languages.rust.toolchain.rustfmt = pkgs.toolchainRustfmt;
          }
        ];
      in
      {
        inherit (rustfmtOf cfg) enable package;
        options = cfg.treefmt.config.settings.formatter.rustfmt.options;
      };
    expected = {
      enable = true;
      package = pkgs.toolchainRustfmt;
      options = [
        "--config"
        "skip_children=true"
      ];
    };
  };

  # A consumer definition at mkDefault priority still wins over the
  # framework's mkOverride 1250; with the old mkDefault it would collide.
  testConsumerMkDefaultPackageWins = {
    expr =
      (rustfmtOf (eval [
        hostShapes
        { languages.rust.toolchain.rustfmt = pkgs.toolchainRustfmt; }
        { treefmt.config.programs.rustfmt.package = lib.mkDefault pkgs.rustfmt; }
      ])).package;
    expected = pkgs.rustfmt;
  };
}
