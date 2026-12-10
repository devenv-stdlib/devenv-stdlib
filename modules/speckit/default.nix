# Opt-in Spec Kit wrappers. Catalog pin installs `specify`; these tasks do not
# scaffold until you run them. Docs: docs/content/speckit.md
_: {
  scripts = {
    "speckit:init".exec = ''
      set -euo pipefail
      if [ -d "$DEVENV_ROOT/.specify" ]; then
        echo "speckit:init: .specify/ already exists — skip or remove it first" >&2
        exit 1
      fi
      exec specify init --here --force --non-interactive --integration cursor-agent --ignore-agent-tools
    '';
    "speckit:version".exec = ''
      set -euo pipefail
      exec specify version
    '';
  };

  tasks = {
    "speckit:init".exec = ''
      set -euo pipefail
      if [ -d "$DEVENV_ROOT/.specify" ]; then
        echo "speckit:init: .specify/ already exists — skip or remove it first" >&2
        exit 1
      fi
      exec specify init --here --force --non-interactive --integration cursor-agent --ignore-agent-tools
    '';
    "speckit:version".exec = ''
      set -euo pipefail
      exec specify version
    '';
  };
}
