# docs.lint preset: the file-presence trigger turns it on, and the preset
# enables vale + harper. The trigger is a pure function of a root path, so
# this suite evaluates it against fixtures under tests/fixtures.
{ lib, ... }:
let
  decl = import ../../lint.nix { inherit lib; };
  presence = import ../../_presence.nix { inherit lib; };
  triggers = import ../../_triggers.nix;
  docs = ../fixtures/docs-present;
  noDocs = ../fixtures/no-docs;
  links = ../fixtures/links;

  evalLinters =
    root: extra:
    (lib.evalModules {
      modules = [
        {
          options.linters = lib.mkOption {
            type = lib.types.attrsOf (lib.types.attrsOf lib.types.bool);
            default = { };
          };
        }
        (decl.project {
          inherit lib;
          config.devenv.root = root;
        })
        { config = extra; }
      ];
    }).config.linters;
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

  # A missing root is reported, not thrown (also the pure-eval case).
  testDocsTriggerMissingRootStaysOff = {
    expr = presence (noDocs + "/does-not-exist");
    expected = {
      readable = false;
      any = false;
      anyDir = false;
      anyFile = false;
      anyRootMarkdown = false;
    };
  };

  # A dangling symlink or a symlink to a file is never descended into.
  testDocsTriggerSkipsSymlinks = {
    expr = presence links;
    expected = {
      readable = true;
      any = false;
      anyDir = false;
      anyFile = false;
      anyRootMarkdown = false;
    };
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

  # lint.nix declares docs.lint and stays opt-in.
  testDocsLintPresetShape = {
    expr = {
      inherit (decl) path defaultEnable;
    };
    expected = {
      path = [
        "docs"
        "lint"
      ];
      defaultEnable = false;
    };
  };

  # Vale needs a project .vale.ini; harper runs with defaults. Both are
  # mkDefault, so a consumer's explicit false still wins.
  testDocsLintLintersFollowConfigAndConsumer = {
    expr = {
      configured = evalLinters docs { };
      unconfigured = evalLinters noDocs { };
      consumerOff = evalLinters docs {
        linters.harper.enable = false;
        linters.vale.enable = false;
      };
    };
    expected = {
      configured = {
        harper.enable = true;
        vale.enable = true;
      };
      unconfigured = {
        harper.enable = true;
        vale.enable = false;
      };
      consumerOff = {
        harper.enable = false;
        vale.enable = false;
      };
    };
  };

  # The predicate reads the root from the config passed at realize time (the
  # loader never passes config when the declaration is imported).
  testDocsLintWhenUsesProjectRoot = {
    expr = {
      withDocs = decl.when { devenv.root = docs; };
      withoutDocs = decl.when { devenv.root = noDocs; };
    };
    expected = {
      withDocs = true;
      withoutDocs = false;
    };
  };

  # Opting in on an unreadable root warns instead of staying silently inert.
  testDocsLintWarnsWhenRootMissing = {
    expr =
      let
        e = lib.evalModules {
          modules = [
            {
              options.devenv.root = lib.mkOption { type = lib.types.path; };
              options.presets.docs.lint.enable = lib.mkOption {
                type = lib.types.bool;
                default = false;
              };
              options.warnings = lib.mkOption {
                type = lib.types.listOf lib.types.str;
                default = [ ];
              };
            }
            decl.module
            {
              config = {
                devenv.root = noDocs + "/does-not-exist";
                presets.docs.lint.enable = true;
              };
            }
          ];
        };
      in
      map (w: lib.hasInfix "cannot be read" w) e.config.warnings;
    expected = [ true ];
  };
}
