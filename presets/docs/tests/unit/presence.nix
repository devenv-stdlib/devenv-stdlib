# docs.lint preset: the file-presence trigger turns it on, and the preset
# enables vale + harper. The trigger is a pure function of a root path, so
# this suite evaluates it against fixtures under tests/fixtures.
{ lib, ... }:
let
  presence = import ../../_presence.nix { inherit lib; };
  triggers = import ../../_triggers.nix;
  docs = ../fixtures/docs-present;
  noDocs = ../fixtures/no-docs;
in
{
  # A README and a docs/ directory at the root trigger the preset.
  testDocsTriggerOnDocsFixture = {
    expr = (presence docs).any;
    expected = true;
  };

  testDocsTriggerSeesEachSource = {
    expr = presence docs;
    expected = {
      readable = true;
      any = true;
      anyDir = true;
      anyFile = true;
      anyRootMarkdown = true;
    };
  };

  # A directory with no docs, prose files, or root markdown stays off.
  testDocsTriggerOffWithoutDocs = {
    expr = (presence noDocs).any;
    expected = false;
  };

  # The requested names are all covered, and docs/ + documentation/ count.
  testDocsTriggerSources = {
    expr = {
      files = triggers.fileNames;
      dirs = triggers.dirNames;
      inherit (triggers) rootMarkdown;
    };
    expected = {
      files = [
        "README.md"
        "AGENTS.md"
        "CLAUDE.md"
        "CONTRIBUTING.md"
        "CHANGELOG.md"
      ];
      dirs = [
        "docs"
        "documentation"
      ];
      rootMarkdown = true;
    };
  };

  # lint.nix declares docs.lint, stays opt-in, and enables both prose
  # linters when triggered.
  testDocsLintPresetEnablesBothLinters = {
    expr =
      let
        decl = import ../../lint.nix { inherit lib; };
      in
      {
        inherit (decl) path defaultEnable;
        vale = decl.project.linters.vale.enable;
        harper = decl.project.linters.harper.enable;
      };
    expected = {
      path = [
        "docs"
        "lint"
      ];
      defaultEnable = false;
      vale = true;
      harper = true;
    };
  };

  # The predicate reads the root from the config passed at realize time (the
  # loader never passes config when the declaration is imported).
  testDocsLintWhenUsesProjectRoot = {
    expr =
      let
        decl = import ../../lint.nix { inherit lib; };
      in
      {
        withDocs = decl.when { devenv.root = docs; };
        withoutDocs = decl.when { devenv.root = noDocs; };
      };
    expected = {
      withDocs = true;
      withoutDocs = false;
    };
  };
}
