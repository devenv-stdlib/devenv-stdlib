# project.serenaLanguageServers: nix is always present, each enabled language
# adds its server, and javascript/typescript share one typescript server.
{ project, ... }:
{
  testSerenaLanguageServersNone = {
    expr = project.serenaLanguageServers { };
    expected = [ "nix" ];
  };

  testSerenaLanguageServersRust = {
    expr = project.serenaLanguageServers { rust.enable = true; };
    expected = [
      "nix"
      "rust"
    ];
  };

  testSerenaLanguageServersJavascript = {
    expr = project.serenaLanguageServers { javascript.enable = true; };
    expected = [
      "nix"
      "typescript"
    ];
  };

  testSerenaLanguageServersTypescript = {
    expr = project.serenaLanguageServers { typescript.enable = true; };
    expected = [
      "nix"
      "typescript"
    ];
  };

  # One typescript server, however javascript/typescript are split.
  testSerenaLanguageServersJavascriptAndTypescriptOnce = {
    expr = project.serenaLanguageServers {
      javascript.enable = true;
      typescript.enable = true;
    };
    expected = [
      "nix"
      "typescript"
    ];
  };

  testSerenaLanguageServersPythonAndGo = {
    expr = project.serenaLanguageServers {
      python.enable = true;
      go.enable = true;
    };
    expected = [
      "nix"
      "go"
      "python"
    ];
  };
}
