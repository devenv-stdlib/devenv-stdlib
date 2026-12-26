# Form A / Form B categories overlays on lib.devenv.load (#215): CAT-02–06,
# CAT-01, CAT-24, CAT-25 and MSG-LOAD-OVERLAY. Tool fixtures sit on overlay paths, so each
# scenario loads only the tool directory its overlay defines.
{ lib, ... }:
let
  stdlib = import ../../stdlib { inherit lib; };
  overlayLib = import ../../stdlib/category-overlay.nix { inherit lib; };
  host = import ../lib/devenv-host.nix { inherit lib stdlib; };
  inherit (stdlib.categories.policy) mkOverlayPolicy effectiveAvailable;
  fixtures = ../fixtures/categories-overlay;
  toolsIn = dir: [ (fixtures + "/${dir}") ];
  pkgs = throw "overlay tests must not force pkgs";

  scopeOf = arg: overlayLib.scope arg { inherit stdlib; };
  problemOf = arg: (scopeOf arg).problem;
  collision = detail: "stdlib.assert.loader: categories overlay collision: ${detail}";

  eval =
    args: extra:
    lib.evalModules {
      modules = [
        { _module.args.pkgs = pkgs; }
        host
        { config = extra; }
        (stdlib.devenv.load args)
      ];
    };

  # Sorted policy ids whose category assertion fails ("category <id>: …").
  failingPolicies =
    args: extra:
    lib.sort (a: b: a < b) (
      map (a: lib.removePrefix "category " (lib.head (lib.splitString ":" a.message))) (
        lib.filter (a: !a.assertion && lib.hasPrefix "category " a.message)
          (eval args extra).config.assertions
      )
    );

  formB = fixtures + "/form-b.nix";
  formBTools = {
    categories = formB;
    tools = toolsIn "tools-form-b";
  };
  rlOn = {
    tools.rl-trainer.enable = true;
  };

  langB = {
    tree.lang.python.lab.categoryPolicy = "py-lab";
    policies.py-lab = mkOverlayPolicy { };
  };
