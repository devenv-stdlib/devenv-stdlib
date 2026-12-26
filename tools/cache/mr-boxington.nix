# mr-boxington (mbx): Cargo compile cache — local (devenv) leaf.
# Enabled by presets.cache.mr-boxington. The project payload puts mbx and its
# Cargo shim directory on PATH and runs `mbx setup --local` before shell entry;
# doctor/gc/stats are declared tasks, lowered on enable.
# Release pin lives here (install.kind = binary); stdlib.binary builds it.
# Note: `mbx setup --local` scopes the mise Cargo wrapper to the project, but
# may still write a user-level rust-analyzer check.overrideCommand (upstream).
{ lib, stdlib, ... }:
let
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

  archives = {
    x86_64-linux = {
      archive = "mbx-x86_64-unknown-linux-gnu.tar.gz";
      hash = "sha256-YOYY3vDY2eur+R363DRNFl8j0jNl4iSIo885qSvWKns=";
    };
    aarch64-linux = {
      archive = "mbx-aarch64-unknown-linux-gnu.tar.gz";
      hash = "sha256-+uwn6dU5wEfw1qw+ZZrLc9FWub47QhcSAbPF11KIe9c=";
    };
    aarch64-darwin = {
      archive = "mbx-aarch64-apple-darwin.tar.gz";
      hash = "sha256-6xhD1m9YyYeagVxwAGujqE3+eZb6sQ7y4v308TTjXpI=";
    };
  };

  release = stdlib.binary.fromGithubRelease {
    pname = "mr-boxington";
    version = "2.0.1";
    owner = "jdx";
    repo = "mr-boxington";
    bin = "mbx";
    inherit archives;
    # Prebuilt mbx links libgcc_s (not only libc).
    extraBuildInputs = pkgs': [ pkgs'.stdenv.cc.cc.lib ];
    meta = {
      description = "Shared Cargo build cache (mbx) across worktrees";
      license = lib.licenses.mit;
    };
  };

  # Tests may stub pkgs.mr-boxington; real evals use the GitHub release.
  # x86_64-darwin has no upstream asset: guard with an actionable message
  # (a pkgs.mr-boxington override still works there).
  package =
    pkgs':
    pkgs'.mr-boxington or (
      if archives ? ${pkgs'.stdenv.hostPlatform.system} then
        release pkgs'
      else
        throw "mr-boxington: no release for ${pkgs'.stdenv.hostPlatform.system} (upstream ships ${lib.concatStringsSep ", " (builtins.attrNames archives)}); disable presets.cache.mr-boxington on this platform or provide pkgs.mr-boxington"
    );

  # Store path when real package; plain name for unit-test stubs.
  binOf =
    pkgs':
    let
      mbx = package pkgs';
    in
    if builtins.isAttrs mbx && mbx ? outPath then "${mbx}/bin/mbx" else "mbx";
in
{
  name = "mr-boxington";
  category = "cache";
  install = {
    kind = "binary";
    inherit package;
  };
  minVersion = "2.0.0";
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
              # `devenv:files` is a devenv built-in, always present. Do not
              # order after `mise:install`: that task exists only in the
              # dogfood tree, and a dangling edge aborts `devenv shell`.
              after = [ "devenv:files" ];
            };
            "devenv:enterShell".after = [ "mr-boxington:setup" ];
          };
        }
      ]
    );
}
