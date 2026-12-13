# An unmet requirement: the project payload must not apply.
_: {
  path = [
    "demo"
    "required-project"
  ];
  description = "Mock preset with an always-unmet requirement and a project marker.";
  categoryPolicy = false;
  defaultEnable = false;
  when = _: true;
  requires = [
    {
      assertion = false;
      message = "demo.required-project is always unmet";
    }
  ];
  project.stdlib.markers.requiredProject = true;
}
