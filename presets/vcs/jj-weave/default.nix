# jj + weave wiring (PRD #336, task #339).
#
# weave configures itself as a git merge driver through .gitattributes, but jj
# does not read .gitattributes for merges: jj resolves conflicts with its own
# merge machinery or a configured merge tool, so the weave driver is inert
# under jj unless jj is told to use it.
#
# This preset is active only when BOTH presets.vcs.jj and presets.vcs.weave are
# enabled (`requires`). It then points jj's merge tool at weave-driver in the
# repo's jj config. With only one of the two enabled the preset is inert with
# `strict = false` and fails evaluation with the default `strict = true`.
#
# merge-conflict-exit-codes (plural, a list) and merge-tool-edits-conflict-
# markers are what let jj parse weave's conflict markers when weave cannot
# resolve a hunk: weave exits 1 and writes git-style markers. A singular
# merge-conflict-exit-code is not a jj option and is silently ignored, which
# makes every unresolved conflict abort the resolve.
_: {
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
      # `.jj` is a directory in both colocated repos and jj workspaces (in a
      # workspace `.jj/repo` is a file pointing at the shared repo).
      if command -v jj >/dev/null 2>&1 && [ -e "$DEVENV_ROOT/.jj" ]; then
        if cfg=$(jj config path --repo); then
          mkdir -p "$(dirname "$cfg")"
          jj config set --repo merge-tools.weave.program weave-driver
          jj config set --repo merge-tools.weave.merge-args \
            '["$base", "$left", "$right", "-o", "$output", "-l", "$marker_length", "-p", "$path"]'
          jj config set --repo merge-tools.weave.merge-conflict-exit-codes '[1]'
          jj config set --repo merge-tools.weave.merge-tool-edits-conflict-markers true
          jj config set --repo merge-tools.weave.conflict-marker-style git
          jj config set --repo ui.merge-editor weave
          echo "jj: weave is wired as the merge tool in $cfg; resolve with 'jj resolve --tool weave'" >&2
        else
          echo "jj: could not locate the repo config; weave merge tool not wired" >&2
        fi
      fi
    '';
  };
}
