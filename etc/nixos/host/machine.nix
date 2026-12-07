# This machine's settings.
{ ... }:

{
  networking.hostName = "@HOST@";
  kasasagi.user = "@USER@";
  kasasagi.fullName = "@FULLNAME@";
  kasasagi.hwspec = ./hwspec;
  time.timeZone = "@TIMEZONE@";
  console.keyMap = "@KEYMAP@";
  kasasagi.keyboard = "@LAYOUT@";
  # the release first installed; don't change it
  system.stateVersion = "@STATEVERSION@";
}
