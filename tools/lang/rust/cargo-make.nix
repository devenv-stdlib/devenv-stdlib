# cargo-make: the common Cargo task runner (`cargo make`). The crate named
# `cargo-task` exists on crates.io but is not packaged in the pinned nixpkgs
# and has not been released since 2021, so cargo-make is the maintained
# runner this leaf installs.
{
  name = "cargo-make";
  category = "lang.rust";
  description = "cargo-make, a task runner and build tool for Cargo projects (`cargo make`)";
  install = {
    kind = "nix";
    attr = "cargo-make";
  };
  # Devenv tasks: `devenv tasks run cargo-make:run` (default Makefile.toml
  # task) and `cargo-make:list` for the declared task names.
  tasks = {
    run.exec = "cargo make";
    list.exec = "cargo make --list-steps";
  };
}
