# mr-boxington (mbx): Cargo compile cache — local (devenv) leaf.
# Enabled by presets.cache.mr-boxington. The project payload puts mbx and its
# Cargo shim directory on PATH and runs `mbx setup --local` before shell entry;
# doctor/gc/stats are declared tasks, lowered by applyLocal on enable.
# Release pin lives here (install.kind = binary); stdlib/binary.nix builds it.
# Note: `mbx setup --local` scopes the mise Cargo wrapper to the project, but
# may still write a user-level rust-analyzer check.overrideCommand (upstream).
args@{
  pkgs,
  lib,
  config,
  ...
}:
if false then
  { inherit pkgs config; }
else
  let
    tool = import ../../stdlib/tool.nix { inherit lib; };
    binary = import ../../stdlib/binary.nix { inherit lib; };

    # Linux: ~/.local/share/mbx/bin; macOS: ~/Library/Application Support/mbx/bin
    # (see https://mr-boxington.jdx.dev/setup).
    shimPathSnippet = ''
      if [ "$(uname -s)" = Darwin ]; then
        _mbx_shim="$HOME/Library/Application Support/mbx/bin"
      else
        _mbx_shim="$HOME/.local/share/mbx/bin"
      fi
      if [ -d "$_mbx_shim" ]; then
        export PATH="$_mbx_shim:$PATH"
      fi
      unset _mbx_shim
    '';

    release = binary.fromGithubRelease {
      pname = "mr-boxington";
      version = "1.22.0";
      owner = "jdx";
      repo = "mr-boxington";
      bin = "mbx";
      archives = {
        x86_64-linux = {
          archive = "mbx-x86_64-unknown-linux-gnu.tar.gz";
          hash = "sha256-6z6MdCd9zIMUInuizTLvAKmjYuyKkM0G72WA60ims3U=";
        };
        aarch64-linux = {
          archive = "mbx-aarch64-unknown-linux-gnu.tar.gz";
          hash = "sha256-t6I1A9nvyzGUHh5ot4+LM2Q6BW8i05z/dF2rbxfttlI=";
        };
        aarch64-darwin = {
          archive = "mbx-aarch64-apple-darwin.tar.gz";
          hash = "sha256-5Ui1dYSYz4IqGAtjKFl+at7Y/puzBGzZGDmRcq4w3eI=";
        };
      };
      # Prebuilt mbx links libgcc_s (not only libc).
      extraBuildInputs = pkgs': [ pkgs'.stdenv.cc.cc.lib ];
      meta = {
        description = "Shared Cargo build cache (mbx) across worktrees";
        license = lib.licenses.mit;
      };
    };

    # Tests may stub pkgs.mr-boxington; real evals use the GitHub release.
    package = pkgs': pkgs'.mr-boxington or (release pkgs');

    # Store path when real package; plain name for unit-test stubs.
    binOf =
      pkgs':
      let
        mbx = package pkgs';
      in
      if builtins.isAttrs mbx && mbx ? outPath then "${mbx}/bin/mbx" else "mbx";
  in
  tool.binaryLeaf args {
    name = "mr-boxington";
    category = "cache";
    defaultEnable = false;
    inherit package;
    tasks =
      { pkgs, ... }:
      {
        doctor = {
          exec = ''
            set -euo pipefail
            ${binOf pkgs} doctor
          '';
        };
        gc = {
          exec = ''
            set -euo pipefail
            ${binOf pkgs} gc
          '';
        };
        stats = {
          exec = ''
            set -euo pipefail
            ${binOf pkgs} stats
          '';
        };
      };
    # Only emit `tasks` when the host declares that option: mkIf does not
    # suppress "option does not exist" in fixtures that omit it.
    project =
      {
        pkgs,
        lib,
        options,
        ...
      }:
      lib.mkMerge (
        [
          {
            packages = [ (package pkgs) ];
            enterShell = shimPathSnippet;
          }
        ]
        ++ lib.optionals (options ? tasks) [
          {
            tasks = {
              "mr-boxington:setup" = {
                exec = ''
                  set -euo pipefail
                  if ! ${binOf pkgs} setup --local; then
                    echo "mr-boxington: mbx setup --local failed (continuing)" >&2
                  fi
                '';
                after = [ "mise:install" ];
              };
              "devenv:enterShell".after = [ "mr-boxington:setup" ];
            };
          }
        ]
      );
  }
