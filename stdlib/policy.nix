# Fail-closed obligations (decision 12). Private helpers + the devenv module
# that declares stdlib.policy.* and resolves every applicable obligation:
# met, waived, softened by a family mode or grace date, or failed (#225).
{ lib }:
let
  obligations = import ./obligations.nix { inherit lib; };

  # ISO calendar date: shape plus a real day of a real month. Zero-padded
  # dates also compare correctly as strings.
  isDate =
    value:
    let
      matched = builtins.match "([0-9]{4})-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])" value;
    in
    matched != null
    && (
      let
        year = lib.toIntBase10 (builtins.elemAt matched 0);
        month = lib.toIntBase10 (builtins.elemAt matched 1);
        day = lib.toIntBase10 (builtins.elemAt matched 2);
        leap = lib.mod year 4 == 0 && (lib.mod year 100 != 0 || lib.mod year 400 == 0);
        daysInMonth = [
          31
          (if leap then 29 else 28)
          31
          30
          31
          30
          31
          31
          30
          31
          30
          31
        ];
      in
      day <= builtins.elemAt daysInMonth (month - 1)
    );

  dateType = lib.types.addCheck lib.types.str isDate;
  modeType = lib.types.enum [
    "strict"
    "warn"
    "off"
  ];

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

  # Civil date from days since 1970-01-01 (Hinnant's civil_from_days). Nix
  # division truncates toward zero, which is what the algorithm expects.
  civilFromDays =
    days:
    let
      z = days + 719468;
      era = (if z >= 0 then z else z - 146096) / 146097;
      doe = z - era * 146097;
      yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
      y = yoe + era * 400;
      doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
      mp = (5 * doy + 2) / 153;
      d = doy - (153 * mp + 2) / 5 + 1;
      m = if mp < 10 then mp + 3 else mp - 9;
      pad = width: n: lib.fixedWidthString width "0" (toString n);
    in
    "${pad 4 (if m <= 2 then y + 1 else y)}-${pad 2 m}-${pad 2 d}";

  # The date grace is compared against. Pinning `today` keeps checks
  # reproducible; DEVENV_STDLIB_TODAY serves scripts and must be a real date.
  # In pure evaluation builtins.getEnv returns "" and builtins.currentTime
  # does not exist, so grace is inactive and the policy stays deterministic
  # (fail closed). env/clock are arguments so tests can pin them.
  todayFrom =
    {
      env ? "",
      clock ? null,
    }:
    policy:
    if (policy.today or null) != null then
      policy.today
    else if env != "" then
      if isDate env then
        env
      else
        throw "stdlib.policy: DEVENV_STDLIB_TODAY must be an ISO date (YYYY-MM-DD), got ${env}"
    else
      clock;

  todayOf =
    policy:
    todayFrom {
      env = builtins.getEnv "DEVENV_STDLIB_TODAY";
      clock = if builtins ? currentTime then civilFromDays (builtins.currentTime / 86400) else null;
    } policy;

  # Grace holds through its last day. Without a known date it is inactive.
  graceActive =
    { now, graceUntil }:
    graceUntil != null && now != null && graceUntil >= now;

  capabilitySubmodule = lib.types.submodule {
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
      graceUntil = lib.mkOption {
        type = lib.types.nullOr dateType;
        default = null;
        description = "Last day (YYYY-MM-DD) this obligation may stay open.";
      };
    };
  };

  familySubmodule =
    caps:
    let
      clashes = lib.intersectLists caps [
        "mode"
        "strict"
      ];
    in
    if clashes != [ ] then
      throw "stdlib.policy: obligation capability name(s) collide with family options: ${lib.concatStringsSep ", " clashes}"
    else
      lib.types.submodule {
        options = {
          mode = lib.mkOption {
            type = lib.types.nullOr modeType;
            default = null;
            description = "How open obligations in this family resolve; null inherits.";
          };
          strict = lib.mkOption {
            type = lib.types.nullOr lib.types.bool;
            default = null;
            description = "Shorthand for mode when mode is null: false = warn, true = strict.";
          };
        }
        // lib.genAttrs caps (
          _cap:
          lib.mkOption {
            type = capabilitySubmodule;
            default = { };
          }
        );
      };

  globalOptions = {
    strict = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether open obligations fail; false warns instead.";
    };
    graceUntil = lib.mkOption {
      type = lib.types.nullOr dateType;
      default = null;
      description = "Global last day (YYYY-MM-DD) open obligations may stay open.";
    };
    today = lib.mkOption {
      type = lib.types.nullOr dateType;
      default = null;
      description = "Date grace is compared against; defaults to DEVENV_STDLIB_TODAY or the clock.";
    };
  };

  # The option tree: global knobs beside one subtree per obligation family.
  # A family may not take a global option's name.
  policyOptions =
    let
      reserved = builtins.attrNames globalOptions;
      clashes = lib.intersectLists (builtins.attrNames families) reserved;
    in
    if clashes != [ ] then
      throw "stdlib.policy: obligation family name(s) collide with global options: ${lib.concatStringsSep ", " clashes}"
    else
      globalOptions
      // lib.mapAttrs (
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
      graceUntil = null;
    };

  # Effective mode of a family: explicit mode, then the strict shorthand, then
  # the global strict switch.
  modeOf =
    policy: family:
    let
      fam = policy.${family} or { };
    in
    if (fam.mode or null) != null then
      fam.mode
    else if (fam.strict or null) != null then
      (if fam.strict then "strict" else "warn")
    else if policy.strict or true then
      "strict"
    else
      "warn";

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
        # Every loaded leaf that *can* provide it, for the message.
        providers = coveringLeaves args entry.id;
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
      soft ? false,
    }:
    let
      n = lib.length open;
      rows = map (
        entry:
        let
          providers = suggest entry.id;
          pad = lib.fixedWidthString 32 " " entry.id;
        in
        "  ${pad}${
            if providers == [ ] then "(no framework provider)" else lib.concatStringsSep ", " providers
          }"
      ) open;
      header =
        "devenv-stdlib: ${toString n} obligation${if n == 1 then " is" else "s are"} open"
        + lib.optionalString soft " (stdlib.policy is soft: warning, not error)"
        + ".";
    in
    lib.concatStringsSep "\n" (
      [
        header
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

  # Resolve one applicable obligation: met, then per-id grace, then the family
  # mode, then global grace before failing. `now` pins the date for tests.
  resolve =
    args: entry:
    let
      policy = args.config.stdlib.policy;
      # `now` is a resolve-only input; statusOf/coveringLeaves see the rest.
      base = removeAttrs args [ "now" ];
      status = statusOf base entry;
      idPolicy = policyOf policy entry.id;
      perIdGrace = idPolicy.graceUntil or null;
      globalGrace = policy.graceUntil or null;
      now =
        if (args.now or null) == null then
          todayOf policy
        else if isDate args.now then
          args.now
        else
          throw "stdlib.policy.resolve: now must be an ISO date (YYYY-MM-DD), got ${args.now}";
      familyMode = modeOf policy (splitId entry.id).family;
      outcome =
        if status.held then
          "met"
        else if
          graceActive {
            inherit now;
            graceUntil = perIdGrace;
          }
        then
          "grace"
        else if familyMode == "off" then
          "off"
        else if familyMode == "warn" then
          "warn"
        else if
          graceActive {
            inherit now;
            graceUntil = globalGrace;
          }
        then
          "grace"
        else
          "fail";
    in
    {
      inherit (entry) id;
      inherit (status) held by;
      mode = familyMode;
      inherit outcome;
    };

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
        inherit config;
        inherit presetDecls toolSpecs linterCatalog;
      };
      resolved = map (entry: {
        inherit entry;
        resolution = resolve args entry;
      }) (obligations.applicable config);
      withOutcome = outcome: map (r: r.entry) (lib.filter (r: r.resolution.outcome == outcome) resolved);
      fails = withOutcome "fail";
      warns = withOutcome "warn";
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
          Obligations this project must meet. Each holds when a leaf provides it,
          providedBy names coverage outside devenv, or it is waived with a reason.
          Open ones fail unless a family mode, grace date or the global strict
          switch softens them.
        '';
      };

      config.assertions = lib.optional (fails != [ ]) {
        assertion = false;
        message = openMessage {
          open = fails;
          inherit suggest;
        };
      };

      config.warnings = lib.optional (warns != [ ]) (openMessage {
        open = warns;
        inherit suggest;
        soft = true;
      });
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
    resolve
    civilFromDays
    isDate
    todayFrom
    todayOf
    graceActive
    module
    ;
}
