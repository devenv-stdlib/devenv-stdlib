# Skill declarations: schema, source/namespace normalization, catalog shapes,
# refs, lock checks, and the install/update task shell.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  skillsLib = import ../../../stdlib/skills.nix { inherit lib; };
  shapes = ../../fixtures/skill-shapes;
  read = dir: skillsLib.specs (stdlib.discover [ (shapes + "/${dir}") ]);
  readFile = file: skillsLib.specs [ (shapes + "/${file}") ];
  spec =
    name: source: path: extra:
    skillsLib.meta (
      {
        inherit name source path;
      }
      // extra
    );
  specs = [
    (spec "alpha" "acme/skills" "skills/alpha" { defaultEnable = true; })
    (spec "beta" "acme/skills" "skills/beta" { })
    (spec "gamma" "other/tools" "gamma" { namespace = "Custom NS"; })
  ];
  throws = expr: !(builtins.tryEval (builtins.deepSeq expr true)).success;
  lines = prefix: text: lib.filter (line: lib.hasPrefix prefix line) (lib.splitString "\n" text);
  goodLock = {
    version = 1;
    sources = {
      "acme/skills" = {
        url = "https://github.com/acme/skills";
        rev = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
        narHash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
      };
      "other/tools" = {
        url = "https://github.com/other/tools";
        rev = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb";
        narHash = "sha256-BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB=";
      };
    };
    skills = {
      alpha = {
        source = "acme/skills";
        path = "skills/alpha";
        namespace = "acme";
        hash = "aaa";
      };
      beta = {
        source = "acme/skills";
        path = "skills/beta";
        namespace = "acme";
        hash = "bbb";
      };
      gamma = {
        source = "other/tools";
        path = "gamma";
        namespace = "custom-ns";
        hash = "ccc";
      };
    };
  };
