unit U7B;
{ Video mode switching: BIOS text mode 3 and VGA mode 13h / unchained mode X register setups (provisional name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

const
  TextActive: Boolean = True;
const
  ModeKind: Byte = 0;
const
  UseUnchain: Boolean = False;
const
  UseAltRegs: Boolean = False;

procedure SetTextMode;
procedure SetMode13;
procedure ProgramModeXAlt;
procedure SetModeX;
procedure UnchainMode13;
procedure SetUpVideoMode;

implementation

uses Crt;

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
