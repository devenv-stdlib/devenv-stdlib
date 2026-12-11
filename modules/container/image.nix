# Layered Docker image of this devenv's shell profile.
#
# buildLayeredImage (not buildImage) is the Nix-cache / Docker-cache bridge:
# the closure is split into layers by nixpkgs' auto-layer heuristic (largest
# store paths get their own layers, shared dependencies common ones), so an
# unchanged part of the closure usually keeps its layer digest. Nix
# substitutes the unchanged store paths, Docker reuses those layers, and only
# the layers that changed are transferred.
#
# Called by modules/container/container.sh through nix-build with:
#   pkgsPath   nixpkgs to import (baked as pkgs.path by the module)
#   profile    the dev-shell profile (DEVENV_PROFILE), a store path string
#   revision   current commit; the image label claims it (push checks clean)
#   imageName  repository name (modules/container/default.nix)
#   tag        optional image tag (default: the revision)
{
  pkgsPath,
  profile,
  revision,
  imageName,
  tag ? null,
}:
let
  pkgs = import pkgsPath { };
  inherit (pkgs) dockerTools;
  # storePath keeps the profile path as-is: interpolating a path into a
  # string ("PATH=${profile}/bin") would copy the whole profile to a second
  # store path, and the image would carry both copies.
  profilePath = builtins.storePath profile;
  image = import ./image-config.nix {
    inherit revision tag;
    profile = profilePath;
  };
  # Passwd/group entry for uid/gid 1000 matching the published devcontainer,
  # so `docker run --user 1000` resolves the name. The image still runs as
  # root by default (no User is set, /workspace is created root-owned).
  fakeNss = dockerTools.fakeNss.override {
    extraPasswdLines = [ "devenv:x:1000:1000:devenv:/home/devenv:/bin/bash" ];
    extraGroupLines = [ "devenv:x:1000:" ];
  };
in
dockerTools.buildLayeredImage {
  name = imageName;
  inherit (image) tag config;

  contents = [
    profilePath
    dockerTools.binSh
    dockerTools.usrBinEnv
    dockerTools.caCertificates
    fakeNss
  ];
}
