{ lib, ... }:
let
  stdlib = import <devenv4monorepo/stdlib> { inherit lib; };
  # Owner suite: load only this leaf (discover on tools/<…>/<name>/ is empty — tests/ skipped).
  discovered = stdlib.mkTool.specs [ <devenv4monorepo/tools/cache/mr-boxington.nix> ];
  byName = lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d) discovered);
  mbx = byName."mr-boxington".spec;
  systems = [
    "x86_64-linux"
    "aarch64-linux"
    "aarch64-darwin"
  ];
  # Minimal pkgs stub per system: the release helper only needs stdenv,
  # fetchurl and autoPatchelfHook, and a unit eval builds nothing.
  stubPkgs = system: {
    stdenv = {
      hostPlatform = {
        inherit system;
        isLinux = system != "aarch64-darwin";
        isDarwin = system == "aarch64-darwin";
      };
      cc = {
        libc = null;
        cc.lib = null;
      };
      mkDerivation = attrs: attrs;
    };
    fetchurl = args: args;
    autoPatchelfHook = null;
  };
  release = system: mbx.install.package (stubPkgs system);
  taskLeaves =
    let
      raw = mbx.tasks or { };
      resolved = if builtins.isFunction raw then raw { pkgs = { }; } else raw;
    in
    lib.sort (a: b: a < b) (builtins.attrNames resolved);
in
{
  testStdlibMrBoxingtonIsBinary = {
    expr = {
      inherit (mbx)
        category
        upgrade
        defaultEnable
        path
        ;
      inherit (mbx.install) kind;
      packageIsFn = builtins.isFunction mbx.install.package;
      inherit taskLeaves;
    };
    expected = {
      category = "cache";
      upgrade = "self";
      defaultEnable = false;
      kind = "binary";
      packageIsFn = true;
      path = [
        "cache"
        "mr-boxington"
      ];
      taskLeaves = [
        "doctor"
        "gc"
        "stats"
      ];
    };
  };

  # x86_64-darwin has no upstream asset: the package guards with a throw
  # instead of a fetchurl error. A pkgs.mr-boxington override still wins.
  testStdlibMrBoxingtonGuardsUnsupportedDarwin = {
    expr = {
      guarded =
        (builtins.tryEval (
          mbx.install.package {
            stdenv.hostPlatform.system = "x86_64-darwin";
          }
        )).success;
      override = mbx.install.package { mr-boxington = "mbx-fixture"; };
    };
    expected = {
      guarded = false;
      override = "mbx-fixture";
    };
  };
  testStdlibMrBoxingtonPinsRelease = {
    expr = map (
      system:
      let
        pinned = release system;
      in
      {
        inherit system;
        inherit (pinned) version;
        inherit (pinned.src) url hash;
      }
    ) systems;
    expected = [
      {
        system = "x86_64-linux";
        version = "2.0.1";
        url = "https://github.com/jdx/mr-boxington/releases/download/v2.0.1/mbx-x86_64-unknown-linux-gnu.tar.gz";
        hash = "sha256-YOYY3vDY2eur+R363DRNFl8j0jNl4iSIo885qSvWKns=";
      }
      {
        system = "aarch64-linux";
        version = "2.0.1";
        url = "https://github.com/jdx/mr-boxington/releases/download/v2.0.1/mbx-aarch64-unknown-linux-gnu.tar.gz";
        hash = "sha256-+uwn6dU5wEfw1qw+ZZrLc9FWub47QhcSAbPF11KIe9c=";
      }
      {
        system = "aarch64-darwin";
        version = "2.0.1";
        url = "https://github.com/jdx/mr-boxington/releases/download/v2.0.1/mbx-aarch64-apple-darwin.tar.gz";
        hash = "sha256-6xhD1m9YyYeagVxwAGujqE3+eZb6sQ7y4v308TTjXpI=";
      }
    ];
  };

  testStdlibMrBoxingtonVersionGate = {
    expr =
      let
        version = stdlib.tool.version;
        gate =
          execEnabled: output:
          version.gate {
            inherit execEnabled;
            spec = mbx;
            pkgs.mr-boxington = {
              type = "derivation";
              outPath = "/mr-boxington";
              meta.mainProgram = "mbx";
            };
            probe =
              _: exe:
              if execEnabled && exe == "/mr-boxington/bin/mbx" then
                output
              else
                throw "unexpected version probe: ${exe}";
          };
      in
      {
        inherit (mbx) minVersion;
        off = gate false "";
        current = map (a: a.assertion) (gate true "mbx ${(release "x86_64-linux").version}");
        old = gate true "mbx 1.9.0";
      };
    expected = {
      minVersion = "2.0.0";
      off = [ ];
      current = [ true ];
      old = [
        {
          assertion = false;
          message = "stdlib.assert.minVersion: tools.mr-boxington: installed 1.9.0 < minVersion 2.0.0";
        }
      ];
    };
  };
}
