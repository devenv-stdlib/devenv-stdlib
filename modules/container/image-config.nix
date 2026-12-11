# Pure image configuration (no pkgs): the label, tag default, command and
# environment of the devenv image. modules/container/image.nix feeds it to
# dockerTools.buildLayeredImage; tests/container.bats evaluates it directly.
{
  revision,
  profile,
  tag ? null,
}:
{
  # The commit the image claims to be; push refuses on a dirty tree.
  tag = if tag == null then revision else tag;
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
