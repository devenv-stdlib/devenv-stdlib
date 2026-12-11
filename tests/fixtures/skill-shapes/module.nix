# A skill declaration file is not a devenv module.
{ config, ... }:
{
  options.demo.enable = config.lib.mkEnableOption "demo";
}
