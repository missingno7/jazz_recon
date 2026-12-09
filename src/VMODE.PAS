unit VMode;
{ Video mode switching: BIOS text mode 3, VGA mode 13h and the planar (unchained, "mode X") variants of it
  (provisional unit name).

  Registers programmed here (all by port, the BIOS is only used for modes 3 and 13h):
    3C4h/3C5h  sequencer: index 2 = map mask (0Fh = write all four planes), index 4 = memory mode
               (bit 3 = chain-4, bit 2 = sequential access)
    3CEh/3CFh  graphics controller: index 5 = mode (bit 4 = odd/even read), index 6 = miscellaneous (bit 1 = odd/even)
    3D4h/3D5h  CRT controller: 9 = maximum scan line, 11h = vertical retrace end (bit 7 = write protect of 0..7),
               12h = vertical display end, 14h = underline location (bit 6 = doubleword), 17h = mode control
               (bit 6 = byte mode)
    3C8h/3C9h  DAC write index / data (the palette is blanked to black around every mode change)
  A port word write `out dx, ax` stores the index in AL and the value in AH. }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

const
  TextActive: Boolean = True;     { BIOS text mode 3 is the current mode }
const
  ModeKind: Byte = 0;             { 0 text, 1 mode 13h (chained), 2 planar 320-wide mode set by SetModeX/ProgramModeXAlt }
const
  UseUnchain: Boolean = False;    { Turbo (Menus): UnchainMode13, 70 Hz passes; else SetModeX, 59.7 Hz }
const
  UseAltRegs: Boolean = False;    { command line switch VGA ("Compatible VGA mode init"): ProgramModeXAlt }

procedure SetTextMode;
procedure SetMode13;
procedure ProgramModeXAlt;
procedure SetModeX;
procedure UnchainMode13;
procedure SetUpVideoMode;

implementation

uses Crt;

{ Returns to 80x25 text mode 3. Does nothing when text mode is already active. Blanks the palette, enables all planes
  and clears the 64 KB of video memory (so no graphics remain), sets mode 3 through INT 10h, switches the Crt unit
  to direct video writes, clears the text screen to attribute 07h and sets Crt.TextAttr to 07h. }
procedure SetTextMode; assembler;
asm
  cmp TextActive, 1
  je @done
  mov dx, 3C8h
  xor al, al
  out dx, al
  inc dx
  mov cx, 100h
@blank:
  out dx, al
  out dx, al
  out dx, al
  loop @blank
  mov dx, 3C4h
  mov ax, 0F02h
  out dx, ax
  mov es, SegA000
  xor di, di
  mov cx, 7FFFh
  cld
  xor ax, ax
  rep stosw
  mov ax, 3
  int 10h
  mov TextActive, 1
  mov ModeKind, 0
  mov DirectVideo, 1
  mov es, SegB800
  xor di, di
  mov cx, 7D0h
  cld
  mov ax, 700h
  rep stosw
  mov TextAttr, ah
@done:
end;

{ Sets BIOS mode 13h (320x200, 256 colours, chained) with the palette blanked before and after the mode set, then
  CRTC register 9 := 41h. Crt direct video is switched off. ModeKind := 1. }
procedure SetMode13; assembler;
asm
  mov ModeKind, 1
  mov DirectVideo, 0
  mov dx, 3C8h
  xor al, al
  out dx, al
  inc dx
  mov cx, 100h
@blank1:
  out dx, al
  out dx, al
  out dx, al
  loop @blank1
  mov ax, 13h
  int 10h
  mov dx, 3C8h
  xor al, al
  out dx, al
  inc dx
  mov cx, 100h
@blank2:
  out dx, al
  out dx, al
  out dx, al
  loop @blank2
  mov dx, 3D4h
  mov ax, 4109h
  out dx, ax
  mov TextActive, 0
end;

{ Alternative planar mode setup (command line VGA, "compatible"): from mode 13h turns chain-4 off (memory mode 06h),
  selects 256-colour shift mode in the graphics controller (05h := 40h), turns doubleword off (14h := 0), byte mode on
  (17h := E3h), vertical display end 12h := 8Dh, then enables all planes. Does not touch ModeKind. }
