# when inherits go category policy (languages.go.enable or override).
_: {
  path = [
    "go"
    "debtmap"
  ];
  description = "Opt-in: debtmap go language id when Go is available.";
  defaultEnable = false;
  project.stdlib.lang.go.debtmap = [ "go" ];
}
