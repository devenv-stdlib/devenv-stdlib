# tuist wraps cargo for build and test insights (languages.rust.enable): it
# runs the real cargo and records the run. Select it with
# presets.rust.tuist.enable = true;. Do not enable together with
# presets.cache.mr-boxington (obligation cache.tuist-mr-boxington-exclusive).
{ tools, ... }:
{
  path = [
    "rust"
    "tuist"
  ];
  description = "Tuist build and test insights when Rust is available.";
  when = cfg: (cfg.languages.rust or { }).enable or false;
  tools = [ tools.rust.tuist ];
}
