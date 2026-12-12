# when inherits javascript category policy (languages.javascript.enable or override).
_: {
  path = [
    "javascript"
    "debtmap"
  ];
  description = "Opt-in: debtmap javascript language id when JavaScript is available.";
  defaultEnable = false;
  project.stdlib.lang.javascript.debtmap = [ "javascript" ];
}
