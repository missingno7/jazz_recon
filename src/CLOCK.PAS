unit Clock;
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

uses Dos, Audio, Globals, MASI;

type
  Proc = procedure;

{ Timer interrupt (IRQ 0, 70 Hz after StartTimer($46)): counts Ticks, runs the music driver step while a song plays under
  the interrupt (SongPlaying; during a level the main loop steps it once per frame instead), counts SubSecond down
  from 69 and decrements TimeLeft each time it reaches 0 (so a "second" is 69 ticks), and chains the BIOS handler at
  its original rate: Accum gains 1000 per tick and the BIOS handler runs (and sends the EOI) when it reaches Period,
  that is 3.84 ticks at 70 Hz = 18.2 Hz. Otherwise it acknowledges the interrupt itself. }
procedure TimerInt;
var
  Dummy: Integer; { keeps frame size }
begin
  Inc(Ticks);
  if SoundReady and SongPlaying then PollMusic;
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


{ Programs PIT channel 0 (mode 3, divisor 1193180 div Rate) and installs TimerInt. Rate is in Hz ($46 = 70). }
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

{ Restores the BIOS handler and the PIT divisor 0 (18.2 Hz). }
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
