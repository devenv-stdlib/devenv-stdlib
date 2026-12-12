# Private to this repository (#219). Enables every catalog linter this tree can
# run once defaults go off. The list comes from stdlib.linters.catalog, so a new
# catalog entry is dogfooded here without a second copy. Excluded on purpose:
# lychee (network flake rate; docs.link-check is waived in devenv.nix).
{ lib, stdlib, ... }:
{
  description = "Catalog formatters and residual prek hooks for this repository.";
  categoryPolicy = false;
  when = _: true;
  project = {
    linters =
      lib.genAttrs (lib.subtractLists [ "lychee" ] (builtins.attrNames stdlib.linters.catalog))
        (_: {
          enable = true;
        });
    # harper-cli has no config file (harper-ls reads .harper.toml through the
    # editor), so this repo's dictionary and rule exceptions ride on the hook
    # args. The dictionary is repo-local; the shared hook stays dictionary-free
    # so consumers are not pointed at a file they do not have.
    # Ignored rules are wrong for technical docs, not for prose:
    # - UseTitleCase: headings are sentence case in docs/content.
    # - SentenceCapitalization: table cells and command lists are fragments.
    # - OrthographicConsistency: identifiers (aarch64, GitHub, ids) as written.
    # - SpellCheck: typos is the always-on spell check; harper flags our tool names.
    # - SplitWords / DisjointPrefixes: closed and hyphenated compounds
    #   (gitignored, worktree, debtmap, non-empty, re-export) are intentional.
    # - ExpandConfiguration / ExpandMinimum: `config` and `min` are code identifiers.
    # - PhrasalVerbAsCompoundNoun: setup / plugin / layout are nouns here.
    # - NeverMind: nvm is a tool name.
    # - MissingPreposition / MissingTo / MassNouns: heuristics that misfire on
    #   technical nouns ("fails closed", "one cardinality", "a binding").
    # - LongSentences: a readability threshold; docs lists are intentionally dense.
    # - OxfordComma / DiscourseMarkers / AvoidAndAlso: punctuation and filler
    #   style, not correctness; the docs use list prose deliberately.
    # - ThereToTheir / WrongNegative / HowTo: heuristics that misfire on code
    #   spans ("INV", `how [pre-commit.ci]`).
    # - ExpandDependencies / ExpandDirectory / ExpandArgument: `deps`, `dir`,
    #   `args` are option and variable names in specs.
    # - ExpandStandardInputAndOutput: stdin/stdout/stderr are the real names.
    # - OkToOkay / AnA / Codebase / CompoundNouns / NounVerbConfusion: style
    #   preferences or flags on quoted fragments in design notes.
    git-hooks.hooks.harper.args = [
      "--user-dict-path"
      ".harper-dictionary.txt"
      "--ignore"
      (lib.concatStringsSep "," [
        "UseTitleCase"
        "SentenceCapitalization"
        "OrthographicConsistency"
        "SpellCheck"
        "SplitWords"
        "DisjointPrefixes"
        "ExpandConfiguration"
        "ExpandMinimum"
        "PhrasalVerbAsCompoundNoun"
        "NeverMind"
        "MissingPreposition"
        "MissingTo"
        "MassNouns"
        "LongSentences"
        "OxfordComma"
        "DiscourseMarkers"
        "AvoidAndAlso"
        "ThereToTheir"
        "WrongNegative"
        "HowTo"
        "ExpandDependencies"
        "ExpandDirectory"
        "ExpandArgument"
        "ExpandStandardInputAndOutput"
        "OkToOkay"
        "AnA"
        "Codebase"
        "CompoundNouns"
        "NounVerbConfusion"
      ])
    ];
  };
}
