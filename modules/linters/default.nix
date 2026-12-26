# First-class linters.* options — parallel to languages.*.
# Treefmt-backed entries lower into devenv's treefmt integration:
#   https://devenv.sh/integrations/treefmt/
# Prek-backed entries are defined in modules/hooks/common.nix and gated here.
{
  lib,
  config,
  stdlib,
  ...
}:
let
  lintersLib = stdlib.linters;
  cfg = config.linters;

  treefmtEnabled = lib.any (name: cfg.${name}.enable) (builtins.attrNames lintersLib.treefmt);

  treefmtPrograms = lib.mkMerge (
    lib.mapAttrsToList (
      name: meta:
      lib.mkIf cfg.${name}.enable {
        ${meta.program} = {
          enable = true;
        }
        // lib.optionalAttrs (name == "nixf-diagnose") {
          # nixf does not know experimental builtins such as builtins.getFlake;
          # evaluation still rejects genuinely unknown builtins.
          ignore = [ "sema-primop-unknown" ];
        }
        // lib.optionalAttrs (name == "yamlfmt") {
          # Nested under the program — do not `//` a sibling yamlfmt.settings
          # attrset or it replaces `{ enable = true; }` entirely.
          settings = {
            gitignore_excludes = true;
            exclude = [ ".pre-commit-config.yaml" ];
            formatter = {
              type = "basic";
              retain_line_breaks_single = true;
            };
          };
        }
        // lib.optionalAttrs (name == "typos") {
          # typos is a checker, not a formatter: --write-changes can replace a
          # valid identifier with a dictionary word and leave the staged file
          # corrupted. Report instead and let the treefmt hook fail.
          autoFix = false;
        };
      }
    ) lintersLib.treefmt
  );
in
{
  imports = [ ./gitignore.nix ];

  options.linters = lib.mapAttrs (
    _name: meta:
    {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = meta.defaultEnable;
        description = meta.description + " Backend: ${meta.backend}.";
      };
    }
    // lib.optionalAttrs (meta.backend == "treefmt") {
      # Escape hatch for treefmt-nix program settings (edition, package, …).
      settings = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = { };
        description = "Extra attributes merged into treefmt.config.programs.${meta.program}.";
      };
    }
  ) lintersLib.catalog;

  config = lib.mkMerge [
    {
      # devenv treefmt integration (requires treefmt-nix input in devenv.yaml).
      treefmt.enable = lib.mkDefault treefmtEnabled;

      # One git-hooks entry runs the whole treefmt suite (same wrapper as `treefmt`).
      # CI (`prek run --all-files`) must fail when formatting would rewrite files —
      # not silently format-and-pass. git-hooks.nix only maps settings.fail-on-change
      # / no-cache onto the entry; prefer `treefmt --ci --verbose` instead:
      # `--ci` implies `--fail-on-change` and `--no-cache`, and `--verbose` surfaces
      # which formatter failed and why in prek/CI logs.
      # Gate on treefmtEnabled (from linters.*.enable), not config.treefmt.enable:
      # reading the option here while also defining it causes infinite recursion.
      git-hooks.hooks.treefmt = lib.mkIf treefmtEnabled {
        enable = true;
        settings = {
          # Leave false so git-hooks.nix does not also append redundant flags.
          fail-on-change = false;
          no-cache = false;
        };
        args = [
          "--ci"
          "--verbose"
        ];
      };

      # Vendored skills / agent integration / Spec Kit scaffold — not ours to reflow
      # (matches git-hooks.excludes). Also ignore stray relative Nix stores
      # (bad XDG_CACHE_HOME) and build products.
      treefmt.config.settings.global.excludes = [
        ".agents/skills/*"
        ".cursor/skills/*"
        ".opencode/*"
        ".specify/scripts/*"
        ".specify/templates/*"
        ".specify/workflows/*"
        ".specify/integrations/*"
        # github/gitignore data, copied verbatim (not ours to reformat or
        # spell-check).
        "stdlib/gitignore/templates/*"
        ".devenv/*"
        ".git/*"
        ".pre-commit-config.yaml"
        "nix/**"
        "result"
        "result-*"
        "junit/**"
        # Copier owns its answers files and rewrites them on update; yamlfmt
        # would join the 80-column wrapping Copier writes.
        # treefmt matches from the tree root: the bare glob covers the root
        # only, the **/ glob covers subdirectories.
        ".copier-answers*.yml"
        "**/.copier-answers*.yml"
      ];

      # devenv schedules treefmt before enterShell by default; that rewrites the
      # whole tree on every shell. Opt into explicit `treefmt` / prek instead.
      tasks."devenv:treefmt:run".exec = lib.mkForce "true";
    }

    (lib.mkIf treefmtEnabled {
      treefmt.config.programs = lib.mkMerge (
        [
          treefmtPrograms
        ]
        ++ lib.mapAttrsToList (
          name: meta:
          lib.mkIf (cfg.${name}.enable && cfg.${name}.settings != { }) {
            ${meta.program} = cfg.${name}.settings;
          }
        ) lintersLib.treefmt
      );
    })
  ];
}