in
{
  testSkillDeclarationFields = {
    expr = skillsLib.declarationFields;
    expected = [
      "name"
      "source"
      "path"
      "namespace"
      "description"
      "defaultEnable"
    ];
  };

  testSkillMetaDefaults = {
    expr =
      let
        checked = spec "demo" "acme/skills" "skills/demo" { };
      in
      {
        inherit (checked)
          name
          namespace
          source
          id
          url
          path
          ;
        inherit (checked)
          installPath
          relativePath
          defaultEnable
          description
          ;
      };
    expected = {
      name = "demo";
      namespace = "acme";
      source = "acme/skills";
      id = "acme/demo";
      url = "https://github.com/acme/skills";
      path = "skills/demo";
      installPath = [
        "acme"
        "demo"
      ];
      relativePath = "acme/demo";
      defaultEnable = false;
      description = null;
    };
  };

  testSkillMetaFromUrlSource = {
    expr =
      let
        checked = spec "demo" "https://gitlab.com/group/repo.git" "." { };
      in
      {
        inherit (checked)
          source
          url
          namespace
          owner
          repo
          path
          ;
      };
    expected = {
      source = "https://gitlab.com/group/repo.git";
      url = "https://gitlab.com/group/repo.git";
      namespace = "group";
      owner = "group";
      repo = "repo";
      path = ".";
    };
  };

  testSkillMetaExplicitNamespace = {
    expr = (spec "demo" "acme/skills" "x" { namespace = "Custom NS"; }).namespace;
    expected = "custom-ns";
  };

  testSkillPathNormalization = {
    expr = {
      rootDot = (spec "demo" "acme/skills" "." { }).path;
      trailingSlash = (spec "demo" "acme/skills" "a/b/" { }).path;
      absolute = throws (spec "demo" "acme/skills" "/" { });
      parent = throws (spec "demo" "acme/skills" "a/../b" { });
      backslash = throws (spec "demo" "acme/skills" "a\\b" { });
    };
    expected = {
      rootDot = ".";
      trailingSlash = "a/b";
      absolute = true;
      parent = true;
      backslash = true;
    };
  };

  testSkillMetaScpSource = {
    expr =
      let
        checked = spec "demo" "git@github.com:acme/skills.git" "x" { };
      in
      {
        inherit (checked)
          source
          url
          namespace
          owner
          repo
          ;
      };
    expected = {
      source = "git@github.com:acme/skills.git";
      url = "git@github.com:acme/skills.git";
      namespace = "acme";
      owner = "acme";
      repo = "skills";
    };
  };

  # No skills: no fetch/install lines, and update still prunes to the empty set.
  testSkillScriptsEmpty = {
    expr =
      let
        install = skillsLib.installScript { skills = [ ]; };
        update = skillsLib.updateScript { skills = [ ]; };
      in
      {
        installs = lines "install_skill " install;
        fetches = lines "fetch " install;
        updates = lines "update_source " update;
        prunes = lib.any (line: lib.hasInfix "--argjson skills '[]'" line) (lib.splitString "\n" update);
      };
    expected = {
      installs = [ ];
      fetches = [ ];
      updates = [ ];
      prunes = true;
    };
  };

  testSkillMetaRejects = {
    expr = {
      missingName = throws (
        skillsLib.meta {
          source = "acme/skills";
          path = "x";
        }
      );
      missingSource = throws (
        skillsLib.meta {
          name = "demo";
          path = "x";
        }
      );
      missingPath = throws (
        skillsLib.meta {
          name = "demo";
          source = "acme/skills";
        }
      );
      slashInName = throws (spec "a/b" "acme/skills" "x" { });
      reservedName = throws (spec "root" "acme/skills" "x" { });
      emptySource = throws (spec "demo" "" "x" { });
      absolutePath = throws (spec "demo" "acme/skills" "/x" { });
      parentPath = throws (spec "demo" "acme/skills" "a/../b" { });
      badDefaultEnable = throws (spec "demo" "acme/skills" "x" { defaultEnable = "yes"; });
      badDescription = throws (spec "demo" "acme/skills" "x" { description = 1; });
      badSource = throws (spec "demo" "acme" "x" { });
    };
    expected = {
      missingName = true;
      missingSource = true;
      missingPath = true;
      slashInName = true;
      reservedName = true;
      emptySource = true;
      absolutePath = true;
      parentPath = true;
      badDefaultEnable = true;
      badDescription = true;
      badSource = true;
    };
  };

  testSkillSpecsShapes = {
    expr =
      let
        discovered = read "single" ++ read "list" ++ read "function";
      in
      map (d: d.spec.name) discovered;
    expected = [
      "single"
      "list-a"
      "list-b"
      "fn-one"
    ];
  };

  testSkillSpecsRejects = {
    expr = {
      notADeclaration = throws (readFile "not-a-declaration.nix");
      module = throws (readFile "module.nix");
      unknownField = throws (readFile "unknown-field.nix");
      pathEscape = throws (readFile "path-escape.nix");
      duplicateName = throws (read "duplicate-name");
    };
    expected = {
      notADeclaration = true;
      module = true;
      unknownField = true;
      pathEscape = true;
      duplicateName = true;
    };
  };

  testSkillRefsFromSpecs = {
    expr =
      let
        refs = skillsLib.refsFromSpecs [
          {
            file = "x";
            spec = builtins.head specs;
          }
        ];
      in
      {
        inherit (refs.alpha)
          _type
          name
          namespace
          source
          path
          id
          ;
      };
    expected = {
      _type = "skill-ref";
      name = "alpha";
      namespace = "acme";
      source = "acme/skills";
      path = "skills/alpha";
      id = "acme/alpha";
    };
  };

  testSkillLockCheckAcceptsMatchingLock = {
    expr = skillsLib.checkLock {
      lock = goodLock;
      discovered = map (s: {
        file = "inline";
        spec = s;
      }) specs;
    };
    expected = [ ];
  };

  testSkillLockCheckReportsDrift = {
    expr =
      let
        discovered = map (s: {
          file = "inline";
          spec = s;
        }) specs;
        renamedNamespace = goodLock // {
          skills = goodLock.skills // {
            beta = goodLock.skills.beta // {
              namespace = "elsewhere";
            };
          };
        };
        dropped = goodLock // {
          skills = removeAttrs goodLock.skills [ "gamma" ];
        };
        extraSkill = goodLock // {
          skills = goodLock.skills // {
            stray = {
              source = "acme/skills";
              path = "x";
              namespace = "acme";
              hash = "d";
            };
          };
        };
        unknownSource = goodLock // {
          skills = goodLock.skills // {
            beta = goodLock.skills.beta // {
              source = "nope/skills";
            };
          };
        };
        badVersion = goodLock // {
          version = 2;
        };
        noUrl = goodLock // {
          sources = goodLock.sources // {
            "acme/skills" = goodLock.sources."acme/skills" // {
              url = "";
            };
          };
        };
        numberRev = goodLock // {
          sources = goodLock.sources // {
            "other/tools" = goodLock.sources."other/tools" // {
              rev = 1;
            };
          };
        };
        noRev = goodLock // {
          sources = goodLock.sources // {
            "acme/skills" = goodLock.sources."acme/skills" // {
              rev = null;
            };
          };
        };
        # A rev that git would read as an option.
        injectedRev = goodLock // {
          sources = goodLock.sources // {
            "acme/skills" = goodLock.sources."acme/skills" // {
              rev = "--upload-pack=touch /tmp/pwned";
            };
          };
        };
        # A namespace that escapes the skills root.
        escapingNamespace = goodLock // {
          skills = goodLock.skills // {
            alpha = goodLock.skills.alpha // {
              namespace = "../../..";
            };
          };
        };
        noNar = goodLock // {
          sources = goodLock.sources // {
            "acme/skills" = goodLock.sources."acme/skills" // {
              narHash = null;
            };
          };
        };
        # A narHash missing one base64 character.
        truncatedNar = goodLock // {
          sources = goodLock.sources // {
            "acme/skills" = goodLock.sources."acme/skills" // {
              narHash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
            };
          };
        };
        noHash = goodLock // {
          skills = goodLock.skills // {
            beta = removeAttrs goodLock.skills.beta [ "hash" ];
          };
        };
        unusedSource = goodLock // {
          sources = goodLock.sources // {
            "unused/repo" = {
              url = "https://github.com/unused/repo";
              rev = null;
              narHash = null;
            };
          };
        };
        check = lock: builtins.length (skillsLib.checkLock { inherit lock discovered; });
      in
      {
        matching = check goodLock;
        renamedNamespace = check renamedNamespace;
        dropped = check dropped;
        extraSkill = check extraSkill;
        unknownSource = check unknownSource;
        badVersion = check badVersion;
        noUrl = check noUrl;
        numberRev = check numberRev;
        noRev = check noRev;
        noNar = check noNar;
        truncatedNar = check truncatedNar;
        injectedRev = check injectedRev;
        # The namespace disagrees with the declaration and is unsafe.
        escapingNamespace = check escapingNamespace;
        noHash = check noHash;
        unusedSource = check unusedSource;
      };
    expected = {
      matching = 0;
      renamedNamespace = 1;
      dropped = 1;
      extraSkill = 1;
      # The changed source is both a field mismatch and an unknown source.
      unknownSource = 2;
      badVersion = 1;
      noUrl = 1;
      numberRev = 1;
      noRev = 1;
      noNar = 1;
      truncatedNar = 1;
      injectedRev = 1;
      escapingNamespace = 2;
      noHash = 1;
      unusedSource = 1;
    };
  };

  # The generated shell validates lock values before using them as paths or
  # git arguments, and update restores the lock version. nix-unit cannot
  # execute the script here; the checks are asserted on its text and the
  # checkLock cases above exercise the same rules in Nix.
  testSkillScriptsValidateLockValues = {
    expr =
      let
        install = skillsLib.installScript { skills = specs; };
        update = skillsLib.updateScript { skills = specs; };
      in
      {
        installRev = lib.hasInfix "safe_rev \"$rev\"" install;
        installSegment = lib.hasInfix "safe_segment \"$namespace\"" install;
        installPrune = lib.hasInfix "safe_segment \"$ns\"" install;
        installSha1 = lib.hasInfix "init -q --object-format=sha1" install;
        updateRev = lib.hasInfix "unsafe rev" update;
        updateVersion = lib.hasInfix ".version = 1" update;
        updateSha1 = lib.hasInfix "init -q --object-format=sha1" update;
      };
    expected = {
      installRev = true;
      installSegment = true;
      installPrune = true;
      installSha1 = true;
      updateRev = true;
      updateVersion = true;
      updateSha1 = true;
    };
  };

  testSkillInstallScript = {
    expr =
      let
        script = skillsLib.installScript {
          skills = specs;
          root = "custom/root";
          lockFile = "custom.lock.json";
          tools.jq = "stub-jq";
        };
      in
      {
        fetches = lines "fetch " script;
        installs = lines "install_skill " script;
        rootLine = lib.any (line: line == "skills_root=\"$root\"/custom/root") (
          lib.splitString "\n" script
        );
        lockLine = lib.any (line: line == "lock=\"$root\"/custom.lock.json") (lib.splitString "\n" script);
        stubJq = lib.hasInfix "stub-jq -r --arg s" script;
        hasHash = lib.hasInfix "skill_hash() (" script;
        failsClosed = lib.hasInfix "has no narHash" script;
        prunesRenamedNamespace = lib.hasInfix "(now $ns/$name)" script;
      };
    expected = {
      fetches = [
        "fetch acme/skills $work/src.0"
        "fetch other/tools $work/src.1"
      ];
      installs = [
        "install_skill alpha acme/skills $work/src.0 skills/alpha acme"
        "install_skill beta acme/skills $work/src.0 skills/beta acme"
        "install_skill gamma other/tools $work/src.1 gamma custom-ns"
      ];
      rootLine = true;
      lockLine = true;
      stubJq = true;
      hasHash = true;
      failsClosed = true;
      prunesRenamedNamespace = true;
    };
  };

  testSkillUpdateScript = {
    expr =
      let
        script = skillsLib.updateScript { skills = specs; };
      in
      {
        updates = lines "update_source " script;
        skills = lines "update_skill " script;
        prunes = lib.any (line: lib.hasInfix "--argjson skills '[\"alpha\",\"beta\",\"gamma\"]'" line) (
          lib.splitString "\n" script
        );
        prunesSources = lib.any (
          line: lib.hasInfix "--argjson sources '[\"acme/skills\",\"other/tools\"]'" line
        ) (lib.splitString "\n" script);
        refusesForeignLock = lib.hasInfix "refusing to rewrite it" script;
        rejectsOptionUrl = lib.hasInfix "unsafe url" script;
      };
    expected = {
      updates = [
        "update_source acme/skills https://github.com/acme/skills $work/src.0"
        "update_source other/tools https://github.com/other/tools $work/src.1"
      ];
      skills = [
        "update_skill alpha acme/skills $work/src.0 skills/alpha acme"
        "update_skill beta acme/skills $work/src.0 skills/beta acme"
        "update_skill gamma other/tools $work/src.1 gamma custom-ns"
      ];
      prunes = true;
      prunesSources = true;
      refusesForeignLock = true;
      rejectsOptionUrl = true;
    };
  };
}
