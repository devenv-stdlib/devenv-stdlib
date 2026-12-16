# Trivy scans filesystems, images and IaC for vulnerabilities, secrets,
# misconfigurations and licenses. https://trivy.dev
{
  name = "trivy";
  category = "scanners";
  description = "find vulnerabilities, secrets and misconfigurations";
  install = {
    kind = "nix";
    attr = "trivy";
  };
}
