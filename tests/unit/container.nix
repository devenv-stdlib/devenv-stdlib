# modules/container: option plumbing, task wiring and push gating. The shell
# logic itself is covered by tests/container.bats.
{ lib, ... }:
let
  containerModule = import ../../modules/container;

  pkgs = {
    path = "/nix/store/fake-nixpkgs";
    nix = "/nix/store/fake-nix/bin/nix";
    git = "/nix/store/fake-git/bin/git";
    skopeo = "/nix/store/fake-skopeo/bin/skopeo";
  };

  evalWith =
    containerCfg:
    (containerModule {
      inherit pkgs lib;
      config = {
        name = "demo";
        container = containerCfg;
      };
    }).config;

  pushOff = evalWith {
    imageName = "demo";
    registry = "";
  };
  pushOn = evalWith {
    imageName = "demo";
    registry = "ghcr.io/owner";
  };
in
{
  testContainerBuildGeneratesFilesFirst = {
    expr = {
      build = pushOff.tasks."container:build".after;
      push = pushOff.tasks ? "container:push";
    };
    expected = {
      build = [ "stdlib:update-generated" ];
      push = false;
    };
  };

  testContainerRecordsTheProfileRevision = {
    expr = {
      enterShell = lib.hasInfix "container-profile-revision" pushOff.enterShell;
      fromDotfile = lib.hasInfix "DEVENV_DOTFILE" pushOff.enterShell;
    };
    expected = {
      enterShell = true;
      fromDotfile = true;
    };
  };

  testContainerPushIsGatedOnRegistry = {
    expr = {
      pushOffScript = pushOff.scripts ? "container:push";
      pushOffTask = pushOff.tasks ? "container:push";
      pushOnScript = pushOn.scripts ? "container:push";
      pushOnTask = pushOn.tasks ? "container:push";
      pushOnAfter = pushOn.tasks."container:push".after;
      pushOnUsesSkopeo = lib.hasInfix "fake-skopeo" pushOn.scripts."container:push".exec;
      buildUsesNix = lib.hasInfix "fake-nix" pushOff.scripts."container:build".exec;
    };
    expected = {
      pushOffScript = false;
      pushOffTask = false;
      pushOnScript = true;
      pushOnTask = true;
      pushOnAfter = [ "stdlib:update-generated" ];
      pushOnUsesSkopeo = true;
      buildUsesNix = true;
    };
  };

  testContainerBakesImageNameAndRegistry = {
    expr = {
      imageName = lib.hasInfix "CONTAINER_IMAGE_NAME=demo" pushOn.scripts."container:build".exec;
      registry = lib.hasInfix "CONTAINER_REGISTRY=ghcr.io/owner" pushOn.scripts."container:push".exec;
    };
    expected = {
      imageName = true;
      registry = true;
    };
  };
}
