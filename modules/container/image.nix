# Layered Docker image of this devenv's shell profile.
#
# buildLayeredImage (not buildImage) is the Nix-cache / Docker-cache bridge:
# the closure is split into layers ordered by store-path popularity, so an
# unchanged store path keeps its layer digest. Nix substitutes it, Docker
# reuses the layer - only changed layers are pulled or pushed.
#
# Called by modules/container/container.sh through nix-build with:
#   pkgsPath   nixpkgs to import (baked as pkgs.path by the module)
#   profile    the dev-shell profile (DEVENV_PROFILE)
#   revision   current commit; the image label claims it (push checks clean)
#   imageName  repository name (modules/container/default.nix)
#   tag        image tag (default: the revision)
{
  pkgsPath,
  profile,
  revision,
  imageName,
  tag ? revision,
}:
let
  pkgs = import pkgsPath { };
  inherit (pkgs) dockerTools;
  # Non-root user matching the published devcontainer (uid/gid 1000), so
  # `docker run --user` and volume permissions behave predictably.
  fakeNss = dockerTools.fakeNss.override {
    extraPasswdLines = [ "devenv:x:1000:1000:devenv:/home/devenv:/bin/bash" ];
    extraGroupLines = [ "devenv:x:1000:" ];
  };
in
dockerTools.buildLayeredImage {
  name = imageName;
  inherit tag;

  contents = [
    profile
    dockerTools.binSh
    dockerTools.usrBinEnv
    dockerTools.caCertificates
    fakeNss
  ];

  config = {
    Cmd = [
      "/bin/bash"
      "-l"
    ];
    WorkingDir = "/workspace";
    Env = [
      "PATH=${profile}/bin:/usr/local/bin:/usr/bin:/bin"
      "LANG=C.UTF-8"
    ];
    Labels = {
      "org.opencontainers.image.revision" = revision;
    };
  };
}
