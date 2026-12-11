# sem: semantic version control (entity-level diffs, blame, impact).
# Enabled by presets.vcs.sem. Agents should reach for it before raw git when
# asking "what does this change touch" or "what should a human review".
{ lib, stdlib, ... }:
let
  release = stdlib.binary.fromGithubRelease {
    pname = "sem";
    version = "0.30.1";
    owner = "Ataraxy-Labs";
    repo = "sem";
    archives = {
      x86_64-linux = {
        archive = "sem-linux-x86_64.tar.gz";
        hash = "sha256-pnOoRI0kKU6mPCo2bbxCW+62O3ZTMiCU9rTUNFQG/7k=";
      };
    };
    meta = {
      description = "Semantic version control: entity-level diffs, blame and impact";
      homepage = "https://github.com/Ataraxy-Labs/sem";
      license = lib.licenses.asl20;
    };
  };
in
{
  name = "sem";
  category = "vcs";
  description = "semantic diffs, blame and impact analysis over git history";
  install = {
    kind = "binary";
    package = release;
  };
}
