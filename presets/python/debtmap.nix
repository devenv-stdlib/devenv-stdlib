_: {
  path = [
    "python"
    "debtmap"
  ];
  description = "Opt-in: debtmap python language id when languages.python.enable.";
  defaultEnable = false;
  project.stdlib.lang.python.debtmap = [ "python" ];
}
