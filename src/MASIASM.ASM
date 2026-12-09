; MASIASM.ASM - Generic MASI Interface Routines v1.14a, assembler part of the MASI unit.
;
; Driver interface: the loaded MASI driver exports two far entry points (DrvEntry, DrvEntry2);
; every request passes its function number in BX.  The stubs below switch DS to this code
; segment through the code alias selector (protected mode) so the driver finds its variables.
;
; Build: TASM /ml MASIASM.ASM  (the banner carries the assembly date and time).

	jumps
	ideal
	model	large,pascal
	P386

macro	CodeDS
	mov	ax,[cs:CodeAlias]
	mov	ds,ax
endm

	codeseg
	assume	ds:@code

	public	SetCodeAlias, DeltaDecode, DriverSetup, DrvFn01
	public	GetDriverMode, GetDriverResult2, GetVersion, GetDriverInfo, GetDriverEntry, GetVoiceRec, StartPsm
	public	DrvFn08, DrvFn09, DrvFn10, DrvFn18, DrvFn12, DrvFn13, DrvFn15, DrvFn16
	public	DrvFn17, DrvFn19, DrvFn20, DrvFn02, DrvFn03, DrvFn04, DrvFn05, DrvFn06
	public	DrvFn21, DrvFn22, DrvFn23, DrvFn24, DrvFn25, DrvFn26, DrvFn27, DrvFn28
	public	GetDriverStatus

MasiBanner	db	"Generic MASI Interface Routines v1.14a",0
		db	"Copyright 1992,93,94 Joshua C. Jensen",0
		db	"Compiled on: ",??date," ",??time,0

Var3255		dd	0
DrvEntry	dd	0
DrvEntry2	dd	0
Var3261		dd	0
Var3265		dw	0
Var3267		dd	0
Var326B		dw	0
Var326D		dd	0
Var3271		dw	0
CodeAlias	dw	0

proc	SetCodeAlias
	arg	Alias:dword
	uses	ds
	mov	eax,[Alias]
	mov	ds,ax
	mov	[CodeAlias],ax
	ret
endp	SetCodeAlias

proc	DeltaDecode
	arg	Buf:dword, Count:dword, SelInc:word
	uses	ds,es
	lds	si,[Buf]
	les	di,[Buf]
	mov	bx,8000h
	xor	ah,ah
	mov	ecx,[Count]
@@Next:
	lodsb
	add	al,ah
	mov	ah,al
	mov	[es:di],al
	add	di,1
	jnc	@@SameSel
	mov	bx,es
	add	bx,[SelInc]
	mov	ds,bx
	mov	es,bx
@@SameSel:
	dec	ecx
	jnz	@@Next
	ret
endp	DeltaDecode

proc	DriverSetup
	arg	A1:dword, A2:word, A3:word, A4:word, A5:word
	uses	ds
	CodeDS
	mov	ax,[A3]
	mov	es,ax
	mov	di,[es:28h]
	mov	[word DrvEntry],di
	mov	ax,[A2]
	mov	[word DrvEntry+2],ax
	mov	[es:48h],ax
	mov	ax,[A3]
	mov	[es:4Ch],ax
	mov	ax,[A4]
	mov	bx,[A5]
	shl	eax,16
	shl	ebx,16
	mov	[DrvEntry2],eax
	mov	[Var3261],eax
	mov	[Var3255],ebx
	mov	[Var326D],ebx
	mov	ax,[A5]
	mov	es,ax
	mov	[es:4Ch],ax
	mov	ax,[A4]
	mov	[es:48h],ax
	mov	ax,[es:28h]
	mov	[word DrvEntry2],ax
	mov	ax,[es:2Ch]
	mov	[word Var3261],ax
	mov	ax,[es:50h]
	mov	[word Var3255],ax
	mov	ax,[es:54h]
	mov	[Var3271],ax
	mov	ax,[es:58h]
	mov	[word Var326D],ax
	mov	bx,0
	mov	dx,[A2]
	shl	edx,16
	call	[DrvEntry2]
	mov	eax,[Var3261]
	mov	ecx,[Var3255]
	mov	esi,[A1]
	mov	bx,0
	call	[DrvEntry]
	mov	[Var3265],si
	mov	[Var3267],edi
	mov	[Var326B],ax
	mov	ax,[Var3265]
	ret
