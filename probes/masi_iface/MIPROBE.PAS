{ Harness-only probe (never source): one procedure per MASI entry, shaped like one Jazz call site, to show the
  push sequence before the far call.  Built by build/workers/masi_iface/probe.py, compared by cmpsite.py. }
{$G+,X+}
program MiProbe;

uses MASI;

var
  Hnd: array[0..40] of Word;
  Cur: Word;
  FlagA, FlagB, VolA, VolB: Byte;
  RecA: array[0..95] of Byte;
  RecB: array[0..95] of Byte;
  Smps: array[0..7] of array[0..95] of Byte;
  Err: Integer;

procedure S33FC;  { 6:37B7 }
begin
  Err := StartPsm(RecA, RecB);
end;

procedure S3503;  { 3:54D5.. }
begin
  if FlagB <> 0 then DrvFn08;
end;

procedure S355C(I: Integer);  { 6:33AD..33BC }
begin
  DrvFn12(Smps[I]);
end;

procedure S359D;  { 6:33A3..33AD }
begin
  DrvFn15(Hnd[Cur]);
end;

procedure S35D4;  { 6:3444..3450 }
begin
  DrvFn17(Hnd[Cur], Word(-$7F));
end;

procedure S364A;  { 3:53B7..53C5 }
begin
  if FlagA <> 0 then DrvFn04;
end;

procedure S365E;  { 6:2D10..2D15 }
begin
  DrvFn05($10, $C0);
end;

procedure S367B;  { 5:348B..3498 }
begin
  if FlagB <> 0 then DrvFn06(VolA);
end;

procedure S3716;  { 2:62F0 / 62F9..62FF }
begin
  if VolB = 0 then DrvFn26(1) else DrvFn26(VolB);
end;

procedure S3730;  { 2:6355..6364 }
begin
  if VolA = 0 then DrvFn27(1) else DrvFn27(VolA);
end;

procedure S374A;
begin
  DrvFn28;
end;

begin
  S33FC; S3503; S355C(1); S359D; S35D4; S364A; S365E; S367B; S3716; S3730; S374A;
end.
