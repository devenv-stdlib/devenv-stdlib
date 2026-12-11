# Fail-closed obligations (decision 12). Private helpers + the devenv module
# that declares stdlib.policy.<family>.<capability>.{providedBy,waiver} and
# asserts every applicable obligation is met, providedBy, or waived.
{ lib }:
let
  obligations = import ./obligations.nix { inherit lib; };

  splitId =
    id:
    let
      parts = lib.splitString "." id;
    in
    {
      family = builtins.head parts;
      capability = lib.concatStringsSep "." (lib.tail parts);
    };

  # family → [ capability ]
  families = lib.mapAttrs (_: caps: map (e: (splitId e.id).capability) caps) (
    lib.groupBy (e: (splitId e.id).family) obligations.all
  );

  obligationSubmodule = lib.types.submodule {
    options = {
      providedBy = lib.mkOption {
        type = lib.types.listOf lib.types.nonEmptyStr;
        default = [ ];
        description = "What meets this obligation outside devenv, in words.";
      };
      waiver = lib.mkOption {
        type = lib.types.nullOr lib.types.nonEmptyStr;
        default = null;
        description = "Why this obligation does not apply here.";
      };
    };
  };

  familySubmodule =
    caps:
    lib.types.submodule {
      options = lib.genAttrs caps (
        _cap:
        lib.mkOption {
          type = obligationSubmodule;
          default = { };
        }
      );
    };

  policyOptions = lib.mapAttrs (
    _family: caps:
    lib.mkOption {
      type = familySubmodule caps;
      default = { };
    }
  ) families;

  # Read stdlib.policy.<family>.<capability> for one id.
  policyOf =
    cfg: id:
    let
      inherit (splitId id) family capability;
    in
    (cfg.${family} or { }).${capability} or {
      providedBy = [ ];
      waiver = null;
    };

  # Leaf labels that currently cover an id: applied presets, enabled tools,
  # enabled catalog linters.
  coveringLeaves =
    {
      config,
      presetDecls,
      toolSpecs,
      linterCatalog,
    }:
    id:
    let
      presetHits = lib.filter (
        decl:
        lib.elem id (decl.provides or [ ])
        && lib.attrByPath (
          decl.path
          ++ [
            "result"
            "applied"
          ]
        ) false (config.presets or { })
      ) presetDecls;
      toolHits = lib.filter (
        spec:
        lib.elem id (spec.provides or [ ]) && ((config.tools or { }).${spec.name} or { }).enable or false
      ) toolSpecs;
      linterHits = lib.filter (
        name:
        lib.elem id (linterCatalog.${name}.provides or [ ]) && (config.linters.${name}.enable or false)
      ) (builtins.attrNames linterCatalog);
    in
    map (d: "presets.${d.name}") presetHits
    ++ map (s: "tools.${s.name}") toolHits
    ++ map (n: "linters.${n}") linterHits;

  statusOf =
    args: entry:
    let
      policy = policyOf args.config.stdlib.policy entry.id;
      leaves = coveringLeaves args entry.id;
      evidence = leaves ++ policy.providedBy;
    in
    if evidence != [ ] then
      {
        held = true;
        by = lib.concatStringsSep ", " evidence;
      }
    else if policy.waiver != null then
      {
        held = true;
        by = "waived: ${policy.waiver}";
      }
    else
      {
        held = false;
        by = "";
        providers = coveringLeaves (
          args
          // {
            # List every loaded leaf that *can* provide it, for the message.
          }
        ) entry.id;
      };

  # Providers to suggest in the failure message: all loaded leaves that list
  # the id, whether or not they are on.
  suggestProviders =
    {
      presetDecls,
      toolSpecs,
      linterCatalog,
    }:
    id:
    let
      presets = map (d: "presets.${d.name}") (
        lib.filter (d: lib.elem id (d.provides or [ ])) presetDecls
      );
      tools = map (s: "tools.${s.name}") (lib.filter (s: lib.elem id (s.provides or [ ])) toolSpecs);
      linters = map (n: "linters.${n}") (
        lib.filter (n: lib.elem id (linterCatalog.${n}.provides or [ ])) (builtins.attrNames linterCatalog)
      );
    in
    presets ++ tools ++ linters;

  openMessage =
    {
      open,
      suggest,
    }:
    let
      n = lib.length open;
      rows = map (
        entry:
        let
          providers = suggest entry.id;
          # Align ids in a 32-column field. fixedWidthString asserts on a
          # longer string, and consumer extra ids have no length limit, so a
          # long id keeps one space instead of failing the message.
          idLen = builtins.stringLength entry.id;
          pad = if idLen < 32 then lib.fixedWidthString 32 " " entry.id else entry.id + " ";
        in
        "  ${pad}${
            if providers == [ ] then "(no framework provider)" else lib.concatStringsSep ", " providers
          }"
      ) open;
    in
    lib.concatStringsSep "\n" (
      [
        "devenv-stdlib: ${toString n} obligation${if n == 1 then " is" else "s are"} open."
        "Enable a provider for each from a preset of your own, or waive it."
        ""
      ]
      ++ rows
      ++ [
        ""
        "Covered outside devenv:  stdlib.policy.<family>.<capability>.providedBy = [ \"<what and where>\" ];"
        "Does not apply here:     stdlib.policy.<family>.<capability>.waiver = \"<reason>\";"
      ]
    );

  # Devenv module. presetDecls / toolSpecs are the loaded catalog (+ caller).
  module =
    {
      presetDecls,
      toolSpecs,
      linterCatalog,
    }:
    {
      config,
      lib,
      ...
    }:
    let
      args = {
        inherit
          config
          presetDecls
          toolSpecs
          linterCatalog
          ;
      };
      applicable = obligations.applicable config;
      statuses = map (entry: {
        inherit entry;
        status = statusOf args entry;
      }) applicable;
      open = map (s: s.entry) (lib.filter (s: !s.status.held) statuses);
      suggest = suggestProviders {
        inherit presetDecls toolSpecs linterCatalog;
      };
    in
    {
      options.stdlib.policy = lib.mkOption {
        type = lib.types.submodule {
          options = policyOptions;
        };
        default = { };
        description = ''
          Obligations this project must meet. Each holds when an applied preset,
          enabled tool, or enabled catalog linter provides it, when providedBy
          names coverage outside devenv, or when waived with a reason.
        '';
      };

      config.assertions = lib.optional (open != [ ]) {
        assertion = false;
        message = openMessage { inherit open suggest; };
      };
    };
in
{
  inherit
    families
    policyOf
    coveringLeaves
    statusOf
    suggestProviders
    openMessage
    module
    ;
}