endp	DriverSetup

proc	DrvFn01
	uses	ds
	CodeDS
	mov	bx,1
	call	[DrvEntry]
	ret
endp	DrvFn01

proc	GetDriverMode
	mov	ax,[cs:Var3265]
	ret
endp	GetDriverMode

proc	GetDriverResult2
	mov	ax,[word cs:Var3267]
	mov	dx,[word cs:Var3267+2]
	ret
endp	GetDriverResult2

proc	GetVersion
	mov	ax,114Ah
	ret
endp	GetVersion

proc	GetDriverInfo
	mov	ax,[word cs:Var3255]
	mov	dx,[word cs:Var3255+2]
	ret
endp	GetDriverInfo

proc	GetDriverEntry
	mov	ax,[word cs:DrvEntry]
	mov	dx,[word cs:DrvEntry+2]
	ret
endp	GetDriverEntry

proc	GetVoiceRec
	arg	Index:word
	mov	ax,[cs:Var3271]
	mul	[Index]
	mov	bx,[word cs:Var326D]
	add	bx,ax
	mov	ax,bx
	mov	dx,[word cs:Var326D+2]
	ret
endp	GetVoiceRec

ListHead	dd	0

proc	P9_33C8	near
	mov	[word ListHead],di
	mov	[word ListHead+2],es
@@Compare:
	cmp	eax,[es:di+4]
	jne	@@NextNode
	cmp	ecx,[es:di+8]
	jne	@@NextNode
@@Found:
	add	di,4
	mov	ax,es
	shl	eax,16
	mov	ax,di
	ret
@@NextNode:
	cmp	[dword es:di],0
	jne	@@Link
	les	di,[ListHead]
	jmp	@@Found
@@Link:
	les	di,[es:di]
	jmp	@@Compare
endp	P9_33C8

proc	StartPsm
	arg	Rec:dword, Key:dword
	uses	ds,es
	CodeDS
	mov	bx,8
	call	[DrvEntry]
	les	di,[Key]
	mov	eax,[es:di]
	mov	ecx,[es:di+4]
	les	di,[Rec]
	les	di,[es:di+18h]
	call	P9_33C8
	mov	dx,[es:di+10h]
	mov	ebx,[es:di+16h]
	les	di,[es:di+16h]
	add	di,4
	mov	cx,[es:di]
	les	di,[cs:Var3255]
	mov	[es:di+8],eax
	mov	[es:di+18h],ebx
	mov	[es:di+4],dx
	mov	[dword es:di+48h],0
	lds	si,[Rec]
	mov	eax,[si+20h]
	mov	[es:di+10h],eax
	mov	eax,[si+24h]
	mov	[es:di+14h],eax
	mov	eax,[si+1Ch]
	mov	[es:di+0Ch],eax
	mov	[byte es:di+2Ah],1
	mov	[byte es:di+29h],0
	mov	[dword es:di+20h],0FFFFFFFFh
	mov	[dword es:di+24h],0
	mov	[byte es:di+34h],0
	mov	[byte es:di+35h],0
	mov	[dword es:di+3Ch],0
	mov	[byte es:di+36h],0
	mov	[dword es:di+40h],0
	mov	[byte es:di+37h],0
	mov	[byte es:di+38h],0
	mov	[dword es:di+44h],0
	CodeDS
	mov	eax,[es:di+8]
	mov	ecx,[es:di+54h]
	mov	bx,1
	call	[DrvEntry2]
	mov	[es:di+4Ch],eax
	mov	bx,4
	call	[DrvEntry2]
	CodeDS
	mov	bx,7
	call	[DrvEntry]
	xor	ax,ax
	ret
@@Fail:
	mov	ax,1
	ret
endp	StartPsm

proc	DrvFn08
	uses	ds
	CodeDS
	mov	bx,8
	call	[DrvEntry]
	ret
endp	DrvFn08

