# hegel-rust is a Rust-language tool that installs nothing: the project pulls
# the hegeltest crate, and the tool only requires the hegel skill.
{ stdlib, ... }:
let
  skills = stdlib.skills.specs (stdlib.discover [ <devenv4monorepo/skills> ]);
  refs = stdlib.skills.refsFromSpecs skills;
  discovered = stdlib.mkTool.specsWith { skills = refs; } [
    <devenv4monorepo/tools/lang/rust/hegel.nix>
  ];
  hegel = builtins.head discovered;
in
{
  testStdlibHegelRustIsProjectTool = {
    expr = {
      inherit (hegel.spec)
        category
        defaultEnable
        path
        requiresSkills
        ;
      inherit (hegel.spec.install) kind;
    };
    expected = {
      category = "lang.rust";
      defaultEnable = false;
      kind = "project";
      path = [
        "rust"
        "hegel-rust"
      ];
      requiresSkills = [ "hegel" ];
    };
  };
}
