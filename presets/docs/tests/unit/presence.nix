# docs.lint preset: the file-presence trigger turns it on, and the preset
# enables vale + harper. The trigger is a pure function of a root path, so
# this suite evaluates it against directories that exist in this checkout.
{ lib, ... }:
let
  presence = import ../../_presence.nix { inherit lib; };
  triggers = import ../../_triggers.nix;
  repo = <devenv4monorepo>;
  noDocs = <devenv4monorepo/tests/fixtures/stdlib-discover/_skip>;
in
{
  # The repository itself has docs/ and READMEs, so the condition holds here.
  testDocsTriggerOnRepositoryRoot = {
    expr = (presence repo).any;
    expected = true;
  };

  testDocsTriggerSeesEachSource = {
    expr = presence repo;
    expected = {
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

  # lint.nix declares docs.lint and enables both prose linters when triggered.
  testDocsLintPresetEnablesBothLinters = {
    expr =
      let
        decl = import ../../lint.nix { inherit lib; };
      in
      {
        inherit (decl) path;
        vale = decl.project.linters.vale.enable;
        harper = decl.project.linters.harper.enable;
      };
    expected = {
      path = [
        "docs"
        "lint"
      ];
      vale = true;
      harper = true;
    };
  };
}
