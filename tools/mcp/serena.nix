# Serena: semantic code intelligence over LSP, served to coding agents as an
# MCP server (or a REPL). https://github.com/oraios/serena
#
# No package pin: Serena is the developer's own install (uv tool, npm, editor
# extension), so install.kind = project manages only the per-project config.
# `.serena/project.yml` is the shared project config; Serena keeps
# `.serena/project.local.yml` as the per-developer override, so a managed
# project.yml never blocks local changes.
#
# The language_servers ids follow the enabled devenv languages by default
# (nix always; rust, go, python; typescript once for javascript or
# typescript). Override tools.serena.languageServers when a project uses a
# different server for a language (for example a custom rust adapter).
{ lib, stdlib, ... }:
let
  # Declared once so the options module and the project payload agree on
  # defaults when a host evaluates one without the other (unit fixtures,
  # stdlib.mkTool.specs).
  defaults = {
    copyMode = "seed";
    server = {
      enable = false;
      transport = "sse";
      host = "127.0.0.1";
      port = 9121;
      context = "ide";
    };
  };

  # The pre-2.0 template, kept whole: Serena fills anything absent with its
  # own defaults, and a complete file keeps the generated config readable.
  serenaYaml =
    {
      projectName,
      languageServers,
      ignoredPaths,
    }:
    {
      project_name = projectName;
      language_servers = languageServers;
      encoding = "utf-8";
      activation_command = null;
      activation_command_timeout = 180.0;
      line_ending = null;
      language_backend = null;
      ignore_all_files_in_gitignore = true;
      ls_specific_settings = { };
      ls_workspace_folders = [ "." ];
      ls_additional_workspace_folders = [ ];
      ignored_paths = ignoredPaths;
      read_only = false;
      excluded_tools = [ ];
      included_optional_tools = [ ];
      fixed_tools = [ ];
      default_modes = null;
      added_modes = null;
      initial_prompt = "";
      symbol_info_budget = null;
      read_only_memory_patterns = [ ];
      ignored_memory_patterns = [ ];
    };
in
{
  name = "serena";
  category = "mcp";
  description = "Serena — semantic code intelligence MCP server with a Nix-managed per-project config.";

  install = {
    kind = "project";
  };

  options = {
    tools.serena.projectName = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "banyan";
      description = ''
        project_name written to .serena/project.yml. null uses the devenv
        project name (config.name), falling back to "devenv-shell".
      '';
    };
    tools.serena.languageServers = lib.mkOption {
      type = lib.types.nullOr (lib.types.listOf lib.types.str);
      default = null;
      example = [
        "nix"
        "rust"
      ];
      description = ''
        Serena language_servers ids. null follows the enabled languages: nix
        plus one id per enabled language - rust, go, python, and typescript
        once for javascript or typescript. Set a list to add a custom server
        id or to drop a language.
      '';
    };
    tools.serena.ignoredPaths = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ ".banyan/" ];
      description = ''
        ignored_paths written to .serena/project.yml, on top of the
        gitignore entries Serena skips anyway
        (ignore_all_files_in_gitignore = true).
      '';
    };
    tools.serena.copyMode = lib.mkOption {
      type = lib.types.enum [
        "symlink"
        "seed"
        "copy"
      ];
      default = defaults.copyMode;
      description = ''
        How .serena/project.yml is materialized:

        - `seed` (default): write the template once when the file is
          missing, then leave it alone - Serena rewrites project.yml for its
          own config migrations and the developer edits it in place. Delete
          the file to regenerate it from the options.
        - `copy`: overwrite it from the options on every shell entry. Nix
          stays the source of truth, at the cost of Serena's in-place edits.
        - `symlink`: link the read-only store file. Edits are impossible;
          project.local.yml stays the only writable layer.
      '';
    };
    tools.serena.package = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = null;
      example = lib.literalExpression "pkgs.serena-agent";
      description = ''
        Serena CLI used by the managed MCP server process. null uses
        `serena` from PATH (the usual install is `uv tool install
        serena-agent`).
      '';
    };
    tools.serena.server.enable = lib.mkOption {
      type = lib.types.bool;
      default = defaults.server.enable;
      description = ''
        Auto-start the `serena-mcp` devenv process with devenv up. The
        process is defined whenever the host has devenv's processes module;
        when disabled it stays visible in the TUI as stopped and can be
        started by hand. Enable it when the harness connects to the server
        by URL instead of spawning its own Serena instance.
      '';
    };
    tools.serena.server.transport = lib.mkOption {
      type = lib.types.enum [
        "stdio"
        "sse"
        "streamable-http"
      ];
      default = defaults.server.transport;
      description = ''
        MCP transport of the managed server process. `sse` and
        `streamable-http` listen on server.host/server.port; `stdio` is for
        a client that spawns the process itself.
      '';
    };
    tools.serena.server.host = lib.mkOption {
      type = lib.types.str;
      default = defaults.server.host;
      description = "Listen address of the managed MCP server process.";
    };
    tools.serena.server.port = lib.mkOption {
      type = lib.types.port;
      default = defaults.server.port;
      description = "Listen port of the managed MCP server process.";
    };
    tools.serena.server.context = lib.mkOption {
      type = lib.types.str;
      default = defaults.server.context;
      example = "claude-code";
      description = ''
        Serena context passed as --context. `ide` suits a generic MCP
        client; Serena ships contexts per harness.
      '';
    };
  };

  project =
    { config, options, ... }:
    let
      raw = (config.tools or { }).serena or { };
      languages = config.languages or { };

      projectName =
        let
          value = raw.projectName or null;
        in
        if value != null then value else (config.name or "devenv-shell");

      languageServers =
        let
          value = raw.languageServers or null;
        in
        if value != null then value else stdlib.project.serenaLanguageServers languages;

      ignoredPaths = raw.ignoredPaths or [ ];
      copyMode = raw.copyMode or defaults.copyMode;

      server = defaults.server // (raw.server or { });
      serenaCli = if (raw.package or null) != null then lib.getExe raw.package else "serena";
      serverExec = lib.concatStringsSep " " (
        [
          serenaCli
          "start-mcp-server"
          "--transport ${server.transport}"
        ]
        ++ lib.optionals (server.transport != "stdio") [
          "--host ${server.host}"
          "--port ${toString server.port}"
        ]
        ++ [
          "--context ${server.context}"
          "--project \"$DEVENV_ROOT\""
        ]
      );
    in
    {
      files.".serena/project.yml" = {
        inherit copyMode;
        yaml = serenaYaml { inherit projectName languageServers ignoredPaths; };
      };
    }
    // lib.optionalAttrs (options ? processes) {
      # Keep the process definition static and gate auto-start from the
      # option: reading config in the attrset keys would recurse during
      # module-argument evaluation. A disabled process stays visible in the
      # devenv TUI and can be started by hand.
      processes.serena-mcp = {
        exec = serverExec;
        start.enable = server.enable;
      };
    };
}
