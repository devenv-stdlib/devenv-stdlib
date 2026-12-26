# #217: export a consumer tool's tasks and compose a workflow around an anchor.
_: {
  categoryPolicy = false;
  exportTasks = [ "acme-ruff" ];
  workflows = [
    {
      around = "acme:build";
      before = [ "acme-ruff:before" ];
      after = [ "acme-ruff:after" ];
    }
  ];
}
