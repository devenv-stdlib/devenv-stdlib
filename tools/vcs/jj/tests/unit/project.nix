# devenv loader coverage for the jj exclusivity assertions: jj + lane and
# jj + Entire fail at load, each tool alone loads clean, and a WIRE pair
# (Entire + lane) still coexists.
{ lib, ... }:
let
  devenvLoad = import <devenv4monorepo/stdlib/devenv.nix> { inherit lib; };

  freeform = lib.types.submodule {
    freeformType = lib.types.lazyAttrsOf lib.types.anything;
  };

  fixtureOptions = {
    name = lib.mkOption {
      type = lib.types.str;
      default = "fixture";
    };
    packages = lib.mkOption {
      type = lib.types.listOf lib.types.anything;
      default = [ ];
    };
    assertions = lib.mkOption {
      type = lib.types.listOf lib.types.anything;
      default = [ ];
    };
    warnings = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
    enterShell = lib.mkOption {
      type = lib.types.lines;
      default = "";
    };
    tasks = lib.mkOption {
      type = freeform;
      default = { };
    };
    scripts = lib.mkOption {
      type = lib.types.attrsOf freeform;
      default = { };
    };
  };

  eval =
    extra:
    (lib.evalModules {
      modules = [
        {
          _module.args.pkgs = {
            entire = "entire-fixture";
            jujutsu = "jj-fixture";
          };
        }
        {
          options = fixtureOptions;
          config = extra;
        }
        # The status summary would append its own enterShell snippet.
        { stdlib.report.enable = false; }
      ]
      ++ devenvLoad.modulesFor {
        categoryRoots = [ <devenv4monorepo/presets/vcs> ];
        tools = [ <devenv4monorepo/tools/vcs> ];
      };
    }).config;

  failedMessages = cfg: map (a: a.message) (lib.filter (a: !a.assertion) cfg.assertions);

  contains = needle: haystack: lib.hasInfix needle haystack;

  # jj snapshots every unignored file, so companion VCS artifacts are excluded
  # through .git/info/exclude at shell entry (sorted, deduplicated, idempotent).
  snippet = entries: ''
    _exclude="$DEVENV_ROOT/.git/info/exclude"
    if [ -d "$DEVENV_ROOT/.git" ]; then
      mkdir -p "$(dirname "$_exclude")"
      touch "$_exclude"
      for _entry in ${entries}; do
        grep -qxF "$_entry" "$_exclude" || printf '%s\n' "$_entry" >> "$_exclude"
      done
      unset _entry
    fi
    unset _exclude
  '';

  enterShell = extra: (eval extra).enterShell;

  enabled =
    cfg: names:
    lib.sort (a: b: a < b) (lib.filter (name: (cfg.tools.${name} or { }).enable or false) names);
in
{
  testVcsJjAndLaneExclusive = {
    expr =
      let
        messages = failedMessages (eval {
          presets.vcs.jj.enable = true;
          presets.vcs.lane.enable = true;
        });
      in
      {
        count = builtins.length messages;
        sharesWorkingCopy = lib.any (contains "cannot share a working copy") messages;
        pointsAtWorkspaceAdd = lib.any (contains "jj workspace add") messages;
      };
    expected = {
      count = 1;
      sharesWorkingCopy = true;
      pointsAtWorkspaceAdd = true;
    };
  };

  # The assertion is on the jj tool, so enabling both tools directly (no
  # preset) fails the same way.
  testVcsJjAndLaneExclusiveFromToolEnable = {
    expr =
      let
        messages = failedMessages (eval {
          tools.jj.enable = true;
          tools.lane.enable = true;
        });
      in
      lib.any (contains "cannot share a working copy") messages;
    expected = true;
  };

  testVcsJjAndEntireExclusive = {
    expr =
      let
        messages = failedMessages (eval {
          presets.vcs.jj.enable = true;
          presets.vcs.entire.enable = true;
        });
      in
      {
        count = builtins.length messages;
        linksEntire = lib.any (contains "entireio/cli#3346") messages;
        linksJj = lib.any (contains "jj-vcs/jj#3577") messages;
        suggestsGitSpine = lib.any (contains "Git spine") messages;
      };
    expected = {
      count = 1;
      linksEntire = true;
      linksJj = true;
      suggestsGitSpine = true;
    };
  };

  testVcsJjAloneLoadsClean = {
    expr =
      let
        cfg = eval { presets.vcs.jj.enable = true; };
      in
      {
        failed = failedMessages cfg;
        enabled = enabled cfg [
          "jj"
          "lane"
          "entire"
        ];
        hasPackage = builtins.elem "jj-fixture" cfg.packages;
      };
    expected = {
      failed = [ ];
      enabled = [ "jj" ];
      hasPackage = true;
    };
  };

  testVcsLaneAloneLoadsClean = {
    expr =
      let
        cfg = eval { presets.vcs.lane.enable = true; };
      in
      {
        failed = failedMessages cfg;
        enabled = enabled cfg [
          "jj"
          "lane"
          "entire"
        ];
      };
    expected = {
      failed = [ ];
      enabled = [ "lane" ];
    };
  };

  testVcsEntireAloneLoadsClean = {
    expr =
      let
        cfg = eval { presets.vcs.entire.enable = true; };
      in
      {
        failed = failedMessages cfg;
        enabled = enabled cfg [
          "jj"
          "lane"
          "entire"
        ];
      };
    expected = {
      failed = [ ];
      enabled = [ "entire" ];
    };
  };

  # WIRE verdict in the stack matrix: Entire's hooks reach lane worktrees,
  # so the pair must load with no failed assertion. (sem + inspect is the
  # COEXIST example, but those leaves are not on this branch yet.)
  testVcsEntireAndLaneCoexist = {
    expr =
      let
        cfg = eval {
          presets.vcs.entire.enable = true;
          presets.vcs.lane.enable = true;
        };
      in
      {
        failed = failedMessages cfg;
        enabled = enabled cfg [
          "entire"
          "lane"
        ];
      };
    expected = {
      failed = [ ];
      enabled = [
        "entire"
        "lane"
      ];
    };
  };

  testVcsJjIgnoresNothingAlone = {
    expr = enterShell { tools.jj.enable = true; };
    expected = "";
  };

  testVcsJjIgnoresSemArtifacts = {
    expr = enterShell {
      tools.jj.enable = true;
      tools.sem.enable = true;
    };
    expected = snippet "land.json view.html";
  };

  testVcsJjIgnoresInspectArtifacts = {
    expr = enterShell {
      tools.jj.enable = true;
      tools.inspect.enable = true;
    };
    expected = snippet "inspect.json land.json";
  };

  testVcsJjIgnoresAllStackArtifacts = {
    expr = enterShell {
      tools.jj.enable = true;
      tools.sem.enable = true;
      tools.inspect.enable = true;
    };
    expected = snippet "inspect.json land.json view.html";
  };

  testVcsJjIgnoresNothingWhenJjOff = {
    expr = enterShell {
      tools.sem.enable = true;
      tools.inspect.enable = true;
    };
    expected = "";
  };
}
