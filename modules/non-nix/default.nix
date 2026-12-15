# Non-Nix catalog editors (add/remove [[tool]] entries) and the Nix
# promotion of catalog CLIs: the upgrade job builds them in upgrade/packages
# (prebuilt upstream artifacts), the overlay makes them available to
# stdlib.catalog.resolve, and an entry is promoted when its nixAttr is set.
{
  lib,
  ...
}:
{
  # Lazy: the package set is only built when a catalog CLI is actually
  # resolved, so evaluating modules (cardinality tests, docs) stays cheap.
  overlays = [
    (
      final: _prev:
      import ../../upgrade/packages {
        pkgs = final;
        inherit lib;
      }
    )
  ];

  scripts = {
    "non-nix:add-local".exec = ''
      set -euo pipefail
      exec bash "$DEVENV_ROOT/modules/non-nix/edit-catalog.sh" add-local "$@"
    '';
    "non-nix:remove-local".exec = ''
      set -euo pipefail
      exec bash "$DEVENV_ROOT/modules/non-nix/edit-catalog.sh" remove-local "$@"
    '';
    "non-nix:add".exec = ''
      set -euo pipefail
      exec bash "$DEVENV_ROOT/modules/non-nix/edit-catalog.sh" add "$@"
    '';
    "non-nix:remove".exec = ''
      set -euo pipefail
      exec bash "$DEVENV_ROOT/modules/non-nix/edit-catalog.sh" remove "$@"
    '';
  };

  tasks = {
    "non-nix:add-local".exec = ''
      set -euo pipefail
      exec bash "$DEVENV_ROOT/modules/non-nix/edit-catalog.sh" add-local "$@"
    '';
    "non-nix:remove-local".exec = ''
      set -euo pipefail
      exec bash "$DEVENV_ROOT/modules/non-nix/edit-catalog.sh" remove-local "$@"
    '';
    "non-nix:add".exec = ''
      set -euo pipefail
      exec bash "$DEVENV_ROOT/modules/non-nix/edit-catalog.sh" add "$@"
    '';
    "non-nix:remove".exec = ''
      set -euo pipefail
      exec bash "$DEVENV_ROOT/modules/non-nix/edit-catalog.sh" remove "$@"
    '';
  };
}
