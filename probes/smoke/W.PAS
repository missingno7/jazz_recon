program W;
uses WinAPI;
var P: Pointer;
begin
  P := GlobalAllocPtr(gmem_Moveable, 10);
end.
