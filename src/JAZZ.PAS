program Jazz;
{$D Game System by Digital Dimensions fax:+31-10-4667327, cserve:74101,1577}
{ Jazz Jackrabbit, Holiday Hare 1994 (v1.3): main program. The program block is the initialisation of every
  unit in dependency order, then InitJazz (startup unit) and the main menu loop. }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

uses Crt, U1A, U6_3CD7, MASI, U6_2CB1, U7_38A2, U7_3530, U6_0994, U5, U4, U2;

begin
  InitJazz;
  MainMenuLoop;
end.
