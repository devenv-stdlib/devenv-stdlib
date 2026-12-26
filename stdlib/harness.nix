# Coding-harness foundations (issue #32). Shared option shapes, config
# placement, and the project payload. OpenCode, Claude Code, and Codex
# product wiring is issues #33–#35, not this file.
{ lib, categories }:
let
  node = categories.resolve "harness";

  # POSIX reserves lowercase names for applications (e.g. npm_config_token).
  envName = value: builtins.match "[A-Za-z_][A-Za-z0-9_]*" value != null;
in
{
  category = "harness";
  inherit (node) cardinality;
  multiCardinality = node.multiCardinality or "any-of";
  knownTools = node.tools;

  # Relative to $HOME. Not a Nix store path.
  configPath = vendor: file: ".config/${vendor}/${file}";

  toolPath = name: "tools/harness/${name}.nix";
  presetPath = name: "presets/harness/${name}.nix";

  # Install kinds a later mkTool will accept. No package wiring here.
  # Self-updating harnesses use upgrade = "self".
  installKinds = [
    "nix"
    "catalog"
  ];

  # Public options a harness tool spreads into its module. `secretEnv` is a
  # list of environment variable names. Values never go into the store.
  options = name: {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable the ${name} coding harness.";
    };
    package = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = null;
      description = "Package that provides the ${name} CLI.";
    };
    configDir = lib.mkOption {
      type = lib.types.str;
      default = ".config/${name}";
      description = "Config directory relative to HOME for ${name}. Not a store path.";
    };
    model = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Model id for ${name}. Not a credential.";
    };
    provider = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Provider id for ${name}. Credentials stay in the environment.";
    };
    secretEnv = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Env var names ${name} reads. Values are never written to the store.";
    };
  };

  # `project` is the devenv payload (no secrets). `secretEnv` lists env var
  # names; a value that is not an env var name is rejected.
  payloads =
    {
      name,
      secretEnv ? [ ],
      project ? { },
    }:
    if !(builtins.isList secretEnv && lib.all envName secretEnv) then
      throw "harness: secretEnv must be env var names"
    else
      {
        project = {
          inherit name;
        }
        // project;
      };
}
