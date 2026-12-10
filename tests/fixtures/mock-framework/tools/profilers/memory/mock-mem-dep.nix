# Depends on mock-mem to exercise dependsOn in discover/meta and the loader.
{
  name = "mock-mem-dep";
  category = "profilers.memory";
  install = {
    kind = "nix";
    attr = "hello";
  };
  dependsOn = [ "mock-mem" ];
}
