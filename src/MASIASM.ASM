; MASIASM.ASM - Generic MASI Interface Routines v1.14a (Joshua C. Jensen), the assembler part of the MASI unit.
;
; How the pieces fit.  JAZZ loads two driver modules into DOS-addressable memory and hands them to DriverSetup:
;   MLPR      MDRV000D.MUS  "16-bit Protected Mode MASI Line Processing Routines": the song player.  It owns the
;                           player state record (PlayerState, TMasiInfo) and 32 voice records (VoiceTable).
;   card      MDRV00nD.MUS  one per sound card, named by SOUNDCRD.INF: the hardware driver (PC speaker, Sound
;                           Blaster series, Gravis Ultrasound, Pro Audio Spectrum).
; Both modules have the same shape: a header whose word at +28h is the offset of a far-callable dispatcher.  Every
; request passes its function number in BX (0 = initialise, 1 = shut down, 2..28 see the stubs below) and the
; arguments in AX/CX/DX/ESI.  CardEntry is the card's dispatcher, MlprEntry the player's; the Drv stubs below
; call the card.  Protected mode: the modules are reached through code-alias selectors, so every stub first loads
; DS from CodeAlias (this object's own alias, set by SetCodeAlias) because the driver addresses its variables
; through DS.
;
; Build: TASM /ml /m MASIASM.ASM  (the banner carries the assembly date and time; tools/build_full.py fixes the clock).

	jumps
	ideal
	model	large,pascal
	P386

; DS := the alias selector of this code segment (the stubs' variables live here).
macro	CodeDS
	mov	ax,[cs:CodeAlias]
	mov	ds,ax
endm

	codeseg
	assume	ds:@code

	public	SetCodeAlias, DeltaDecode, DriverSetup, ShutdownDriver
	public	GetDriverMode, GetDriverResult2, GetVersion, GetDriverInfo, GetDriverEntry, GetVoiceRec, StartPsm
	public	StopSong, PauseSong, ResumeSong, UploadSample, PlaySample, StartVoice, StopVoice, SetVoiceVolume
	public	SetVoicePan, VoiceActive, SetVoiceRate, OutputOn, OutputOff, PollMusic, SetMixer, SetTempo
	public	InitCardHeap, LargestCardBlock, AllocCardMem, FreeCardMem, FreeCardTotal, SetMusicVolume, SetSfxVolume, StopAllVoices
	public	GetDriverStatus

MasiBanner	db	"Generic MASI Interface Routines v1.14a",0
		db	"Copyright 1992,93,94 Joshua C. Jensen",0
		db	"Compiled on: ",??date," ",??time,0

; Code-segment variables, set by DriverSetup and read by the stubs.
PlayerState	dd	0	; far pointer to the MLPR player state record (TMasiInfo, 5Ch bytes at MLPR+160h)
CardEntry	dd	0	; far entry of the card module (alias selector : offset from card header +28h)
MlprEntry	dd	0	; far entry of the MLPR module (offset from MLPR header +28h)
MlprHook	dd	0	; far pointer to MLPR header +2Ch (the song tick: the card driver calls it; passed in EAX at init)
CardMode	dw	0	; card class returned in SI by card function 0: 0 PC speaker, 1 DMA digital, 2 Gravis Ultrasound
CardResult2	dd	0	; EDI returned by card function 0
CardStatus	dw	0	; AX returned by card function 0 (Sound Blaster: DSP version)
VoiceTable	dd	0	; far pointer to the 32 voice records of the MLPR module (MLPR header +58h)
VoiceSize	dw	0	; size of one voice record (MLPR header +54h, 24h bytes)
CodeAlias	dw	0	; code-alias selector of this segment (SetCodeAlias)

; SetCodeAlias(Alias): remembers the alias selector and makes it DS (protected mode only).
proc	SetCodeAlias
	arg	Alias:dword
	uses	ds
	mov	eax,[Alias]
	mov	ds,ax
	mov	[CodeAlias],ax
	ret
endp	SetCodeAlias

; DeltaDecode(var Buf; Count: Longint; SelInc: Word): converts a delta-coded 8-bit sample in place (running sum of the
; bytes, modulo 256).  Crosses 64 KB segment boundaries by adding SelInc to the selector (Windows/DPMI SelectorInc).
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

; DriverSetup(var Cfg; CardAlias, CardSeg, MlprAlias, MlprSeg: Word): Integer.  Wires up the two modules:
;   1. CardEntry := CardAlias : [CardSeg:28h]; the card header's +48h/+4Ch receive its own alias and data selector.
;   2. MlprEntry := MlprAlias : [MlprSeg:28h], MlprHook := MlprAlias : [+2Ch], PlayerState := MlprSeg : [+50h],
;      VoiceSize := [+54h], VoiceTable := MlprSeg : [+58h]; the MLPR header gets its selectors at +48h/+4Ch too.
;   3. MLPR function 0 (EDX = card alias : 0) initialises the player; then card function 0 (EAX = MlprHook,
;      ECX = PlayerState, ESI = Cfg) initialises the hardware and returns SI = card class, EDI, AX = status.
; Returns the card class (also CardMode).
proc	DriverSetup
	arg	A1:dword, A2:word, A3:word, A4:word, A5:word
	uses	ds
	CodeDS
	mov	ax,[A3]
	mov	es,ax
	mov	di,[es:28h]
	mov	[word CardEntry],di
	mov	ax,[A2]
	mov	[word CardEntry+2],ax
	mov	[es:48h],ax
	mov	ax,[A3]
	mov	[es:4Ch],ax
	mov	ax,[A4]
	mov	bx,[A5]
	shl	eax,16
	shl	ebx,16
	mov	[MlprEntry],eax
	mov	[MlprHook],eax
	mov	[PlayerState],ebx
	mov	[VoiceTable],ebx
	mov	ax,[A5]
	mov	es,ax
	mov	[es:4Ch],ax
	mov	ax,[A4]
	mov	[es:48h],ax
	mov	ax,[es:28h]
	mov	[word MlprEntry],ax
	mov	ax,[es:2Ch]
	mov	[word MlprHook],ax
	mov	ax,[es:50h]
	mov	[word PlayerState],ax
	mov	ax,[es:54h]
	mov	[VoiceSize],ax
	mov	ax,[es:58h]
	mov	[word VoiceTable],ax
	mov	bx,0
	mov	dx,[A2]
	shl	edx,16
	call	[MlprEntry]
	mov	eax,[MlprHook]
	mov	ecx,[PlayerState]
	mov	esi,[A1]
	mov	bx,0
	call	[CardEntry]
	mov	[CardMode],si
	mov	[CardResult2],edi
	mov	[CardStatus],ax
	mov	ax,[CardMode]
	ret
endp	DriverSetup

; Card function 1: shuts the hardware driver down.
proc	ShutdownDriver
	uses	ds
	CodeDS
	mov	bx,1
	call	[CardEntry]
	ret
endp	ShutdownDriver

; GetDriverMode: Word - card class: 0 PC speaker, 1 DMA digital card (Sound Blaster, Pro Audio Spectrum), 2 Gravis Ultrasound.
proc	GetDriverMode
	mov	ax,[cs:CardMode]
	ret
endp	GetDriverMode

; GetDriverResult2: Longint - EDI returned by card initialisation.
proc	GetDriverResult2
	mov	ax,[word cs:CardResult2]
	mov	dx,[word cs:CardResult2+2]
	ret
endp	GetDriverResult2

; GetVersion: Word - the library version, 114Ah (v1.14a).
proc	GetVersion
	mov	ax,114Ah
	ret
endp	GetVersion

; GetDriverInfo: PMasiInfo - the MLPR player state record.
proc	GetDriverInfo
	mov	ax,[word cs:PlayerState]
	mov	dx,[word cs:PlayerState+2]
	ret
endp	GetDriverInfo

; GetDriverEntry: Pointer - far entry of the card dispatcher.
proc	GetDriverEntry
	mov	ax,[word cs:CardEntry]
	mov	dx,[word cs:CardEntry+2]
	ret
endp	GetDriverEntry

; GetVoiceRec(Index: Word): Pointer - address of voice record Index (VoiceTable + Index * VoiceSize).
proc	GetVoiceRec
	arg	Index:word
	mov	ax,[cs:VoiceSize]
	mul	[Index]
	mov	bx,[word cs:VoiceTable]
	add	bx,ax
	mov	ax,bx
	mov	dx,[word cs:VoiceTable+2]
	ret
endp	GetVoiceRec

ChainHead	dd	0	; first node of the list being searched by FindSongNode

; FindSongNode (near; ES:DI = first node of a song list, EAX/ECX = the 8-character name): walks the list linked
; through the first dword of each node and returns EAX = pointer to the node's song data (node + 4) with the name
; at +4..+0Bh.  When no node matches it returns the first node (the head), so a bad name starts the first song.
proc	FindSongNode	near
	mov	[word ChainHead],di
	mov	[word ChainHead+2],es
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
	les	di,[ChainHead]
	jmp	@@Found
@@Link:
	les	di,[es:di]
	jmp	@@Compare
endp	FindSongNode

; StartPsm(var Rec: TMasiSong; var Key): Integer.  Starts the song whose 8-character name is at Key: stops the
; current song (card function 8), finds the song node in Rec.Songs (FindSongNode), fills the player state record
; (song data, channel count, OPL data, sample and pattern tables, work area, playback fields cleared), has MLPR
; start it (MLPR functions 1 and 4) and starts the card (card function 7).  Always returns 0 (the `Fail` path
; that returns 1 is never jumped to).
proc	StartPsm
	arg	Rec:dword, Key:dword
	uses	ds,es
	CodeDS
	mov	bx,8
	call	[CardEntry]
	les	di,[Key]
	mov	eax,[es:di]
	mov	ecx,[es:di+4]
	les	di,[Rec]
	les	di,[es:di+18h]
	call	FindSongNode
	mov	dx,[es:di+10h]
	mov	ebx,[es:di+16h]
	les	di,[es:di+16h]
	add	di,4
	mov	cx,[es:di]
	les	di,[cs:PlayerState]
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
	call	[MlprEntry]
	mov	[es:di+4Ch],eax
	mov	bx,4
	call	[MlprEntry]
	CodeDS
	mov	bx,7
	call	[CardEntry]
	xor	ax,ax
	ret
@@Fail:
	mov	ax,1
	ret
endp	StartPsm

; Card function 8: stops the song.
proc	StopSong
	uses	ds
	CodeDS
	mov	bx,8
	call	[CardEntry]
	ret
endp	StopSong

; Card function 9 (unused by Jazz): AX := A.
proc	PauseSong
	arg	A:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	bx,9
	call	[CardEntry]
	ret
endp	PauseSong

; Card function 10 (unused by Jazz).
proc	ResumeSong
	uses	ds
	CodeDS
	mov	bx,10
	call	[CardEntry]
	ret
endp	ResumeSong

; Card function 18 (A = sample record, B = sample data): hands a loaded sample to the card (EAX = B, ECX = A).
proc	UploadSample
	arg	A:dword, B:dword
	uses	ds
	CodeDS
	mov	eax,[B]
	mov	ecx,[A]
	mov	bx,18
	call	[CardEntry]
	ret
endp	UploadSample

; Card function 12: starts playing the sample record A (ECX) once; returns the voice handle (AL).
proc	PlaySample
	arg	A:dword
	uses	ds
	CodeDS
	xor	eax,eax
	mov	ecx,[A]
	mov	dx,1
	mov	bx,12
	call	[CardEntry]
	xor	ah,ah
	ret
endp	PlaySample

; Card function 13 (unused by Jazz).
proc	StartVoice
	arg	A:word, B:dword
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	ecx,[B]
	mov	bx,13
	call	[CardEntry]
	ret
endp	StartVoice

; Card function 15: stops the voice with handle A (AX).
proc	StopVoice
	arg	A:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	bx,15
	call	[CardEntry]
	ret
endp	StopVoice

; Card function 16 (unused by Jazz).
proc	SetVoiceVolume
	arg	A:word, B:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	cx,[B]
	mov	bx,16
	call	[CardEntry]
	ret
endp	SetVoiceVolume

; Card function 17: sets voice A (AX) stereo position B (CX, -127 .. +127, negative = left).
proc	SetVoicePan
	arg	A:word, B:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	cx,[B]
	mov	bx,17
	call	[CardEntry]
	ret
endp	SetVoicePan

; Card function 19 (unused by Jazz), returns AL.
proc	VoiceActive
	arg	A:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	bx,19
	call	[CardEntry]
	xor	ah,ah
	ret
endp	VoiceActive

; Card function 20 (unused by Jazz).
proc	SetVoiceRate
	arg	A:word, B:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	cx,[B]
	mov	bx,20
	call	[CardEntry]
	ret
endp	SetVoiceRate

; Card function 2 (unused by Jazz).
proc	OutputOn
	uses	ds
	CodeDS
	mov	bx,2
	call	[CardEntry]
	ret
endp	OutputOn

; Card function 3 (unused by Jazz).
proc	OutputOff
	uses	ds
	CodeDS
	mov	bx,3
	call	[CardEntry]
	ret
endp	OutputOff

; Card function 4: refills the sound buffer, in which the song advances by the card's own clock;
; called by the main loop, the INT 8 handler and the fades.
proc	PollMusic
	uses	ds
	CodeDS
	pushad
	mov	bx,4
	call	[CardEntry]
	popad
	ret
endp	PollMusic

; Card function 5(A: AX, B: CX): voice setup, see SetVoicesGame/SetVoicesMenu (A = voice count, B = C0h).
proc	SetMixer
	arg	A:word, B:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	cx,[B]
	mov	bx,5
	call	[CardEntry]
	ret
endp	SetMixer

; Card function 6: sets the song tempo to A (AX; 7Dh = 125 normal, A0h = 160 fast).
proc	SetTempo
	arg	A:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	bx,6
	call	[CardEntry]
	ret
endp	SetTempo

; Card function 21: called once at the end of InitDriver.
proc	InitCardHeap
	uses	ds
	CodeDS
	mov	bx,21
	call	[CardEntry]
	ret
endp	InitCardHeap

; Card function 22 (unused by Jazz): returns a Longint (CX).
proc	LargestCardBlock
	uses	ds
	CodeDS
	mov	bx,22
	call	[CardEntry]
	mov	ax,cx
	shr	ecx,16
	mov	dx,cx
	ret
endp	LargestCardBlock

; Card function 23(Len: Longint): allocates Len bytes of card memory; returns the handle, -1 when out of memory.
proc	AllocCardMem
	arg	A:dword
	uses	ds
	CodeDS
	mov	ecx,[A]
	mov	bx,23
	call	[CardEntry]
	mov	edx,eax
	shr	edx,16
	ret
endp	AllocCardMem

; Card function 24(Handle, Len: Longint): releases card memory.
proc	FreeCardMem
	arg	A:dword, B:dword
	uses	ds
	CodeDS
	mov	ecx,[B]
	mov	eax,[A]
	mov	bx,24
	call	[CardEntry]
	ret
endp	FreeCardMem

; Card function 25 (unused by Jazz): returns a Longint (CX).
proc	FreeCardTotal
	uses	ds
	CodeDS
	mov	bx,25
	call	[CardEntry]
	mov	ax,cx
	shr	ecx,16
	mov	dx,cx
	ret
endp	FreeCardTotal

; Card function 26: music volume A (AX, 1..F0h).
proc	SetMusicVolume
	arg	A:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	bx,26
	call	[CardEntry]
	ret
endp	SetMusicVolume

; Card function 27: sound effect volume A (AX, 1..F0h).
proc	SetSfxVolume
	arg	A:word
	uses	ds
	CodeDS
	mov	ax,[A]
	mov	bx,27
	call	[CardEntry]
	ret
endp	SetSfxVolume

; Card function 28: stops the song and all voices.
proc	StopAllVoices
	uses	ds
	CodeDS
	mov	bx,28
	call	[CardEntry]
	ret
endp	StopAllVoices

; GetDriverStatus: Word - AX returned by card initialisation.
proc	GetDriverStatus
	mov	ax,[cs:CardStatus]
	ret
endp	GetDriverStatus

	end
