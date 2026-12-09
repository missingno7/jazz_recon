unit U6_3CD7;
{ HARNESS-ONLY stand-in for the not yet reconstructed Jazz unit U6_3CD7 (DS vars 78D4-F46D): only the variables and
  record types used by U4D (animation table, sprite size tables, draw list). Names are PROV. Never part of src/. }
{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}
interface
type
  AnimDef = record
    Hdr: array[0..1] of Byte;
    Next: Byte;
    DX, DY: ShortInt;
    Unk5: Byte;
    Count: Byte;
    Frames: array[0..18] of Byte;
    OffX: array[0..18] of ShortInt;
    OffY: array[0..18] of ShortInt;
  end;
  AnimArr = array[0..128] of AnimDef;
  DrawRec = record
    PosX, PosY, SprNo: Integer;
    Tag1, Tag2: Byte;
  end;
var
  P_78DC: ^AnimArr;
  Gap1: array[1..10174] of Byte;
  B_A09E: array[0..293] of Byte;
  B_A1C4: array[0..293] of Byte;
  Gap2: array[1..8780] of Byte;
  W_C536: Word;
  Gap3: array[1..7246] of Byte;
  I_E186: Integer;
  I_E188: Integer;
  Gap4: array[1..146] of Byte;
  W_E21C: Word;
  Gap5: array[1..53] of Byte;
  B_E253: Byte;
  Gap6: array[1..1046] of Byte;
  A_E66A: array[0..255] of DrawRec;
implementation
end.
