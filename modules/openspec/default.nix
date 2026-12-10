# Opt-in OpenSpec wrappers. Catalog pin installs `openspec`; these tasks do not
# scaffold until you run them. Docs: docs/content/openspec.md
_: {
  scripts = {
    "openspec:init".exec = ''
      set -euo pipefail
      if [ -d "$DEVENV_ROOT/openspec" ]; then
        echo "openspec:init: openspec/ already exists — skip or remove it first" >&2
        exit 1
      fi
      exec openspec init --tools cursor --scope project
    '';
    "openspec:update".exec = ''
      set -euo pipefail
      exec openspec update
    '';
    "openspec:validate".exec = ''
      set -euo pipefail
      exec openspec validate --all
    '';
  };

  tasks = {
    "openspec:init".exec = ''
      set -euo pipefail
      if [ -d "$DEVENV_ROOT/openspec" ]; then
        echo "openspec:init: openspec/ already exists — skip or remove it first" >&2
        exit 1
      fi
      exec openspec init --tools cursor --scope project
    '';
    "openspec:update".exec = ''
      set -euo pipefail
      exec openspec update
    '';
    "openspec:validate".exec = ''
      set -euo pipefail
      exec openspec validate --all
    '';
  };
}
