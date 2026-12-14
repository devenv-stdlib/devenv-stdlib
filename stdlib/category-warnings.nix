# Unused-category warnings for language and service category trees.
#
# When a category's toolchain is available (languages.<id>.enable /
# services.<id>.enable or categories.policies override) but nothing uses it —
# no enabled tool under that category prefix and no applied preset under the
# matching attrpath — emit a user-facing warning string. A language enabled
# only by another language's devenv module does not count as available here
# (stdlib/private/language-availability.nix).
#
# Checked paths:
# - lang.<id>          ↔ presets <id>.*
# - lang.<id>.linters  ↔ presets <id>.lint.*
# - services.<id>      ↔ presets services.<id>.*
#
# Any-of language groups (categoryPolicy.anyOfLanguageGroups, today
# javascript+typescript) share usage: an applied javascript.lint.prettier
# (javascript-or-typescript) counts for lang.typescript.linters too — e.g. the
# docs site enables TypeScript only and is formatted by shared Prettier.
#
# Opt out with stdlib.categories.warnings.enable = false;
# stdlib.categories.warnings.strict = true fails evaluation instead.
# Tools the loader discovered count as usage while enabled; the optional
# stdlib.categories.warnings.toolIndex ([ { name, category, enable } ]) adds
# more. Overlay-only paths are never checked.
#
# Unrelated-participation warnings come from stdlib/category-unrelated.nix and
# share enable; stdlib.categories.warnings.unrelatedParticipation.enable = false
# turns only them off. They stay warnings under strict.
#
# `categoryPolicy` is the loader's policy lib (overlay and discovered ids).
{
  lib,
  categoryPolicy ? import ./category-policy.nix { inherit lib; },
}:
let
  inherit (categoryPolicy) supported;
  report = import ./report.nix { inherit lib; };

  inherit (import ./private/category-prefix.nix { inherit lib; }) pathHasPrefix categoryHasPrefix;
  inherit (import ./category-unrelated.nix { inherit lib categoryPolicy; }) unrelatedWarnings;
  availability = import ./private/language-availability.nix { inherit lib; };

  enabledToolsUnder =
    tools: prefix:
    lib.filter (t: (t.enable or false) && categoryHasPrefix prefix (t.category or "")) tools;

  appliedPresetsUnder =
    leaves: prefix:
    lib.filter (leaf: (leaf.result.applied or false) && pathHasPrefix prefix leaf.path) leaves;

  # Sibling languages from any-of policies (javascript ↔ typescript).
  siblingsOf =
    lang:
    lib.concatLists (
      map (
        group: if lib.elem lang group then lib.filter (l: l != lang) group else [ ]
      ) categoryPolicy.anyOfLanguageGroups
    );

  # One line: a warning string is a line in the module warnings list.
  mkWarning =
    path:
    "category ${path}: available but unused (no enabled tool or applied preset under this category)";

  checks =
    let
      langChecks = lib.concatMap (
        lang:
        let
          siblings = siblingsOf lang;
        in
        [
          {
            path = "lang.${lang}";
            available = categoryPolicy.languageAvailable lang;
            toolPrefixes = [ "lang.${lang}" ] ++ map (s: "lang.${s}") siblings;
            presetPrefixes = [ [ lang ] ] ++ map (s: [ s ]) siblings;
          }
          {
            path = "lang.${lang}.linters";
            available = categoryPolicy.languageAvailable lang;
            toolPrefixes = [ "lang.${lang}.linters" ] ++ map (s: "lang.${s}.linters") siblings;
            presetPrefixes = [
              [
                lang
                "lint"
              ]
            ]
            ++ map (s: [
              s
              "lint"
            ]) siblings;
          }
        ]
      ) supported.languages;
      serviceChecks = map (svc: {
        path = "services.${svc}";
        available = categoryPolicy.serviceAvailable svc;
        toolPrefixes = [ "services.${svc}" ];
        presetPrefixes = [
          [
            "services"
            svc
          ]
        ];
      }) supported.services;
    in
    langChecks ++ serviceChecks;

  categoryUsed =
    tools: leaves: c:
    lib.any (prefix: enabledToolsUnder tools prefix != [ ]) c.toolPrefixes
    || lib.any (prefix: appliedPresetsUnder leaves prefix != [ ]) c.presetPrefixes;

  unusedPaths =
    {
      config,
      tools ? [ ],
      presets ? { },
      leaves ? null,
      options ? null,
    }:
    let
      presetLeaves = if leaves != null then leaves else report.flattenPresetLeaves presets;
      # Intent only: a language enabled solely by another language's module is
      # not something the project asked for.
      availabilityConfig = availability.intendedLanguages options config;
      active = lib.filter (c: c.available availabilityConfig) checks;
      unused = lib.filter (c: !(categoryUsed tools presetLeaves c)) active;
    in
    map (c: c.path) unused;

  unusedWarnings = args: map mkWarning (unusedPaths args);

  # toolIndex plus the loader's discovered tool specs (enable read from config).
  usageTools =
    config: toolSpecs:
    config.stdlib.categories.warnings.toolIndex
    ++ map (spec: {
      inherit (spec) name category;
      enable = config.tools.${spec.name}.enable or false;
    }) toolSpecs;

  optionsModule =
    { lib, ... }:
    {
      options.stdlib.categories.warnings = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = ''
            When true, warn about language/service categories that are
            available (languages.* / services.* / categories.policies) but have
            no enabled tool and no applied preset underneath. Shared any-of
            groups (javascript-or-typescript) count sibling lint/tool usage.
            A language enabled only by another language's devenv module does
            not count as available. Also gates unrelated-participation
            warnings.
          '';
        };
        strict = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = ''
            Fail evaluation for each available but unused category instead of
            warning. Has no effect while enable is false.
          '';
        };
        unrelatedParticipation.enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = ''
            Warn when an enabled tool or applied preset names a policy in
            categoryPolicy but its category / attrpath lies outside that
            policy's paths. Opt out per policy with
            stdlib.categories.policies.<id>.unrelatedParticipation.warn.
          '';
        };
        toolIndex = lib.mkOption {
          type = lib.types.listOf (
            lib.types.submodule {
              options = {
                name = lib.mkOption { type = lib.types.str; };
                category = lib.mkOption { type = lib.types.str; };
                enable = lib.mkOption {
                  type = lib.types.bool;
                  default = false;
                };
              };
            }
          );
          default = [ ];
          description = ''
            Extra tool inventory used when deciding if a category is in use.
            Each entry is { name, category, enable }. Tools the loader
            discovered already count while enabled.
          '';
        };
      };
    };

  # The loader passes its discovered tool specs and preset declarations.
  moduleFor =
    {
      toolSpecs ? [ ],
      presetDecls ? [ ],
    }:
    { config, options, ... }:
    let
      cfg = config.stdlib.categories.warnings;
      unused = unusedWarnings {
        inherit config options;
        tools = usageTools config toolSpecs;
        presets = config.presets or { };
      };
    in
    {
      config = lib.mkIf cfg.enable (
        {
          # Hosts without `assertions` (warnings-only fixtures) cannot be strict.
          warnings =
            if cfg.strict && !(options ? assertions) then
              throw "stdlib.categories.warnings.strict needs a host with an `assertions` option"
            else
              lib.optionals (!cfg.strict) unused
              ++ lib.optionals cfg.unrelatedParticipation.enable (unrelatedWarnings {
                inherit config toolSpecs presetDecls;
              });
        }
        // lib.optionalAttrs (options ? assertions) {
          assertions = lib.optionals cfg.strict (
            map (message: {
              assertion = false;
              message = lib.trim message;
            }) unused
          );
        }
      );
    };

  module = moduleFor { };
in
{
  inherit
    checks
    unusedPaths
    unusedWarnings
    usageTools
    optionsModule
    moduleFor
    module
    mkWarning
    pathHasPrefix
    categoryHasPrefix
    siblingsOf
    categoryUsed
    ;
}