in
{
  # CAT-02: Form A adds a private path; a tool on it inherits the python policy.
  testCat02FormAAddsPrivatePath = {
    expr =
      let
        args = {
          categories = {
            lang.python.spikes.lab = { };
          };
          tools = toolsIn "tools-form-a";
        };
        on = {
          tools.lab-ruff.enable = true;
        };
      in
      {
        hasTool = (eval args { }).options.tools ? lab-ruff;
        pythonOn = failingPolicies args (on // { languages.python.enable = true; });
        pythonOff = failingPolicies args on;
      };
    expected = {
      hasTool = true;
      pythonOn = [ ];
      pythonOff = [ "python" ];
    };
  };

  testCat02FormAFromPath = {
    expr = failingPolicies {
      categories = fixtures + "/form-a.nix";
      tools = toolsIn "tools-form-a";
    } { tools.lab-ruff.enable = true; };
    expected = [ "python" ];
  };

  testCat02MergedTreeKeepsPin = {
    expr =
      let
        cats = (scopeOf (fixtures + "/form-a.nix")).categories;
      in
      {
        problem = problemOf (fixtures + "/form-a.nix");
        lab = {
          inherit (cats.resolve "lang.python.spikes.lab") cardinality description;
        };
        pythonPolicy = (cats.resolve "lang.python").categoryPolicy;
        pythonChildren = builtins.attrNames (cats.resolve "lang.python").children;
        newPaths = lib.subtractLists stdlib.categories.paths cats.paths;
        keepsPin = lib.subtractLists cats.paths stdlib.categories.paths;
      };
    expected = {
      problem = null;
      lab = {
        cardinality = "bundle";
        description = "Python spike tools.";
      };
      pythonPolicy = "python";
      pythonChildren = [
        "linters"
        "spikes"
      ];
      newPaths = [
        "lang.python.spikes"
        "lang.python.spikes.lab"
      ];
      keepsPin = [ ];
    };
  };

  # CAT-03: an overlay path that ends at, or sets fields on, a pin node.
  testCat03RedefinePinPath = {
    expr = {
      emptyPinNode = problemOf { lang.python = { }; };
      emptyPinChild = problemOf { lang.python.linters = { }; };
      cardinality = problemOf { harness.cardinality = "any-of"; };
      fieldBesideChild = problemOf {
        lang.python = {
          description = "mine";
          spikes = { };
        };
      };
      formBTree = problemOf { tree.terminal = { }; };
    };
    expected = {
      emptyPinNode = collision "path lang.python is a pin category; an overlay may only add child paths under it";
      emptyPinChild = collision "path lang.python.linters is a pin category; an overlay may only add child paths under it";
      cardinality = collision "path harness is a pin category; an overlay may only add child paths under it";
      fieldBesideChild = collision "path lang.python is a pin category; an overlay may only add child paths under it";
      formBTree = collision "path terminal is a pin category; an overlay may only add child paths under it";
    };
  };

  testCat03LoadThrowsOverlayCollision = {
    expr = builtins.length (stdlib.devenv.load { categories.lang.python = { }; }).imports;
    expectedError.type = "ThrownError";
    expectedError.msg = "categories overlay collision: path lang[.]python is a pin category";
  };

  # CAT-04: an overlay-local policy follows mode, its own predicate and the
  # available override. Nothing is available by default.
  testCat04FormBPolicyRespectsMode = {
    expr = {
      auto = failingPolicies formBTools rlOn;
      autoPredicate = failingPolicies formBTools (rlOn // { env.RL_LAB = "1"; });
      on = failingPolicies formBTools (rlOn // { stdlib.categories.policies.rl-training.mode = "on"; });
      off = failingPolicies formBTools (
        rlOn
        // {
          env.RL_LAB = "1";
          stdlib.categories.policies.rl-training.mode = "off";
        }
      );
      availableOverride = failingPolicies formBTools (
        rlOn // { stdlib.categories.policies.rl-training.available = true; }
      );
      notEnabled = failingPolicies formBTools { };
    };
    expected = {
      auto = [ "rl-training" ];
      autoPredicate = [ ];
      on = [ ];
      off = [ "rl-training" ];
      availableOverride = [ ];
      notEnabled = [ ];
    };
  };

  testCat04OverlayPolicyMessage = {
    expr = map (a: a.message) (
      lib.filter (a: !a.assertion && lib.hasPrefix "category " a.message)
        (eval formBTools rlOn).config.assertions
    );
    expected = [
      "category rl-training: RL training env required (set stdlib.categories.policies.rl-training.mode = \"on\" or stdlib.categories.policies.rl-training.available = true)"
    ];
  };

  # CAT-05: an overlay policy id that the pin already defines.
  testCat05PolicyIdClash = {
    expr = {
      language = problemOf { policies.python = mkOverlayPolicy { }; };
      service = problemOf { policies."services.postgres" = mkOverlayPolicy { }; };
      anyOf = problemOf { policies.javascript-or-typescript = mkOverlayPolicy { }; };
    };
    expected = {
      language = collision "policy id python is a pin policy";
      service = collision "policy id services.postgres is a pin policy";
      anyOf = collision "policy id javascript-or-typescript is a pin policy";
    };
  };

  # CAT-06: an overlay policy nested under lang.<id>. Leaves need both the
  # language and the overlay policy.
  testCat06FormBNestUnderLang = {
    expr =
      let
        args = {
          categories = langB;
          tools = toolsIn "tools-lang-b";
        };
        on = {
          tools.py-lab-tool.enable = true;
        };
      in
      {
        problem = problemOf langB;
        neither = failingPolicies args on;
        pythonOnly = failingPolicies args (on // { languages.python.enable = true; });
        both = failingPolicies args (
          on
          // {
            languages.python.enable = true;
            stdlib.categories.policies.py-lab.mode = "on";
          }
        );
      };
    expected = {
      problem = null;
      neither = [
        "py-lab"
        "python"
      ];
      pythonOnly = [ "py-lab" ];
      both = [ ];
    };
  };

  # CAT-25: Form A paths and Form B policies in one overlay.
  testCat25FormAAndBCompose = {
    expr =
      let
        args = {
          categories = formB;
          tools = toolsIn "tools-form-a" ++ toolsIn "tools-form-b";
        };
        on = {
          tools.lab-ruff.enable = true;
          tools.rl-trainer.enable = true;
        };
      in
      {
        problem = problemOf formB;
        none = failingPolicies args on;
        all = failingPolicies args (
          on
          // {
            languages.python.enable = true;
            env.RL_LAB = "1";
          }
        );
      };
    expected = {
      problem = null;
      none = [
        "python"
        "rl-training"
      ];
      all = [ ];
    };
  };

  # A bare overlay category binds its node's policy; a leaf's own
  # categoryPolicy = false still opts out.
  testOverlayBindingRules = {
    expr = {
      bare = failingPolicies {
        categories = {
          tree.rnd.categoryPolicy = "rnd-gate";
          policies.rnd-gate = mkOverlayPolicy { };
        };
        tools = toolsIn "tools-bare";
      } { tools.rnd-tool.enable = true; };
      leafOptOut = failingPolicies {
        categories = formB;
        tools = toolsIn "tools-unbound";
      } { tools.rl-free.enable = true; };
    };
    expected = {
      bare = [ "rnd-gate" ];
      leafOptOut = [ ];
    };
  };

  testOverlayLoadErrors = {
    expr =
      let
        says = needle: arg: lib.hasInfix needle (problemOf arg);
      in
      {
        unknownPolicy = says "rnd.lab names categoryPolicy rl-unknown" {
          tree.rnd.lab.categoryPolicy = "rl-unknown";
        };
        notConstructed = says "policies.rl must come from stdlib.categories.policy.mkOverlayPolicy" {
          policies.rl = {
            message = "x";
          };
        };
        dottedId = says "policy id my.lab must not contain a dot" {
          policies."my.lab" = mkOverlayPolicy { };
        };
        badCardinality = says "rnd: bad cardinality one" { rnd.cardinality = "one"; };
        notANode = says "rnd.lab must be a category node" { rnd.lab = "x"; };
        notAnOverlay = says "categories is a path or an attrset" "./overlay.nix";
        treeNotAttrs = says "tree must be an attrset, got a string" { tree = "x"; };
        policiesNotAttrs = says "policies must be an attrset, got a list" { policies = [ ]; };
        cardinalityNotString = says "rnd: bad cardinality a set" { rnd.cardinality = { }; };
        policyNotString = says "rnd names categoryPolicy a set" { rnd.categoryPolicy = { }; };
        descriptionNotString = says "rnd: description must be a string, got a int" {
          rnd.description = 1;
        };
        policyOnPin = problemOf { rnd.lab.categoryPolicy = "python"; };
        policiesOnly = problemOf { policies.rl = mkOverlayPolicy { }; };
        noOverlay = problemOf null;
      };
    expected = {
      unknownPolicy = true;
      notConstructed = true;
      dottedId = true;
      badCardinality = true;
      notANode = true;
      notAnOverlay = true;
      treeNotAttrs = true;
      policiesNotAttrs = true;
      cardinalityNotString = true;
      policyNotString = true;
      descriptionNotString = true;
      policyOnPin = null;
      policiesOnly = null;
      noOverlay = null;
    };
  };

  testOverlayScopeWithoutOverlayIsThePin = {
    expr =
      let
        scope = scopeOf null;
      in
      {
        paths = scope.categories.paths == stdlib.categories.paths;
        policyIds = scope.categoryPolicy.policyIds == stdlib.categories.policy.policyIds;
        withOverlayIds = lib.subtractLists stdlib.categories.policy.policyIds (scopeOf formB)
        .categoryPolicy.policyIds;
      };
    expected = {
      paths = true;
      policyIds = true;
      withOverlayIds = [ "rl-training" ];
    };
  };

  # mode applies to pin policies too.
  testPolicyModeOnPin = {
    expr =
      let
        inherit (stdlib.categories.policy) languageAvailable policies;
        cfg = mode: enable: {
          languages.python.enable = enable;
          stdlib.categories.policies.python.mode = mode;
        };
      in
      {
        autoOn = languageAvailable "python" (cfg "auto" true);
        offWhileEnabled = languageAvailable "python" (cfg "off" true);
        onWhileDisabled = languageAvailable "python" (cfg "on" false);
        policyOff = policies.python.available (cfg "off" true);
        anyOfFollowsMembers = policies.javascript-or-typescript.available {
          stdlib.categories.policies.typescript.mode = "on";
        };
        effective =
          map (mode: effectiveAvailable "x" (_: true) { stdlib.categories.policies.x.mode = mode; })
            [
              "auto"
              "on"
              "off"
            ];
      };
    expected = {
      autoOn = true;
      offWhileEnabled = false;
      onWhileDisabled = true;
      policyOff = false;
      anyOfFollowsMembers = true;
      effective = [
        true
        true
        false
      ];
    };
  };

  testPolicyModeRejectsUnknownValue = {
    expr =
      (builtins.tryEval
        (eval { } { stdlib.categories.policies.python.mode = "maybe"; })
        .config.stdlib.categories.policies.python.mode
      ).success;
    expected = false;
  };

  testMkOverlayPolicyRejectsBadFields = {
    expr = map (args: (builtins.tryEval (mkOverlayPolicy args)).success) [
      { label = "x"; }
      { available = true; }
      { message = 1; }
    ];
    expected = [
      false
      false
      false
    ];
  };

  # A preset may name an overlay policy id; without `when` it follows it.
  testOverlayPolicyOnPreset = {
    expr =
      let
        applied =
          extra:
          (eval {
            categories = formB;
            presets = [ (fixtures + "/presets") ];
          } ({ presets.rnd.trainer.enable = true; } // extra)).config.presets.rnd.trainer.result.applied;
      in
      {
        unavailable = applied { };
        predicate = applied { env.RL_LAB = "1"; };
        modeOn = applied { stdlib.categories.policies.rl-training.mode = "on"; };
      };
    expected = {
      unavailable = false;
      predicate = true;
      modeOn = true;
    };
  };

  # An overlay passed as a function (not a path) receives lib and stdlib.
  testOverlayAsFunction = {
    expr =
      let
        scope = scopeOf (
          { lib, stdlib }:
          {
            tree.rnd.lab.description = lib.toUpper "lab";
            policies.rl = stdlib.categories.policy.mkOverlayPolicy { };
          }
        );
      in
      {
        inherit (scope) problem;
        inherit (scope.categories.resolve "rnd.lab") description;
        hasPolicy = builtins.elem "rl" scope.categoryPolicy.policyIds;
      };
    expected = {
      problem = null;
      description = "LAB";
      hasPolicy = true;
    };
  };

  testPolicyModeOnService = {
    expr =
      let
        inherit (stdlib.categories.policy) serviceAvailable policies;
        cfg = mode: enable: {
          services.postgres.enable = enable;
          stdlib.categories.policies."services.postgres".mode = mode;
        };
      in
      {
        offWhileEnabled = serviceAvailable "postgres" (cfg "off" true);
        onWhileDisabled = policies."services.postgres".available (cfg "on" false);
      };
    expected = {
      offWhileEnabled = false;
      onWhileDisabled = true;
    };
  };

  # CAT-01: nested categories replace the flat legacy API.
  testCat01NestedSurface = {
    expr =
      let
        inherit ((eval { } { })) options;
      in
      {
        python = lib.elem "python" (builtins.attrNames stdlib.categories.tree.lang.children);
        linters = lib.elem "linters" (
          builtins.attrNames (stdlib.categories.resolve "lang.python").children
        );
        flatLib = lib.filter (n: stdlib ? ${n}) [
          "categoryPolicy"
          "categoryWarnings"
          "category-policy"
        ];
        nestedOptions = options.stdlib ? categories;
        flatOptions = lib.filter (n: options ? ${n}) [
          "categoryPolicy"
          "categoryWarnings"
        ];
      };
    expected = {
      python = true;
      linters = true;
      flatLib = [ ];
      nestedOptions = true;
      flatOptions = [ ];
    };
  };

  # CAT-24: cardinality and warning walk helpers are not public exports.
  testCat24PrivateHelpersAbsent = {
    expr =
      let
        private = [
          "cardinalityViolation"
          "unusedPaths"
          "unusedWarnings"
          "toolPolicies"
        ];
        surfaces = [
          stdlib
          stdlib.categories
          stdlib.categories.policy
          stdlib.categories.warnings
        ];
      in
      lib.unique (lib.concatMap (surface: lib.filter (n: surface ? ${n}) private) surfaces);
    expected = [ ];
  };
}
