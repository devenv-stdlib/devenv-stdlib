# cargo-expand: print a crate's source with macros expanded.
{
  name = "cargo-expand";
  category = "lang.rust";
  description = "cargo-expand, show macro-expanded Rust source (`cargo expand`)";
  install = {
    kind = "nix";
    attr = "cargo-expand";
  };
  tasks.expand.exec = "cargo expand";
}
