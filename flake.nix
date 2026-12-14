{
  description = "Make manually launched Freebuff sessions visible to Herdr with live agent status";

  outputs = { self }: {
    homeManagerModules.default = ./home-manager.nix;
    homeManagerModules.herdr-freebuff-auto = ./home-manager.nix;
  };
}
