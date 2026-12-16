# Opengrep (Semgrep-compatible SAST engine) with the pinned opengrep-rules.
# Not in nixpkgs: upstream ships raw single-file release binaries, so the
# package is built inline (same shape as tools/vcs/inspect.nix). Docs:
# https://opengrep.dev
#
# The ruleset is fetched here and passed to the hook as ready-made store
# paths; the hook itself only references packages.
#
# Findings fail the hook by default. The obligation `scanners.opengrep` gives
# the policy surface (the applied preset covers it): its reasoned waiver, or
# tools.opengrep.failOnFindings = false, keeps the scan reporting without
# failing. The scan has to run to see findings, so the hook is where the error
# happens; evaluation only knows the setting.
{ lib, ... }:
{
  name = "opengrep";
  category = "scanners";
  description = "Semgrep-compatible static analysis (SAST) engine";
  install = {
    kind = "binary";
    package =
      pkgs:
      pkgs.opengrep or (pkgs.stdenv.mkDerivation {
        pname = "opengrep";
        version = "2.1.0";
        src = pkgs.fetchurl {
          url = "https://github.com/opengrep/opengrep/releases/download/v2.1.0/opengrep_linux_x86";
          hash = "sha256-1qaKhMAaPY7pM/YIR97PG00P13kaJoM7MrlZIrryiXQ=";
        };
        dontConfigure = true;
        dontBuild = true;
        dontUnpack = true;
        nativeBuildInputs = pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [
          pkgs.autoPatchelfHook
        ];
        buildInputs = pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [
          pkgs.stdenv.cc.libc
        ];
        installPhase = ''
          runHook preInstall
          install -Dm755 "$src" "$out/bin/opengrep"
          runHook postInstall
        '';
        meta = {
          homepage = "https://opengrep.dev";
          description = "Semgrep-compatible static analysis engine";
          license = pkgs.lib.licenses.lgpl21Only;
          mainProgram = "opengrep";
          platforms = [ "x86_64-linux" ];
          sourceProvenance = [ pkgs.lib.sourceTypes.binaryNativeCode ];
        };
      });
  };

  options = {
    tools.opengrep.failOnFindings = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Fail the opengrep hook when the scan reports findings. Set false to
        keep scanning and printing findings without failing; the
        `scanners.opengrep` obligation can instead be waived with a reason
        under stdlib.policy.
      '';
    };
  };

  project =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      # opengrep-rules commit pin (update: includes/update/opengrep.sh).
      rules = pkgs.fetchFromGitHub {
        owner = "opengrep";
        repo = "opengrep-rules";
        rev = "f1d2b562b414783763fd02a6ed2736eaed622efa";
        hash = "sha256-aSet3rFapK2pieQGYabi0G5b+TaZc2HF0H9l4xUtvsY=";
      };
      # The rules root also holds stats/*.yml that are not rule files, so pass
      # each language directory. Only languages present in the ruleset are
      # used; Nix is not an opengrep language, so Nix files are not matched.
      languages = [
        "bash"
        "dockerfile"
        "go"
        "javascript"
        "json"
        "python"
        "rust"
        "terraform"
        "typescript"
        "yaml"
      ];
      configs = map (lang: "${rules}/${lang}") (
        builtins.filter (lang: builtins.pathExists "${rules}/${lang}") languages
      );
      package = pkgs.opengrep or null;
      exe = if package == null then "opengrep" else lib.getExe package;
      # The reasoned waiver lives on the obligation's policy path; `or` keeps
      # this readable when a host does not load the policy module.
      waived = (config.stdlib.policy.scanners.opengrep.waiver or null) != null;
      failOnFindings = config.tools.opengrep.failOnFindings && !waived;
    in
    {
      git-hooks.hooks.opengrep = {
        enable = true;
        name = "opengrep";
        description = "Static analysis (SAST) with the pinned opengrep rules";
        entry = ''
          ${exe} scan ${lib.optionalString failOnFindings "--error"} --quiet --severity=ERROR \
            ${lib.concatMapStringsSep " " (c: "--config ${lib.escapeShellArg c}") configs} \
            --exclude .devenv --exclude node_modules --exclude .git --exclude .lane
        '';
        # Scans the tree as a whole; findings name their own files.
        pass_filenames = false;
      };
    };
}
