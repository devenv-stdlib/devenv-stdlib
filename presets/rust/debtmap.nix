_: {
  path = [
    "rust"
    "debtmap"
  ];
  description = "Opt-in: debtmap rust language id when Rust is available.";
  defaultEnable = false;
  project.stdlib.lang.rust.debtmap = [ "rust" ];
}
