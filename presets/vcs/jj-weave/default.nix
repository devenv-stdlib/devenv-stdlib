# jj + weave wiring (PRD #336, task #339).
#
# weave configures itself as a git merge driver through .gitattributes, but jj
# does not read .gitattributes for merges: jj resolves conflicts with its own
# merge machinery or a configured merge tool, so the weave driver is inert
# under jj unless jj is told to use it.
#
# This preset is active only when BOTH presets.vcs.jj and presets.vcs.weave are
# enabled (`requires`). It then points jj's merge tool at weave-driver in the
# repo's jj config and warns that `weave setup` (the git-side wiring) is
# skipped under jj. With only one of the two enabled nothing is written.
{ ... }:
{
  path = [
    "vcs"
    "jj-weave"
  ];
  description = "Wire weave as jj's merge tool when both jj and weave are enabled.";
  defaultEnable = false;
  categoryPolicy = false;
  when = _: true;
  requires = [
    {
      assertion = cfg: cfg.presets.vcs.jj.enable or false;
      message = "jj-weave wiring requires presets.vcs.jj.enable";
    }
    {
      assertion = cfg: cfg.presets.vcs.weave.enable or false;
      message = "jj-weave wiring requires presets.vcs.weave.enable";
    }
  ];
  project = _: {
    enterShell = ''
      if command -v jj >/dev/null 2>&1 && [ -d "$DEVENV_ROOT/.jj" ]; then
        cfg=$(jj config path --repo 2>/dev/null || true)
        if [ -n "$cfg" ]; then
          mkdir -p "$(dirname "$cfg")"
          jj config set --repo merge-tools.weave.program weave-driver
          jj config set --repo merge-tools.weave.merge-args \
            '["$base", "$left", "$right", "-o", "$output", "-l", "$marker_length", "-p", "$path"]'
          jj config set --repo merge-tools.weave.merge-conflict-exit-code 1
          jj config set --repo merge-tools.weave.conflict-marker-style git
          jj config set --repo ui.merge-editor weave
        fi
        echo "jj: weave is wired as the merge tool; 'weave setup' (git merge driver) is skipped under jj" >&2
      fi
    '';
  };
}
