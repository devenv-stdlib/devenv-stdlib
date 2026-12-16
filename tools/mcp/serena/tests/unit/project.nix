# devenv loader coverage for the mcp.serena project payload: the generated
# .serena/project.yml follows the language enable flags and the tool options.
{ lib, ... }:
let
  devenvLoad = import <devenv4monorepo/stdlib/devenv.nix> { inherit lib; };

  fileSpec = lib.types.submodule {
    freeformType = lib.types.lazyAttrsOf lib.types.anything;
  };

  freeform = lib.types.submodule {
    freeformType = lib.types.lazyAttrsOf lib.types.anything;
  };

  languageSpec = lib.types.submodule {
    options.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
  };

  fixtureOptions = {
    name = lib.mkOption {
      type = lib.types.str;
      default = "fixture";
    };
    packages = lib.mkOption {
      type = lib.types.listOf lib.types.anything;
      default = [ ];
    };
    assertions = lib.mkOption {
      type = lib.types.listOf lib.types.anything;
      default = [ ];
    };
    warnings = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
    enterShell = lib.mkOption {
      type = lib.types.lines;
      default = "";
    };
    tasks = lib.mkOption {
      type = freeform;
      default = { };
    };
    scripts = lib.mkOption {
      type = lib.types.attrsOf freeform;
      default = { };
    };
    files = lib.mkOption {
      type = lib.types.attrsOf fileSpec;
      default = { };
    };
    languages = lib.mkOption {
      type = lib.types.attrsOf languageSpec;
      default = { };
    };
    processes = lib.mkOption {
      type = freeform;
      default = { };
    };
  };

  eval =
    extra:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = { }; }
        {
          options = fixtureOptions;
          # The project payload applies only when the tool is enabled; every
          # test starts enabled and may override it.
          config = lib.recursiveUpdate { tools.serena.enable = true; } extra;
        }
        { stdlib.report.enable = false; }
      ]
      ++ devenvLoad.modulesFor {
        categoryRoots = [ <devenv4monorepo/presets/mcp> ];
        tools = [ <devenv4monorepo/tools/mcp> ];
      };
    }).config;

  generated = cfg: cfg.files.".serena/project.yml";
  yamlOf = cfg: (generated cfg).yaml;
in
{
  testMcpSerenaDefaults = {
    expr =
      let
        cfg = eval { };
        yaml = yamlOf cfg;
      in
      {
        inherit (yaml)
          project_name
          language_servers
          ignored_paths
          ignore_all_files_in_gitignore
          ls_workspace_folders
          read_only
          ;
        inherit (generated cfg) copyMode;
        inherit (cfg) packages;
      };
    expected = {
      project_name = "fixture";
      language_servers = [ "nix" ];
      ignored_paths = [ ];
      ignore_all_files_in_gitignore = true;
      ls_workspace_folders = [ "." ];
      read_only = false;
      copyMode = "seed";
      packages = [ ];
    };
  };

  testMcpSerenaFollowsLanguages = {
    expr =
      (yamlOf (eval {
        languages = {
          rust.enable = true;
          go.enable = true;
          python.enable = true;
          javascript.enable = true;
        };
      })).language_servers;
    expected = [
      "nix"
      "rust"
      "go"
      "python"
      "typescript"
    ];
  };

  testMcpSerenaOptionsOverride = {
    expr =
      let
        cfg = eval {
          tools.serena = {
            projectName = "banyan";
            languageServers = [
              "nix"
              "glancer"
            ];
            ignoredPaths = [ ".banyan/" ];
            copyMode = "copy";
          };
        };
        yaml = yamlOf cfg;
      in
      {
        inherit (yaml) project_name language_servers ignored_paths;
        inherit (generated cfg) copyMode;
      };
    expected = {
      project_name = "banyan";
      language_servers = [
        "nix"
        "glancer"
      ];
      ignored_paths = [ ".banyan/" ];
      copyMode = "copy";
    };
  };

  # null projectName falls through to the devenv project name.
  testMcpSerenaNullProjectNameFallsBack = {
    expr =
      (yamlOf (eval {
        tools.serena.projectName = null;
      })).project_name;
    expected = "fixture";
  };

  testMcpSerenaDisabledWritesNothing = {
    expr = (eval { tools.serena.enable = false; }).files;
    expected = { };
  };

  # The MCP server process mirrors the dura pattern: defined whenever the
  # host has devenv's processes module, auto-start gated by the option.
  testMcpSerenaServerProcessDefaults = {
    expr =
      let
        process = (eval { }).processes.serena-mcp;
      in
      {
        inherit (process) exec;
        inherit (process.start) enable;
      };
    expected = {
      exec = "serena start-mcp-server --transport sse --host 127.0.0.1 --port 9121 --context ide --project \"$DEVENV_ROOT\"";
      enable = false;
    };
  };

  testMcpSerenaServerProcessEnabled = {
    expr =
      let
        process = (eval { tools.serena.server.enable = true; }).processes.serena-mcp;
      in
      {
        inherit (process) exec;
        inherit (process.start) enable;
      };
    expected = {
      exec = "serena start-mcp-server --transport sse --host 127.0.0.1 --port 9121 --context ide --project \"$DEVENV_ROOT\"";
      enable = true;
    };
  };

  testMcpSerenaServerProcessOptions = {
    expr =
      (eval {
        tools.serena.server = {
          enable = true;
          transport = "streamable-http";
          host = "0.0.0.0";
          port = 7000;
          context = "claude-code";
        };
      }).processes.serena-mcp.exec;
    expected = "serena start-mcp-server --transport streamable-http --host 0.0.0.0 --port 7000 --context claude-code --project \"$DEVENV_ROOT\"";
  };

  # stdio is for clients that spawn the process themselves: no listen flags.
  testMcpSerenaServerStdioOmitsListenFlags = {
    expr =
      (eval {
        tools.serena.server = {
          enable = true;
          transport = "stdio";
        };
      }).processes.serena-mcp.exec;
    expected = "serena start-mcp-server --transport stdio --context ide --project \"$DEVENV_ROOT\"";
  };
}
