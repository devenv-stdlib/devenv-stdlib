# Category-wide policies for namespaced language and service categories.
#
# Declared once per category (not copied onto every leaf). When any preset
# under `<lang>.*` or tool under `lang.<lang>.*` is used/enabled, the category
# policy's prerequisites must hold. Service categories use `services.<id>.*`
# presets / `services.<id>` tools the same way against `services.<id>.enable`.
#
# Each language id (python, rust, …) must be available via
# `languages.<id>.enable` or an explicit override
# `stdlib.categories.policies.<id>.available = true`.
#
# Service policy ids are `services.<id>` (matching the category annotation).
#
# Language/service ids come from stdlib/devenv-supported.nix. Set
# `categoryPolicy` on the matching node in categories.nix (generated there).
#
# Every policy id (pin or overlay) honors
# `stdlib.categories.policies.<id>.mode`: "auto" follows the policy's own
# predicate, "on" forces it available, "off" forces it unavailable.
#
# `categories` / `overlayPolicies` come from a load.categories overlay
# (stdlib/category-overlay.nix); the defaults are the pin. Language and
# service ids are `categories.supported`.
#
# Each policy record carries `related` = { tools; presets; }: the tool
# category prefixes and preset attrpath prefixes its own paths cover. A leaf
# that names the policy in `categoryPolicy` from outside them looks unrelated
# (stdlib/category-unrelated.nix).
{
  lib,
  categories ? import ./categories.nix { inherit lib; },
  overlayPolicies ? { },
}:
let
  inherit (categories) supported;

  # lang.python.linters → [ python lint ] (preset attrpath for a category).
  presetPathOf =
    category:
    let
      segs = lib.splitString "." category;
      withoutLang = if segs != [ ] && builtins.head segs == "lang" then builtins.tail segs else segs;
    in
    map (s: if s == "linters" then "lint" else s) withoutLang;

  policyCfg = cfg: id: (cfg.stdlib.categories.policies or { }).${id} or { };
  policyOverride = cfg: id: (policyCfg cfg id).available or false;

  # `auto` is the policy predicate; mode on/off overrides it.
  effectiveAvailable =
    id: auto: cfg:
    let
      mode = (policyCfg cfg id).mode or "auto";
    in
    if mode == "on" then
      true
    else if mode == "off" then
      false
    else
      auto cfg;

  # A policy record whose `available` honors mode. Needs `id`, `available`
  # (cfg → bool) and `message`; other fields pass through.
  mkPolicy =
    spec:
    assert lib.assertMsg (
      spec ? id && spec ? available && spec ? message
    ) "stdlib.categories.policy.mkPolicy: id, available and message are required";
    spec // { available = effectiveAvailable spec.id spec.available; };

  # Declaration for one `policies.<id>` entry of a Form B overlay. The id is
  # the attribute name. Available when `available cfg` holds (default never)
  # or stdlib.categories.policies.<id>.available = true; mode applies on top.
  mkOverlayPolicy =
    args:
    let
      unknown = lib.subtractLists [
        "message"
        "available"
      ] (builtins.attrNames args);
    in
    if unknown != [ ] then
      throw "stdlib.categories.policy.mkOverlayPolicy: unknown field(s): ${lib.concatStringsSep ", " unknown}. It takes message and available."
    else if args ? available && !(builtins.isFunction args.available) then
      throw "stdlib.categories.policy.mkOverlayPolicy: available is a function of the devenv config"
    else if args ? message && !(builtins.isString args.message) then
      throw "stdlib.categories.policy.mkOverlayPolicy: message is a string"
    else
      {
        _type = "stdlib-overlay-policy";
        message = args.message or null;
        available = args.available or (_: false);
      };

  fromOverlay =
    id: decl:
    let
      annotated = lib.filter (
        path: (categories.resolve path).categoryPolicy or null == id
      ) categories.paths;
    in
    mkPolicy {
      inherit id;
      related = {
        tools = annotated;
        presets = map presetPathOf annotated;
      };
      available = cfg: decl.available cfg || policyOverride cfg id;
      message = "category ${id}: ${
        if decl.message != null then decl.message else "${id} must be available"
      } (set stdlib.categories.policies.${id}.mode = \"on\" or stdlib.categories.policies.${id}.available = true)";
    };

  # Flexible "toolchain available somehow" for a devenv language id.
  languageAvailable = lang: (mkLanguagePolicy lang).available;

  serviceAvailable = svc: (mkServicePolicy svc).available;

  mkLanguagePolicy =
    lang:
    mkPolicy {
      id = lang;
      # Preset attrpath root: python.lint.ruff → python
      presetRoot = lang;
      # Tool category prefix: lang.python / lang.python.linters
      toolCategoryPrefix = "lang.${lang}";
      related = {
        tools = [ "lang.${lang}" ];
        presets = [ [ lang ] ];
      };
      available = cfg: ((cfg.languages.${lang} or { }).enable or false) || policyOverride cfg lang;
      message = ''
        category ${lang}: ${lang} must be available (set languages.${lang}.enable or stdlib.categories.policies.${lang}.available = true)
      '';
    };

  mkServicePolicy =
    svc:
    let
      id = "services.${svc}";
    in
    mkPolicy {
      inherit id;
      presetRoot = "services";
      toolCategoryPrefix = id;
      related = {
        tools = [ id ];
        presets = [
          [
            "services"
            svc
          ]
        ];
      };
      available = cfg: ((cfg.services.${svc} or { }).enable or false) || policyOverride cfg id;
      message = ''
        category services.${svc}: ${svc} must be available (set services.${svc}.enable or stdlib.categories.policies."services.${svc}".available = true)
      '';
    };

  # Shared JS/TS presets live under javascript.* but apply when either
  # language is available. Leaves set categoryPolicy = "javascript-or-typescript".
  # Groups feed unused-category warnings so sibling lint usage counts for both.
  anyOfLanguageGroups = [
    [
      "javascript"
      "typescript"
    ]
  ];

  mkAnyLanguagePolicy =
    langs:
    let
      id = lib.concatStringsSep "-or-" langs;
      listed = lib.concatStringsSep " / " (
        map (lang: "languages.${lang}.enable or stdlib.categories.policies.${lang}.available") langs
      );
    in
    mkPolicy {
      inherit id;
      presetRoot = builtins.head langs;
      toolCategoryPrefix = "lang.${builtins.head langs}";
      related = {
        tools = map (lang: "lang.${lang}") langs;
        presets = map lib.singleton langs;
      };
      available = cfg: lib.any (lang: languageAvailable lang cfg) langs;
      message = ''
        category ${builtins.head langs}: one of ${lib.concatStringsSep ", " langs} must be available (set ${listed} = true)
      '';
    };

  languagePolicies = lib.listToAttrs (
    map (lang: {
      name = lang;
      value = mkLanguagePolicy lang;
    }) supported.languages
  );

  servicePolicies = lib.listToAttrs (
    map (svc: {
      name = "services.${svc}";
      value = mkServicePolicy svc;
    }) supported.services
  );

  policies =
    languagePolicies
    // servicePolicies
    // {
      javascript-or-typescript = mkAnyLanguagePolicy (builtins.head anyOfLanguageGroups);
    }
    // lib.mapAttrs fromOverlay overlayPolicies;

  policyIds = lib.sort (a: b: a < b) (builtins.attrNames policies);

  forId = id: policies.${id} or null;

  forPresetPath =
    path:
    if path == [ ] then
      null
    else if builtins.head path == "services" && builtins.length path >= 2 then
      forId "services.${builtins.elemAt path 1}"
    else
      forId (builtins.head path);

  forToolCategory =
    dotted:
    let
      parts = lib.splitString "." dotted;
    in
    if builtins.length parts >= 2 && builtins.head parts == "lang" then
      forId (builtins.elemAt parts 1)
    else if builtins.length parts >= 2 && builtins.head parts == "services" then
      forId "services.${builtins.elemAt parts 1}"
    else
      null;

  # Walk a categories.nix node for an annotated categoryPolicy id.
  forCategoryNode =
    categories: dotted:
    let
      fromConvention = forToolCategory dotted;
      node = categories.resolve dotted;
      annotated = node.categoryPolicy or null;
    in
    if annotated != null then forId annotated else fromConvention;

  # Policies a tool category binds: every `categoryPolicy` annotated on its
  # tree path, outermost first; with none, the lang.<id> / services.<id>
  # convention. Pin paths carry at most one annotation (lang.<id> /
  # services.<id>), so this only adds ids for overlay nodes.
  forCategoryPath =
    dotted:
    let
      walk =
        kids: rest:
        if rest == [ ] || !(kids ? ${lib.head rest}) then
          [ ]
        else
          let
            node = kids.${lib.head rest};
          in
          lib.optional (node ? categoryPolicy) node.categoryPolicy ++ walk node.children (lib.tail rest);
      annotated = walk categories.tree (lib.splitString "." dotted);
    in
    if annotated == [ ] then
      lib.filter (policy: policy != null) [ (forToolCategory dotted) ]
    else
      map forId annotated;

  inheritedWhen = policy: if policy == null then (_: true) else policy.available;

  requiresOf =
    policy:
    if policy == null then
      [ ]
    else
      [
        {
          assertion = policy.available;
          inherit (policy) message;
        }
      ];

  # Effective when/requires for a preset declaration under a category policy.
  # Omitting `when` inherits the category available predicate. Category requires
  # are always appended so an explicit `when = _: true` still fails closed.
  # `policy` null → derive from path head; false → unbound; string → policies.<id>.
  bindPreset =
    {
      path,
      when ? null,
      requires ? [ ],
      policy ? null,
    }:
    let
      resolved =
        if policy == false then
          null
        else if builtins.isString policy then
          if forId policy == null then
            throw "categoryPolicy: unknown policy id ${builtins.toJSON policy} for preset ${lib.concatStringsSep "." path}; known ids are in stdlib.categories.policy.policyIds"
          else
            forId policy
        else if policy != null then
          throw "categoryPolicy: expected a policy id, false or null for preset ${lib.concatStringsSep "." path}, got a ${builtins.typeOf policy}"
        else
          forPresetPath path;
    in
    {
      policy = resolved;
      when = if when != null then when else inheritedWhen resolved;
      requires = requires ++ requiresOf resolved;
    };

  # Policies a tool binds. `categoryOrPolicy` may be a tool category path
  # (lang.javascript.linters) or an explicit policy id
  # (javascript-or-typescript / shell) from the tool spec's `categoryPolicy`.
  # null/false → unbound.
  # Callers (mkTool) must not pass bare organizational categories like "shell"
  # here — those collide with language policy ids after the devenv scaffold;
  # use tool.policyArgOf so only explicit categoryPolicy or dotted lang.*/services.*
  # categories bind.
  toolPolicies =
    categoryOrPolicy:
    if categoryOrPolicy == null || categoryOrPolicy == false then
      [ ]
    else if builtins.isString categoryOrPolicy && lib.hasInfix "." categoryOrPolicy then
      forCategoryPath categoryOrPolicy
    else if builtins.isString categoryOrPolicy && policies ? ${categoryOrPolicy} then
      [ (forId categoryOrPolicy) ]
    else
      [ ];

  # Module assertions for an enabled tool under its bound policies.
  toolAssertions =
    config: categoryOrPolicy:
    map (req: {
      assertion = if builtins.isFunction req.assertion then req.assertion config else req.assertion;
      inherit (req) message;
    }) (lib.concatMap requiresOf (toolPolicies categoryOrPolicy));

  # devenv option: explicit availability override per category id.
  optionsModule =
    { lib, ... }:
    {
      options.stdlib.categories.policies = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule {
            options = {
              available = lib.mkOption {
                type = lib.types.bool;
                default = false;
                description = ''
                  Treat this category's toolchain as available without
                  languages.<id>.enable (or services.<id>.enable for
                  services.* policy ids). Use when the toolchain is provided
                  outside devenv languages.* / services.*.
                '';
              };
              mode = lib.mkOption {
                type = lib.types.enum [
                  "auto"
                  "on"
                  "off"
                ];
                default = "auto";
                description = ''
                  auto: follow the policy's availability (languages.<id>.enable,
                  services.<id>.enable, an overlay policy's predicate, or
                  `available`). on: force available. off: force unavailable.
                '';
              };
              unrelatedParticipation.warn = lib.mkOption {
                type = lib.types.bool;
                default = true;
                description = ''
                  Warn when an enabled tool or applied preset names this policy
                  in `categoryPolicy` but its category / attrpath is outside the
                  policy's own paths. Set false to silence this policy only.
                '';
              };
            };
          }
        );
        default = { };
        description = ''
          Per-category policy overrides. Enabling any preset under <id>.* or
          tool under lang.<id>.* (or services.<id>.*) requires the category
          to be available (languages.<id>.enable / services.<id>.enable or
          stdlib.categories.policies.<id>.available).
        '';
      };
    };
in
{
  inherit
    policies
    policyIds
    anyOfLanguageGroups
    languageAvailable
    serviceAvailable
    effectiveAvailable
    mkPolicy
    mkOverlayPolicy
    mkLanguagePolicy
    mkServicePolicy
    mkAnyLanguagePolicy
    forId
    forPresetPath
    forToolCategory
    forCategoryNode
    inheritedWhen
    requiresOf
    bindPreset
    toolPolicies
    toolAssertions
    optionsModule
    supported
    ;
}
