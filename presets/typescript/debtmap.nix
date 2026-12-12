# when inherits typescript category policy (languages.typescript.enable or override).
_: {
  path = [
    "typescript"
    "debtmap"
  ];
  description = "Opt-in: debtmap typescript language id when TypeScript is available.";
  defaultEnable = false;
  project.stdlib.lang.typescript.debtmap = [ "typescript" ];
}
