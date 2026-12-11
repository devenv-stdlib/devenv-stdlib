# Golden for the VCS agent stack interaction matrix (docs/content/tools.md,
# "VCS agent stack interaction matrix"). The six tools compose in pairs, and
# each unordered pair has exactly one verdict:
#
#   COEXIST - both may be enabled; they touch different files or layers.
#   WIRE    - both may be enabled, but devenv-stdlib must wire them together.
#   EXCLUSIVE - never in one working copy; the entry names the tracking issue.
#
# The source of truth is the approved PRD for #336 (§6.1 interaction matrix)
# and the matching table in docs/content/tools.md. Changing a verdict here is
# changing the product contract: update the PRD and the docs table in the same
# commit.
{ lib, ... }:
let
  tools = [
    "entire"
    "inspect"
    "jj"
    "lane"
    "sem"
    "weave"
  ];

  verdicts = [
    "COEXIST"
    "WIRE"
    "EXCLUSIVE"
  ];

  # One entry per unordered pair, written [ a b ] with a < b. "with rule"
  # pairs keep the COEXIST verdict; the rule lives in the docs table.
  matrix = [
    {
      pair = [
        "entire"
        "inspect"
      ];
      verdict = "COEXIST";
    }
    {
      pair = [
        "entire"
        "jj"
      ];
      verdict = "EXCLUSIVE";
      issue = "https://github.com/entireio/cli/issues/3346";
      also = "https://github.com/jj-vcs/jj/issues/3577";
    }
    {
      pair = [
        "entire"
        "lane"
      ];
      verdict = "WIRE";
    }
    {
      pair = [
        "entire"
        "sem"
      ];
      verdict = "COEXIST";
    }
    {
      pair = [
        "entire"
        "weave"
      ];
      verdict = "COEXIST";
    }
    {
      pair = [
        "inspect"
        "jj"
      ];
      verdict = "COEXIST";
    }
    {
      pair = [
        "inspect"
        "lane"
      ];
      verdict = "COEXIST";
    }
    {
      pair = [
        "inspect"
        "sem"
      ];
      verdict = "COEXIST";
    }
    {
      pair = [
        "inspect"
        "weave"
      ];
      verdict = "COEXIST";
    }
    {
      pair = [
        "jj"
        "lane"
      ];
      verdict = "EXCLUSIVE";
      issue = "https://github.com/devenv-stdlib/devenv-stdlib/issues/336";
    }
    {
      pair = [
        "jj"
        "sem"
      ];
      verdict = "COEXIST";
    }
    {
      pair = [
        "jj"
        "weave"
      ];
      verdict = "WIRE";
    }
    {
      pair = [
        "lane"
        "sem"
      ];
      verdict = "COEXIST";
    }
    {
      pair = [
        "lane"
        "weave"
      ];
      verdict = "COEXIST";
    }
    {
      pair = [
        "sem"
        "weave"
      ];
      verdict = "COEXIST";
    }
  ];

  pairKey =
    pair:
    if builtins.length pair != 2 then
      throw "vcs-stack-matrix: a pair is exactly two tools, got ${toString pair}"
    else
      lib.concatStringsSep "+" (lib.sort (a: b: a < b) pair);

  keys = map (entry: pairKey entry.pair) matrix;
  byKey = lib.listToAttrs (map (entry: lib.nameValuePair (pairKey entry.pair) entry) matrix);
  allPairs = lib.concatLists (
    lib.genList (
      i:
      lib.genList (
        j:
        pairKey [
          (lib.elemAt tools i)
          (lib.elemAt tools (i + 1 + j))
        ]
      ) (builtins.length tools - i - 1)
    ) (builtins.length tools - 1)
  );
in
{
  # Six tools, one entry per unordered pair, no repeats.
  testVcsStackMatrixCoversEveryPair = {
    expr = {
      tools = builtins.length tools;
      entries = builtins.length matrix;
      expectedPairs = builtins.length allPairs;
      duplicates = lib.unique (lib.filter (key: lib.count (other: other == key) keys > 1) keys);
      missing = lib.filter (key: !(byKey ? ${key})) allPairs;
    };
    expected = {
      tools = 6;
      entries = 15;
      expectedPairs = 15;
      duplicates = [ ];
      missing = [ ];
    };
  };

  # Each pair is two known tools, written smallest first, with one known verdict.
  testVcsStackMatrixEntriesAreWellFormed = {
    expr = {
      pairsSorted = lib.all (entry: entry.pair == lib.sort (a: b: a < b) entry.pair) matrix;
      pairsDistinct = lib.all (entry: (lib.unique entry.pair) == entry.pair) matrix;
      toolsKnown = lib.all (entry: lib.all (name: lib.elem name tools) entry.pair) matrix;
      verdictsKnown = lib.all (entry: lib.elem entry.verdict verdicts) matrix;
      exclusiveCites = lib.all (
        entry:
        entry.verdict != "EXCLUSIVE" || (entry ? issue && lib.hasPrefix "https://github.com/" entry.issue)
      ) matrix;
    };
    expected = {
      pairsSorted = true;
      pairsDistinct = true;
      toolsKnown = true;
      verdictsKnown = true;
      exclusiveCites = true;
    };
  };

  # An EXCLUSIVE pair is never silently misconfigured: it names the issue that
  # tracks removing it. jj+lane cites the stack PRD; Entire+jj cites upstream.
  testVcsStackExclusivePairsCiteAnIssue = {
    expr =
      let
        exclusive = lib.filter (entry: entry.verdict == "EXCLUSIVE") matrix;
      in
      {
        pairs = map (entry: pairKey entry.pair) exclusive;
        allCite = lib.all (
          entry: entry ? issue && lib.hasPrefix "https://github.com/" entry.issue
        ) exclusive;
      };
    expected = {
      pairs = [
        "entire+jj"
        "jj+lane"
      ];
      allCite = true;
    };
  };

  # The two wirings the PRD locks: jj gets weave as a merge tool, and Entire's
  # hooks reach lane worktrees. Everything else is plain coexistence.
  testVcsStackWiredPairs = {
    expr = lib.sort (a: b: a < b) (
      map (entry: pairKey entry.pair) (lib.filter (entry: entry.verdict == "WIRE") matrix)
    );
    expected = [
      "entire+lane"
      "jj+weave"
    ];
  };

  # The full verdict table as one golden: any change to any pair fails here.
  testVcsStackMatrixGolden = {
    expr = lib.mapAttrs (_: entry: entry.verdict) byKey;
    expected = {
      "entire+inspect" = "COEXIST";
      "entire+jj" = "EXCLUSIVE";
      "entire+lane" = "WIRE";
      "entire+sem" = "COEXIST";
      "entire+weave" = "COEXIST";
      "inspect+jj" = "COEXIST";
      "inspect+lane" = "COEXIST";
      "inspect+sem" = "COEXIST";
      "inspect+weave" = "COEXIST";
      "jj+lane" = "EXCLUSIVE";
      "jj+sem" = "COEXIST";
      "jj+weave" = "WIRE";
      "lane+sem" = "COEXIST";
      "lane+weave" = "COEXIST";
      "sem+weave" = "COEXIST";
    };
  };
}
