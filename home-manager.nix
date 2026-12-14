{ config, lib, ... }:
let
  cfg = config.programs.herdr-freebuff-auto;
in
{
  options.programs.herdr-freebuff-auto = {
    enable = lib.mkEnableOption "the Freebuff auto-registration hook for Herdr";
  };

  config = lib.mkIf cfg.enable {
    programs.bash.enable = true;
    programs.bash.initExtra = lib.mkAfter ''
      . ${./freebuff-herdr.bash}
    '';
  };
}
