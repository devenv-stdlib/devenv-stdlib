# Opt-in scanner preset: the trivy tool plus its prek hook.
# Attrpath: scanners.trivy. The hook scans the tree for secrets and
# misconfigurations on commit; vulnerability scanning needs the trivy-db,
# so it belongs to scheduled CI instead.
# Opt-in: the scan is slower than a formatter and can flag existing code
# without a code change on our side.
{ tools, ... }:
{
  path = [
    "scanners"
    "trivy"
  ];
  description = "Trivy secret and misconfiguration scanning on commit.";
  defaultEnable = false;
  categoryPolicy = false;
  when = _: true;
  tools = [ tools.scanners.trivy ];
  project = {
    linters.trivy.enable = true;
  };
}
