# Docker image of this devenv, with an optional registry push.
#
# `devenv tasks run container:build` builds the layered image and loads it
# into Docker (modules/container/image.nix explains the Nix/Docker cache
# bridge). Set `container.registry` to enable `container:push`:
# `devenv tasks run container:push` copies the image to
# <registry>/<container.imageName>:<commit> with skopeo, and refuses to push
# when the working tree is dirty, when local overrides are baked into the
# profile, or when the profile predates HEAD.
{
  pkgs,
  lib,
  config,
  ...
}:
let
  scriptPath = lib.makeBinPath [
    pkgs.nix
    pkgs.git
  ];
  pushPath = lib.makeBinPath [
    pkgs.nix
    pkgs.git
    pkgs.skopeo
  ];
  pushEnabled = config.container.registry != "";
  env = ''
    export CONTAINER_PKGS=${lib.escapeShellArg (toString pkgs.path)}
    export CONTAINER_IMAGE_NAME=${lib.escapeShellArg config.container.imageName}
    export CONTAINER_REGISTRY=${lib.escapeShellArg config.container.registry}
  '';
in
{
  options.container = {
    imageName = lib.mkOption {
      type = lib.types.strMatching "[a-z0-9]+([._-][a-z0-9]+)*";
      default = config.name;
      defaultText = lib.literalExpression "config.name";
      description = "Repository name of the built image: lowercase, no registry and no tag.";
    };
    registry = lib.mkOption {
      type = lib.types.strMatching "([a-z0-9][a-z0-9.-]*(:[0-9]+)?(/[a-z0-9._-]+)*)?";
      default = "";
      example = "ghcr.io/devenv-stdlib";
      description = ''
        Registry prefix for `container:push` (image goes to
        <registry>/<container.imageName>:<commit>): no scheme and no trailing
        slash. Empty disables pushing.
      '';
    };
  };

  config = {
    # container:push refuses when the profile predates HEAD, so record the
    # commit this shell's profile was built from (gitignored devenv state).
    enterShell = ''
      if command -v git >/dev/null 2>&1 && git -C "$DEVENV_ROOT" rev-parse -q --verify HEAD >/dev/null 2>&1; then
        git -C "$DEVENV_ROOT" rev-parse HEAD >"''${DEVENV_DOTFILE:-$DEVENV_ROOT/.devenv}/container-profile-revision" 2>/dev/null || true
      fi
    '';

    scripts = {
      "container:build".exec = ''
        set -euo pipefail
        ${env}
        export PATH=${lib.escapeShellArg scriptPath}:$PATH
        exec bash "$DEVENV_ROOT/modules/container/container.sh" build
      '';
    }
    // lib.optionalAttrs pushEnabled {
      "container:push".exec = ''
        set -euo pipefail
        ${env}
        export PATH=${lib.escapeShellArg pushPath}:$PATH
        exec bash "$DEVENV_ROOT/modules/container/container.sh" push
      '';
    };

    tasks = {
      # The image packages the managed files, so generate them first.
      "container:build" = {
        exec = "container:build";
        after = [ "stdlib:update-generated" ];
      };
    }
    // lib.optionalAttrs pushEnabled {
      "container:push" = {
        exec = "container:push";
        after = [ "stdlib:update-generated" ];
      };
    };
  };
}
