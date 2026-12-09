unit U1C;
{ Timer: replaces the INT 8 handler to run the PIT at a game-chosen rate, counts ticks and chains the original
  handler at its original 18.2 Hz rate (provisional name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

const
  TimerOn: Boolean = False;

procedure TimerInt; interrupt;
procedure StartTimer(Rate: Word);
procedure StopTimer;

var
  Ticks: Longint;
  ChainCount: Word;
  SubSecond, TimeLeft, SavedTimeLeft, SavedSubSecond: Integer;
  Accum, Period: Longint;
  OldInt8: Pointer;

implementation

uses Dos, U6B, U6_3CD7, MASI;

type
  Proc = procedure;

procedure TimerInt;
var
  Dummy: Integer; { keeps frame size }
begin
  Inc(Ticks);
  if SoundReady and SongPlaying then DrvFn04;
  Dec(SubSecond);
  if SubSecond <= 0 then
  begin
    Dec(TimeLeft);
    SubSecond := 69;
  end;
  Inc(Accum, 1000);
  if Accum >= Period then
  begin
    Inc(ChainCount);
    Dec(Accum, Period);
    asm pushf end;
    Proc(OldInt8);
  end
  else
    Port[$20] := $20;
end;


procedure StartTimer(Rate: Word);
var
  Divisor: Word;
begin
  if not TimerOn then
  begin
    Ticks := 0;
    GetIntVec(8, OldInt8);
    asm cli end;
    Divisor := 1193180 div Rate;
    Accum := 0;
    Period := 65536000 div Divisor;
    Port[$43] := $36;
    Port[$40] := Lo(Divisor);
    Port[$40] := Hi(Divisor);
    SetIntVec(8, @TimerInt);
    asm sti end;
    TimerOn := True;
  end;
end;

procedure StopTimer;
begin
  if TimerOn then
  begin
    asm cli end;
    SetIntVec(8, OldInt8);
    Port[$43] := $36;
    Port[$40] := 0;
    Port[$40] := 0;
    asm sti end;
    TimerOn := False;
  end;
end;

end.
