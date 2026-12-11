# Docker image of this devenv.
#
# `devenv tasks run container:build` builds the layered image and loads it
# into Docker (modules/container/image.nix explains the Nix/Docker cache
# bridge).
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
  env = ''
    export CONTAINER_PKGS=${lib.escapeShellArg (toString pkgs.path)}
    export CONTAINER_IMAGE_NAME=${lib.escapeShellArg config.container.imageName}
  '';
in
{
  options.container.imageName = lib.mkOption {
    type = lib.types.str;
    default = config.name;
    defaultText = lib.literalExpression "config.name";
    description = "Repository name of the built image (name before the tag).";
  };

  config = {
    scripts."container:build".exec = ''
      set -euo pipefail
      ${env}
      export PATH=${lib.escapeShellArg scriptPath}:$PATH
      exec bash "$DEVENV_ROOT/modules/container/container.sh" build
    '';

    tasks."container:build".exec = "container:build";
  };
}
