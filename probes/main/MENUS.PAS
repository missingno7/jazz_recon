unit Menus;
{$G+,S-}
interface
procedure MainMenuLoop;
implementation
{ harness only: the initialising units in oracle order, which the real Menus reaches through its uses chain }
uses Crt, Globals, MASI, Vga, MacroJoy, Keyboard, Backgrnd, Game, Approach;
procedure MainMenuLoop; begin end;
begin MainMenuLoop; end.
