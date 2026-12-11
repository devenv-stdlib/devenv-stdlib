# Docker image of this devenv, with an optional registry push.
#
# `devenv tasks run container:build` builds the layered image and loads it
# into Docker (modules/container/image.nix explains the Nix/Docker cache
# bridge). Set `container.registry` to enable `container:push`:
# `devenv tasks run container:push` copies the image to
# <registry>/<container.imageName>:<commit> with skopeo, and refuses to push
# when the working tree is dirty because the image label claims the commit.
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
  env = ''
    export CONTAINER_PKGS=${lib.escapeShellArg (toString pkgs.path)}
    export CONTAINER_IMAGE_NAME=${lib.escapeShellArg config.container.imageName}
    export CONTAINER_REGISTRY=${lib.escapeShellArg config.container.registry}
  '';
in
{
  options.container = {
    imageName = lib.mkOption {
      type = lib.types.str;
      default = config.name;
      defaultText = lib.literalExpression "config.name";
      description = "Repository name of the built image (name before the tag).";
    };
    registry = lib.mkOption {
      type = lib.types.str;
      default = "";
      example = "ghcr.io/devenv-stdlib";
      description = ''
        Registry prefix for `container:push` (image goes to
        <registry>/<container.imageName>:<commit>). Empty disables pushing.
      '';
    };
  };

  config = {
    scripts."container:build".exec = ''
      set -euo pipefail
      ${env}
      export PATH=${lib.escapeShellArg scriptPath}:$PATH
      exec bash "$DEVENV_ROOT/modules/container/container.sh" build
    '';

    scripts."container:push".exec = ''
      set -euo pipefail
      ${env}
      export PATH=${lib.escapeShellArg pushPath}:$PATH
      exec bash "$DEVENV_ROOT/modules/container/container.sh" push
    '';

    tasks = {
      "container:build".exec = "container:build";
      "container:push".exec = "container:push";
    };
  };
}
