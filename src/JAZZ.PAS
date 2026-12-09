program Jazz;
{$D Game System by Digital Dimensions fax:+31-10-4667327, cserve:74101,1577}
{ Jazz Jackrabbit, Holiday Hare 1994 (v1.3): main program. The program block is the initialisation of every
  unit in dependency order, then InitJazz (startup unit) and the main menu loop. }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

uses Menus, Loader;

begin
  InitJazz;
  MainMenuLoop;
end.