proc	DrvFn09
	arg	A:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	bx,9
	call	[DrvEntry]
	ret
endp	DrvFn09

proc	DrvFn10
	uses	ds
	CodeDS
	mov	bx,10
	call	[DrvEntry]
	ret
endp	DrvFn10

proc	DrvFn18
	arg	A:dword, B:dword
	uses	ds
	CodeDS
	mov	eax,[B]
	mov	ecx,[A]
	mov	bx,18
	call	[DrvEntry]
	ret
endp	DrvFn18

proc	DrvFn12
	arg	A:dword
	uses	ds
	CodeDS
	xor	eax,eax
	mov	ecx,[A]
	mov	dx,1
	mov	bx,12
	call	[DrvEntry]
	xor	ah,ah
	ret
endp	DrvFn12

proc	DrvFn13
	arg	A:word, B:dword
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	ecx,[B]
	mov	bx,13
	call	[DrvEntry]
	ret
endp	DrvFn13

proc	DrvFn15
	arg	A:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	bx,15
	call	[DrvEntry]
	ret
endp	DrvFn15

proc	DrvFn16
	arg	A:word, B:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	cx,[B]
	mov	bx,16
	call	[DrvEntry]
	ret
endp	DrvFn16

proc	DrvFn17
	arg	A:word, B:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	cx,[B]
	mov	bx,17
	call	[DrvEntry]
	ret
endp	DrvFn17

proc	DrvFn19
	arg	A:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	bx,19
	call	[DrvEntry]
	xor	ah,ah
	ret
endp	DrvFn19

proc	DrvFn20
	arg	A:word, B:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	cx,[B]
	mov	bx,20
	call	[DrvEntry]
	ret
endp	DrvFn20

proc	DrvFn02
	uses	ds
	CodeDS
	mov	bx,2
	call	[DrvEntry]
	ret
endp	DrvFn02

proc	DrvFn03
	uses	ds
	CodeDS
	mov	bx,3
	call	[DrvEntry]
	ret
endp	DrvFn03

proc	DrvFn04
	uses	ds
	CodeDS
	pushad
	mov	bx,4
	call	[DrvEntry]
	popad
	ret
endp	DrvFn04

proc	DrvFn05
	arg	A:word, B:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	cx,[B]
	mov	bx,5
	call	[DrvEntry]
	ret
endp	DrvFn05

proc	DrvFn06
	arg	A:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	bx,6
	call	[DrvEntry]
	ret
endp	DrvFn06

proc	DrvFn21
	uses	ds
	CodeDS
	mov	bx,21
	call	[DrvEntry]
	ret
endp	DrvFn21

proc	DrvFn22
	uses	ds
	CodeDS
	mov	bx,22
	call	[DrvEntry]
	mov	ax,cx
	shr	ecx,16
	mov	dx,cx
	ret
endp	DrvFn22

proc	DrvFn23
	arg	A:dword
	uses	ds
	CodeDS
	mov	ecx,[A]
	mov	bx,23
	call	[DrvEntry]
	mov	edx,eax
	shr	edx,16
	ret
endp	DrvFn23

proc	DrvFn24
	arg	A:dword, B:dword
	uses	ds
	CodeDS
	mov	ecx,[B]
	mov	eax,[A]
	mov	bx,24
	call	[DrvEntry]
	ret
endp	DrvFn24

proc	DrvFn25
	uses	ds
	CodeDS
	mov	bx,25
	call	[DrvEntry]
	mov	ax,cx
	shr	ecx,16
	mov	dx,cx
	ret
endp	DrvFn25

proc	DrvFn26
	arg	A:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	bx,26
	call	[DrvEntry]
	ret
endp	DrvFn26

proc	DrvFn27
	arg	A:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	bx,27
	call	[DrvEntry]
	ret
endp	DrvFn27

proc	DrvFn28
	uses	ds
	CodeDS
	mov	bx,28
	call	[DrvEntry]
	ret
endp	DrvFn28

proc	GetDriverStatus
	mov	ax,[cs:Var326B]
	ret
endp	GetDriverStatus

	end