procedure ProgramModeXAlt; assembler;
asm
  mov dx, 3C4h
  mov ax, 604h
  out dx, ax
  mov dx, 3CEh
  mov ax, 4005h
  out dx, ax
  mov dx, 3D4h
  mov ax, 14h
  out dx, ax
  mov ax, 0E317h
  out dx, ax
  mov ax, 8D12h
  out dx, ax
  mov dx, 3C4h
  mov ax, 0F02h
  out dx, ax
end;

{ Sets up the planar 320-wide mode from mode 13h by direct register writes: chain-4 off, sequencer reset, CRTC unlocked,
  then a custom vertical timing (CRTC 6, 7, 9, 10h, 11h, 12h, 15h, 16h), doubleword off and byte mode on. UseAltRegs
  selects ProgramModeXAlt instead. ModeKind := 2. Also used for the bonus level before it adjusts the row width.
  Registers 6 and 7 make a frame of 527 lines, so play runs at 59.7 Hz; with ProgramModeXAlt it stays at 70 Hz. }
procedure SetModeX; assembler;
asm
  mov ModeKind, 2
  cmp UseAltRegs, 0
  je @tweak
  call ProgramModeXAlt
  jmp @done
@tweak:
  mov dx, 3C4h
  mov ax, 604h
  out dx, ax
  mov ax, 100h
  out dx, ax
  mov dx, 3C4h
  mov ax, 300h
  out dx, ax
  mov dx, 3D4h
  mov al, 11h
  out dx, al
  inc dx
  in al, dx
  and al, 7Fh
  out dx, al
  dec dx
  mov ax, 0D06h
  out dx, ax
  mov ax, 3E07h
  out dx, ax
  mov ax, 4109h
  out dx, ax
  mov ax, 0CA10h
  out dx, ax
  mov ax, 0AC11h
  out dx, ax
  mov ax, 8D12h
  out dx, ax
  mov ax, 14h
  out dx, ax
  mov ax, 0C715h
  out dx, ax
  mov ax, 616h
  out dx, ax
  mov ax, 0E317h
  out dx, ax
@done:
  mov TextActive, 0
end;

{ Unchains the current mode 13h picture: read-modify-write of the sequencer, graphics controller and CRTC registers
  (chain-4 off and sequential access on, odd/even off, doubleword off, byte mode on), display end 12h := 8Dh; the vertical
  total stays mode 13h's 449 lines (70 Hz). Unlike SetModeX it leaves ModeKind unchanged (so SetUpVideoMode repeats the
  whole sequence on its next call). }
procedure UnchainMode13; assembler;
asm
  cmp UseAltRegs, 0
  je @tweak
  call ProgramModeXAlt
  jmp @done
@tweak:
  mov dx, 3C4h
  mov al, 4
  out dx, al
  mov dx, 3C5h
  in al, dx
  and al, 0F7h
  or al, 4
  out dx, al
  mov dx, 3CEh
  mov al, 5
  out dx, al
  inc dx
  in al, dx
  and al, 0EFh
  out dx, al
  dec dx
  mov al, 6
  out dx, al
  inc dx
  in al, dx
  and al, 0FDh
  out dx, al
  mov dx, 3C4h
  mov ax, 0F02h
  out dx, ax
  mov dx, 3D4h
  mov al, 14h
  out dx, al
  inc dx
  in al, dx
  and al, 0BFh
  out dx, al
  dec dx
  mov al, 17h
  out dx, al
  inc dx
  in al, dx
  or al, 40h
  out dx, al
  mov dx, 3D4h
  mov ax, 8D12h
  out dx, ax
@done:
end;

{ Prepares the game's graphics mode: nothing when ModeKind is already 2, else SetMode13 followed by ProgramModeXAlt
  (UseAltRegs), UnchainMode13 (UseUnchain) or SetModeX; then enables all planes and clears 8000h words of video memory. }
procedure SetUpVideoMode; assembler;
asm
  cmp ModeKind, 2
  je @clear
  call SetMode13
  cmp UseAltRegs, 0
  je @a
  call ProgramModeXAlt
  mov ModeKind, 2
  jmp @regs
@a:
  cmp UseUnchain, 0
  je @b
  call UnchainMode13
  jmp @regs
@b:
  call SetModeX
@regs:
  mov dx, 3C4h
  mov ax, 0F02h
  out dx, ax
  mov es, SegA000
  xor di, di
  xor ax, ax
  mov cx, 8000h
  cld
  rep stosw
@clear:
  mov TextActive, 0
end;

end.
