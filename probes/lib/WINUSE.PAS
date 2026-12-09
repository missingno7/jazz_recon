unit WinUse;
{ Library probe: links the stock WinAPI routines Jazz HH94 links (GlobalAllocPtr, GlobalFreePtr). }
{$G+,S-,R-,Q-,N-}
interface
procedure Exercise;
implementation
uses WinAPI;
procedure Exercise;
var
  P: Pointer;
begin
  P := GlobalAllocPtr(gmem_Moveable, 16);
  GlobalFreePtr(P);
end;
end.
