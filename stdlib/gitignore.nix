# Managed .gitignore section from the enabled stack.
#
# Entries come from three places:
#   1. Templates for available languages and services (gitignore/catalog.nix,
#      gated by stdlib/category-policy.nix availability: languages.<id>.enable
#      or stdlib.categories.policies.<id>.available, same for services.<id>).
#      A language enabled only by another language's devenv module does not
#      count here (stdlib/private/language-availability.nix).
#   2. `gitignore` declarations of enabled tools and applied presets.
#      stdlib/tool.nix and stdlib/devenv.nix lower them into
#      stdlib.gitignore.declarations under their own mkIf.
#   3. stdlib.gitignore.extra, the project's own lines.
#
# The rendered section lives between markers in the project's .gitignore. The
# writer (stdlib/private/gitignore-block.sh) rewrites only that section, so
# hand-written entries outside it are preserved byte for byte.
#
# enterShell writes it automatically while linters.lychee is enabled or devenv
# generates the pre-commit configuration, unless DEVENV_STDLIB_DRY_RUN=1.
# Otherwise enterShell dry-runs it. The
# `stdlib:update-gitignore` task also writes it (stdlib.generated, mode = block:
# staleness is the writer's own --dry-run, not a cmp against static source).
#
# Ordering inside the block is git-safe: plain ignore patterns are sorted (a
# union of ignores is order-insensitive), negations (!) follow in first-seen
# order so a re-include always wins over every ignore, and extra lines stay
# verbatim at the end (last match wins, so a project can still override).
{ lib }:
let
  categoryPolicy = import ./category-policy.nix { inherit lib; };
  availability = import ./private/language-availability.nix { inherit lib; };
  supported = import ./devenv-supported.nix;
  catalog = import ./gitignore/catalog.nix;

  templatesDir = ./gitignore/templates;

  beginMarker = "# >>> devenv-stdlib >>>";
  endMarker = "# <<< devenv-stdlib <<<";

  # One template as a list of lines: comments and blank lines dropped, line
  # endings normalized, outer spaces trimmed. Negations (!foo) are kept.
  templateLines =
    name:
    let
      text = builtins.readFile (templatesDir + "/${name}.gitignore");
      raw = lib.splitString "\n" (lib.replaceStrings [ "\r\n" "\r" ] [ "\n" "\n" ] text);
      trimmed = map (line: lib.removeSuffix " " (lib.removePrefix " " line)) raw;
    in
    lib.filter (line: line != "" && !(lib.hasPrefix "#" line)) trimmed;

  # Templates for available languages/services, as { id, name, lines } in id
  # order. languages.<id> / services.<id> = false opts one id out; unset means
  # enabled.
  defaults =
    {
      config ? { },
      languages ? { },
      services ? { },
      options ? null,
    }:
    let
      # Intent only: a language enabled solely by another language's module
      # does not get its template.
      availabilityConfig = availability.intendedLanguages options config;
      langHits = lib.concatMap (
        lang:
        let
          name = catalog.languages.${lang} or null;
        in
        lib.optional
          (
            name != null
            && (languages.${lang} or true)
            && categoryPolicy.languageAvailable lang availabilityConfig
          )
          {
            id = "lang.${lang}";
            inherit name;
          }
      ) supported.languages;
      serviceHits = lib.concatMap (
        svc:
        let
          name = catalog.services.${svc} or null;
        in
        lib.optional
          (name != null && (services.${svc} or true) && categoryPolicy.serviceAvailable svc config)
          {
            id = "services.${svc}";
            inherit name;
          }
      ) supported.services;
    in
    map (hit: {
      inherit (hit) id name;
      lines = templateLines hit.name;
    }) (langHits ++ serviceHits);

  # Multi-line strings split into lines; blank lines dropped.
  rawLines =
    lines: lib.filter (line: line != "") (lib.concatMap (line: lib.splitString "\n" line) lines);

  isNegation = line: lib.hasPrefix "!" line;
  isComment = line: lib.hasPrefix "#" line;

  # Merge into block lines, separated by one blank line per non-empty group:
  # sorted plain patterns, negations in first-seen order, then the tail
  # (declared comments and stdlib.gitignore.extra) verbatim last, so a project
  # line can still override a generated pattern (git: last match wins).
  entries =
    {
      config ? { },
      declarations ? [ ],
      extra ? [ ],
      languages ? { },
      services ? { },
      options ? null,
    }:
    let
      # { name, entries }: declarations sort by name so the result does not
      # depend on module order.
      sortedDecls = lib.sort (a: b: (a.name or "") < (b.name or "")) declarations;
      declared = lib.concatMap (d: rawLines (d.entries or [ ])) sortedDecls;
      fromTemplates = lib.concatMap (d: d.lines) (defaults {
        inherit
          config
          languages
          services
          options
          ;
      });
      all = fromTemplates ++ declared;
      patterns = lib.sort (a: b: a < b) (
        lib.unique (lib.filter (line: !(isNegation line) && !(isComment line)) all)
      );
      negations = lib.unique (lib.filter isNegation all);
      # Comments declared by tools/presets stay with the generated part.
      comments = lib.unique (lib.filter isComment all);
      # Extra is the project's own text: verbatim, after everything else, and
      # de-duplicated only within itself. A line that repeats a generated
      # pattern stays, because it can be a deliberate re-ignore after a
      # generated negation (git: last match wins).
      extraLines = lib.unique (rawLines extra);
      tail = comments ++ lib.filter (line: !(lib.elem line comments)) extraLines;
      groups = lib.filter (group: group != [ ]) [
        patterns
        negations
        tail
      ];
      separated = lib.concatLists (lib.intersperse [ "" ] groups);
    in
    separated;

  # The full section with markers. An empty line list renders the markers only.
  renderBlock =
    {
      lines ? [ ],
    }:
    beginMarker + "\n" + lib.concatMapStrings (line: line + "\n") lines + endMarker + "\n";

  optionsModule =
    { lib, ... }:
    {
      options.stdlib.gitignore = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = ''
            Manage a .gitignore section between devenv-stdlib markers from the
            languages the project enables, services, tools and presets. Enabled
            by default when linters.lychee is enabled or devenv generates the
            pre-commit configuration; otherwise off by default.
            Set to false to leave .gitignore unmanaged.
          '';
        };
        path = lib.mkOption {
          type = lib.types.str;
          default = ".gitignore";
          # Relative to DEVENV_ROOT: reject forms that would escape it or
          # name the root itself.
          apply =
            p:
            if p == "" || lib.hasPrefix "/" p || lib.elem ".." (lib.splitString "/" p) then
              throw "stdlib.gitignore.path: expected a non-empty path relative to DEVENV_ROOT without '..' segments, got '${p}'"
            else
              p;
          description = "File the managed section is written to, relative to DEVENV_ROOT.";
        };
        extra = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = ''
            Extra lines appended verbatim after the generated patterns. Entries
            may be multi-line; blank lines are dropped and duplicates kept
            once. A comment (# …) or negation (!…) here is emitted as written.
          '';
        };
        languages = lib.mkOption {
          type = lib.types.attrsOf lib.types.bool;
          default = { };
          description = ''
            Opt a devenv language id out of its gitignore template:
            languages.python = false. Unset ids stay enabled.
          '';
        };
        services = lib.mkOption {
          type = lib.types.attrsOf lib.types.bool;
          default = { };
          description = ''
            Opt a devenv service id out of its gitignore template:
            services.redis = false. Unset ids stay enabled.
          '';
        };
        declarations = lib.mkOption {
          type = lib.types.listOf lib.types.anything;
          default = [ ];
          internal = true;
          description = ''
            `gitignore` declarations from enabled tools and applied presets,
            each `{ name, entries }`. Lowered by stdlib/tool.nix and
            stdlib/devenv.nix; merge order does not matter (sorted by name).
          '';
        };
      };
    };

  module =
    {
      config,
      lib,
      options,
      ...
    }:
    let
      cfg = config.stdlib.gitignore;
      blockLines = entries {
        inherit config options;
        inherit (cfg)
          declarations
          extra
          languages
          services
          ;
      };
      blockText = renderBlock { lines = blockLines; };
      blockFile = builtins.toFile "devenv-stdlib-gitignore" blockText;
      preCommitDeclarations = lib.filter (d: (d.name or "") == "git-hooks") cfg.declarations;
      preCommitArgs = lib.concatMapStrings (
        d:
        lib.concatMapStrings (
          entry:
          let
            copyMode = (config.files.${entry} or { }).copyMode or "symlink";
          in
          if copyMode == "copy" then
            " --pre-commit-copy ${lib.escapeShellArg entry}"
          else
            " --pre-commit-config ${lib.escapeShellArg entry}"
        ) d.entries
      ) preCommitDeclarations;
      writer = ''
        set -euo pipefail
        exec bash ${./private/gitignore-block.sh} \
          --root "''${DEVENV_ROOT}" \
          --path ${lib.escapeShellArg cfg.path} \
          --block ${blockFile}${preCommitArgs} "$@"
      '';
      taskId = "stdlib:update-gitignore";
      hasTasks = options ? tasks;
      hasScripts = options ? scripts;
      hasEnterShell = options ? enterShell;
      autoSync = cfg.enable && ((config.linters.lychee.enable or false) || preCommitDeclarations != [ ]);
    in
    {
      # mkIf alone still registers `tasks` / `scripts` definitions when the
      # condition is false (see stdlib/nix-unit.nix), hence the optionals.
      config = lib.mkMerge (
        [
          (lib.mkIf cfg.enable {
            stdlib.generated = [
              {
                inherit (cfg) path;
                task = taskId;
                script = "sync-gitignore";
                source = blockFile;
                mode = "block";
              }
            ];
          })
        ]
        ++ lib.optionals hasScripts [
          (lib.mkIf cfg.enable {
            scripts.sync-gitignore.exec = writer;
          })
        ]
        ++ lib.optionals hasTasks [
          (lib.mkIf cfg.enable {
            tasks.${taskId}.exec = writer;
          })
        ]
        ++ lib.optionals hasEnterShell [
          (lib.mkIf autoSync {
            enterShell = lib.mkBefore ''
              if [ "''${DEVENV_STDLIB_DRY_RUN:-0}" != 1 ]; then
                if _stdlib_gitignore_output=$(bash -c ${lib.escapeShellArg writer}); then
                  case "$_stdlib_gitignore_output" in
                    "up to date:"*) ;;
                    *) printf '%s\n' "$_stdlib_gitignore_output" ;;
                  esac
                else
                  printf '%s\n' "$_stdlib_gitignore_output" ${lib.escapeShellArg "Could not update ${cfg.path}; run: devenv tasks run ${taskId}"} >&2
                fi
                unset _stdlib_gitignore_output
              fi
            '';
          })
        ]
      );
    };
in
{
  inherit
    beginMarker
    endMarker
    catalog
    defaults
    entries
    renderBlock
    templateLines
    optionsModule
    module
    ;
}
