# cargo-valgrind: cargo subcommand that runs valgrind.
# nixpkgs attr `cargo-valgrind` (pkgs/by-name/ca/cargo-valgrind) wraps
# valgrind onto PATH. Enabling this leaf also enables the valgrind tool.
{
  name = "cargo-valgrind";
  category = "profilers.memory";
  install = {
    kind = "nix";
    attr = "cargo-valgrind";
  };
  dependsOn = [ "valgrind" ];
}
