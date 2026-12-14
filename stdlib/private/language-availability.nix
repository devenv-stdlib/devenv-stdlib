# Language availability for intent decisions.
#
# A devenv language module can enable another language as an implementation
# detail (v2.4.0: Rust, Ruby and Crystal enable C; Clojure and Scala enable
# Java; Gleam enables Erlang). For decisions about what the project intends to
# use -- unused-category warnings, the report's unused list and the managed
# .gitignore templates -- such an enable does not count: the definition comes
# from another language's module, not from the project.
#
# A definition is implied only when every winning definition comes from a
# language module: its file is in the same directory as the option's
# declaration, is not a declaration file, and its base name is <M>.nix for a
# different attribute M of options.languages. An explicit project definition
# (plain or lib.mkDefault), a CLI override, an unknown file or a missing
# internal attribute keeps the enable: missing data never disables a language
# silently.
{ lib }:
let
  # Guarded access: definitionsWithLocations and declarations are nixpkgs
  # module-system internals, not a stable contract.
  optionOf = options: lang: (options.languages or { }).${lang}.enable or { };

  isImpliedFile =
    options: lang: declarations: file:
    builtins.isString file
    && lib.any (
      declaration: builtins.isString declaration && dirOf file == dirOf declaration && file != declaration
    ) declarations
    && lib.any (other: other != lang && baseNameOf file == "${other}.nix") (
      builtins.attrNames (options.languages or { })
    );

  impliedOnly =
    options: lang:
    let
      option = optionOf options lang;
      definitions = option.definitionsWithLocations or [ ];
      declarations = option.declarations or [ ];
    in
    definitions != [ ]
    && declarations != [ ]
    && lib.all (
      definition: isImpliedFile options lang declarations (definition.file or null)
    ) definitions;
in
{
  # `config` with languages enabled only by another language's module turned
  # off. `options` is the evaluated option tree; pass null when only a plain
  # config attrset exists (pure fixtures), which keeps today's behavior.
  intendedLanguages =
    options: config:
    if options == null then
      config
    else
      config
      // {
        languages = lib.mapAttrs (
          lang: langConfig:
          langConfig
          // {
            enable = (langConfig.enable or false) && !(impliedOnly options lang);
          }
        ) (config.languages or { });
      };
}
