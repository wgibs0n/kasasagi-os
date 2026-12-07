# What a machine tells the OS about itself (set in its machine.nix).
{ config, lib, ... }:

{
  options.kasasagi = {
    user = lib.mkOption {
      type = lib.types.str;
      description = "The desktop's user.";
    };
    fullName = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "The user's full name.";
    };
    dotfiles = lib.mkOption {
      type = lib.types.str;
      default = "/home/${config.kasasagi.user}/Workbench/kasasagi-os";
      defaultText = lib.literalExpression ''"/home/''${config.kasasagi.user}/Workbench/kasasagi-os"'';
      description = "The dotfiles checkout.";
    };
    keyboard = lib.mkOption {
      type = lib.types.str;
      default = "us";
      example = "us,latam";
      description = "The desktop's X keyboard layouts, comma-separated; the first is the default (greeter, lock screen, sudo).";
    };
    hwspec = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "A /proc snapshot for the boot splash (hwspec.sh).";
    };
  };
}
