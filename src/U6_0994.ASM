; U6_0994.ASM - sprite drawing object of the U6_0994 unit (assembler part, 386 code).
;
; Eight scan-converters ("cores") draw a sprite column strip of 32-pixel-wide cells into the three
; mode-X page copies of the screen (plane masks via port 3C5h).  Each core is reached through two
; far entry points that set up the cell/column variables from the scroll position (ScrollCol, ScrollY) and
; call it.  The far entries are installed as procedure variables by another unit.
;
; Build: TASM /ml /m U6_0994.ASM

	jumps
	ideal
	model	large,pascal
	P386

	; foreign DS variables (owned by other units; offsets in DGROUP)
SegA000	equ	164Ah
TileMapRaw		equ	8DF0h
PageBaseOfs		equ	8E50h
ScrollCol		equ	0C546h
ScrollY		equ	0C548h
BlockPtrs		equ	89E6h

	dataseg
	extrn	StripColOfs:word, StripCellRow:word, StripLineOfs:word, StripCellCol:word
	extrn	StripPlane:word, StripDest:word, StripRowsLeft:byte
	extrn	StripRun:word, StripCount:word, StripCountInit:word

	codeseg
	assume	ds:@data

	public	RightStripB, LeftStripB, TopStripB, BottomStripB, RightStripA, LeftStripA, TopStripA, BottomStripA
	public	RightStripC, LeftStripC, TopStripC, BottomStripC, RightStripD, LeftStripD, TopStripD, BottomStripD

PlaneMask	db	00h,08h,04h,02h,0Fh	; plane masks, indexed by the plane counter (1..4)

proc	ColumnCoreB	near
	mov	[StripDest],di
	mov	dx,3C5h
	mov	[StripPlane],4
L09C1:
	mov	di,[StripDest]
	mov	bx,[StripPlane]
	mov	al,[byte ptr cs:bx+PlaneMask]
	out	dx,al
	lgs	si,[TileMapRaw]
	mov	ax,[StripCellRow]
	shl	ax,7
	add	ax,[StripCellCol]
	add	si,ax
	mov	[StripRowsLeft],0A7h
	mov	ax,[word ptr gs:si]
	add	si,2
	xor	bh,bh
	mov	bl,al
	shl	bx,2
	add	bx,BlockPtrs
	mov	fs,[word ptr bx+2]
	mov	bx,[word ptr bx]
	add	bx,[StripColOfs]
	add	bx,[StripLineOfs]
	mov	cx,400h
	sub	cx,[StripLineOfs]
	shr	cx,5
	sub	[StripRowsLeft],cl
	test	ah,80h
	jne	L0A66
	cmp	di,3B10h
	jbe	L0A26
L0A1C:
	cmp	di,4590h
	jbe	L0A46
	sub	di,3ABCh
L0A26:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0A3A
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0A3A:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L0A26
	jmp	L0A64
L0A46:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0A5A
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0A5A:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L0A1C
L0A64:
	jmp	L0AC0
L0A66:
	cmp	di,3B10h
	jbe	L0A76
L0A6C:
	cmp	di,4590h
	jbe	L0A9C
	sub	di,3ABCh
L0A76:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0A90
	cmp	al,7Fh
	jne	L0A83
	mov	al,1Fh
L0A83:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0A90:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L0A76
	jmp	L0AC0
L0A9C:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0AB6
	cmp	al,7Fh
	jne	L0AA9
	mov	al,1Fh
L0AA9:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0AB6:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L0A6C
L0AC0:
	mov	ax,[word ptr gs:si]
	add	si,2
	xor	bh,bh
	mov	bl,al
	shl	bx,2
	add	bx,BlockPtrs
	mov	fs,[word ptr bx+2]
	mov	bx,[word ptr bx]
	add	bx,[StripColOfs]
	mov	cl,[StripRowsLeft]
	cmp	cl,20h
	jbe	L0B9D
	mov	cl,20h
	sub	[StripRowsLeft],cl
	test	ah,80h
	jne	L0B40
	cmp	di,3B10h
	jbe	L0B00
L0AF6:
	cmp	di,4590h
	jbe	L0B20
	sub	di,3ABCh
L0B00:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0B14
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0B14:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L0B00
	jmp	L0B3E
L0B20:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0B34
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0B34:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L0AF6
L0B3E:
	jmp	L0AC0
L0B40:
	cmp	di,3B10h
	jbe	L0B50
L0B46:
	cmp	di,4590h
	jbe	L0B76
	sub	di,3ABCh
L0B50:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0B6A
	cmp	al,7Fh
	jne	L0B5D
	mov	al,1Fh
L0B5D:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0B6A:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L0B50
	jmp	L0B9A
L0B76:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0B90
	cmp	al,7Fh
	jne	L0B83
	mov	al,1Fh
L0B83:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0B90:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L0B46
L0B9A:
	jmp	L0AC0
L0B9D:
	test	ah,80h
	jne	L0BF2
	cmp	di,3B10h
	jbe	L0BB2
L0BA8:
	cmp	di,4590h
	jbe	L0BD2
	sub	di,3ABCh
L0BB2:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0BC6
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0BC6:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L0BB2
	jmp	L0BF0
L0BD2:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0BE6
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0BE6:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L0BA8
L0BF0:
	jmp	L0C4C
L0BF2:
	cmp	di,3B10h
	jbe	L0C02
L0BF8:
	cmp	di,4590h
	jbe	L0C28
	sub	di,3ABCh
L0C02:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0C1C
	cmp	al,7Fh
	jne	L0C0F
	mov	al,1Fh
L0C0F:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0C1C:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L0C02
	jmp	L0C4C
L0C28:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0C42
	cmp	al,7Fh
	jne	L0C35
	mov	al,1Fh
L0C35:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0C42:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L0BF8
L0C4C:
	inc	[StripColOfs]
	dec	[StripPlane]
	jne	L09C1
	ret
endp	ColumnCoreB

proc	RightStripB	far
	mov	ax,[word ptr ScrollCol]
	add	ax,51h
	mov	bx,ax
	and	ax,7
	shl	ax,2
	mov	[StripColOfs],ax
	shr	bx,3
	mov	[StripCellRow],bx
	mov	ax,[word ptr ScrollY]
	shr	ax,5
	shl	ax,1
	mov	[StripCellCol],ax
	mov	ax,[word ptr ScrollY]
	and	ax,1Fh
	shl	ax,5
	mov	[StripLineOfs],ax
	mov	es,[word ptr SegA000]
	mov	di,[word ptr PageBaseOfs]
	add	di,50h
	cmp	di,4590h
	jbe	L0C9D
	sub	di,3ABCh
L0C9D:
	call	ColumnCoreB
	retf
endp	RightStripB

proc	LeftStripB	far
	mov	ax,[word ptr ScrollCol]
	and	ax,7
	shl	ax,2
	mov	[StripColOfs],ax
	mov	ax,[word ptr ScrollCol]
	shr	ax,3
	mov	[StripCellRow],ax
	mov	ax,[word ptr ScrollY]
	shr	ax,5
	shl	ax,1
	mov	[StripCellCol],ax
	mov	ax,[word ptr ScrollY]
	and	ax,1Fh
	shl	ax,5
	mov	[StripLineOfs],ax
	mov	es,[word ptr SegA000]
	mov	di,[word ptr PageBaseOfs]
	call	ColumnCoreB
	retf
endp	LeftStripB

proc	RowCoreB	near
	mov	[StripDest],di
	mov	dx,3C5h
	mov	[StripPlane],4
L0CE6:
	mov	di,[StripDest]
	mov	bx,[StripPlane]
	mov	al,[byte ptr cs:bx+PlaneMask]
	out	dx,al
	lgs	si,[TileMapRaw]
	mov	ax,[StripCellRow]
	shl	ax,7
	add	ax,[StripCellCol]
	add	si,ax
	mov	[StripRowsLeft],51h
	mov	ax,[word ptr gs:si]
	add	si,80h
	xor	bh,bh
	mov	bl,al
	shl	bx,2
	add	bx,BlockPtrs
	mov	fs,[word ptr bx+2]
	mov	bx,[word ptr bx]
	add	bx,[StripColOfs]
	add	bx,[StripLineOfs]
	mov	cx,20h
	sub	cx,[StripColOfs]
	shr	cx,2
	sub	[StripRowsLeft],cl
	test	ah,80h
	jne	L0D88
	cmp	di,4588h
	jbe	L0D4C
L0D42:
	cmp	di,4590h
	jbe	L0D6A
	sub	di,3ABCh
L0D4C:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0D60
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0D60:
	add	bx,4
	inc	di
	dec	cl
	jne	L0D4C
	jmp	L0D86
L0D6A:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0D7E
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0D7E:
	add	bx,4
	inc	di
	dec	cl
	jne	L0D42
L0D86:
	jmp	L0DDE
L0D88:
	cmp	di,4588h
	jbe	L0D98
L0D8E:
	cmp	di,4590h
	jbe	L0DBC
	sub	di,3ABCh
L0D98:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0DB2
	cmp	al,7Fh
	jne	L0DA5
	mov	al,1Fh
L0DA5:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0DB2:
	add	bx,4
	inc	di
	dec	cl
	jne	L0D98
	jmp	L0DDE
L0DBC:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0DD6
	cmp	al,7Fh
	jne	L0DC9
	mov	al,1Fh
L0DC9:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0DD6:
	add	bx,4
	inc	di
	dec	cl
	jne	L0D8E
L0DDE:
	mov	ax,[word ptr gs:si]
	add	si,80h
	xor	bh,bh
	mov	bl,al
	shl	bx,2
	add	bx,BlockPtrs
	mov	fs,[word ptr bx+2]
	mov	bx,[word ptr bx]
	add	bx,[StripLineOfs]
	mov	cl,[StripRowsLeft]
	cmp	cl,8
	jle	L0EB4
	mov	cl,8
	sub	[StripRowsLeft],cl
	test	ah,80h
	jne	L0E5B
	cmp	di,4588h
	jbe	L0E1F
L0E15:
	cmp	di,4590h
	jbe	L0E3D
	sub	di,3ABCh
L0E1F:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0E33
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0E33:
	add	bx,4
	inc	di
	dec	cl
	jne	L0E1F
	jmp	L0E59
L0E3D:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0E51
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0E51:
	add	bx,4
	inc	di
	dec	cl
	jne	L0E15
L0E59:
	jmp	L0DDE
L0E5B:
	cmp	di,4588h
	jbe	L0E6B
L0E61:
	cmp	di,4590h
	jbe	L0E8F
	sub	di,3ABCh
L0E6B:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0E85
	cmp	al,7Fh
	jne	L0E78
	mov	al,1Fh
L0E78:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0E85:
	add	bx,4
	inc	di
	dec	cl
	jne	L0E6B
	jmp	L0EB1
L0E8F:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0EA9
	cmp	al,7Fh
	jne	L0E9C
	mov	al,1Fh
L0E9C:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0EA9:
	add	bx,4
	inc	di
	dec	cl
	jne	L0E61
L0EB1:
	jmp	L0DDE
L0EB4:
	test	ah,80h
	jne	L0F05
	cmp	di,4588h
	jbe	L0EC9
L0EBF:
	cmp	di,4590h
	jbe	L0EE7
	sub	di,3ABCh
L0EC9:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0EDD
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0EDD:
	add	bx,4
	inc	di
	dec	cl
	jne	L0EC9
	jmp	L0F03
L0EE7:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0EFB
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0EFB:
	add	bx,4
	inc	di
	dec	cl
	jne	L0EBF
L0F03:
	jmp	L0F5B
L0F05:
	cmp	di,4588h
	jbe	L0F15
L0F0B:
	cmp	di,4590h
	jbe	L0F39
	sub	di,3ABCh
L0F15:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0F2F
	cmp	al,7Fh
	jne	L0F22
	mov	al,1Fh
L0F22:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0F2F:
	add	bx,4
	inc	di
	dec	cl
	jne	L0F15
	jmp	L0F5B
L0F39:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L0F53
	cmp	al,7Fh
	jne	L0F46
	mov	al,1Fh
L0F46:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L0F53:
	add	bx,4
	inc	di
	dec	cl
	jne	L0F0B
L0F5B:
	inc	[StripLineOfs]
	dec	[StripPlane]
	jne	L0CE6
	ret
endp	RowCoreB

proc	TopStripB	far
	mov	ax,[word ptr ScrollCol]
	and	ax,7
	shl	ax,2
	mov	[StripColOfs],ax
	mov	ax,[word ptr ScrollCol]
	shr	ax,3
	mov	[StripCellRow],ax
	mov	ax,[word ptr ScrollY]
	shr	ax,5
	shl	ax,1
	mov	[StripCellCol],ax
	mov	ax,[word ptr ScrollY]
	and	ax,1Fh
	shl	ax,5
	mov	[StripLineOfs],ax
	mov	es,[word ptr SegA000]
	mov	di,[word ptr PageBaseOfs]
	call	RowCoreB
	retf
endp	TopStripB

proc	BottomStripB	far
	mov	ax,[word ptr ScrollCol]
	and	ax,7
	shl	ax,2
	mov	[StripColOfs],ax
	mov	ax,[word ptr ScrollCol]
	shr	ax,3
	mov	[StripCellRow],ax
	mov	ax,[word ptr ScrollY]
	add	ax,0A6h
	mov	bx,ax
	shr	ax,5
	shl	ax,1
	mov	[StripCellCol],ax
	and	bx,1Fh
	shl	bx,5
	mov	[StripLineOfs],bx
	mov	es,[word ptr SegA000]
	mov	di,[word ptr PageBaseOfs]
	add	di,3678h
	cmp	di,4590h
	jbe	L0FE5
	sub	di,3ABCh
L0FE5:
	call	RowCoreB
	retf
endp	BottomStripB

proc	ColumnCoreA	near
	mov	[StripDest],di
	mov	dx,3C5h
	mov	[StripPlane],4
L0FF6:
	mov	di,[StripDest]
	mov	bx,[StripPlane]
	mov	al,[byte ptr cs:bx+PlaneMask]
	out	dx,al
	lgs	si,[TileMapRaw]
	mov	ax,[StripCellRow]
	shl	ax,7
	add	ax,[StripCellCol]
	add	si,ax
	mov	[StripRowsLeft],0A7h
	mov	ax,[word ptr gs:si]
	add	si,2
	xor	bh,bh
	mov	bl,al
	shl	bx,2
	add	bx,BlockPtrs
	mov	fs,[word ptr bx+2]
	mov	bx,[word ptr bx]
	add	bx,[StripColOfs]
	add	bx,[StripLineOfs]
	mov	cx,400h
	sub	cx,[StripLineOfs]
	shr	cx,5
	sub	[StripRowsLeft],cl
	cmp	di,3B10h
	jbe	L1056
L104C:
	cmp	di,4590h
	jbe	L1076
	sub	di,3ABCh
L1056:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L106A
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L106A:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L1056
	jmp	L1094
L1076:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L108A
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L108A:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L104C
L1094:
	mov	ax,[word ptr gs:si]
	add	si,2
	xor	bh,bh
	mov	bl,al
	shl	bx,2
	add	bx,BlockPtrs
	mov	fs,[word ptr bx+2]
	mov	bx,[word ptr bx]
	add	bx,[StripColOfs]
	mov	cl,[StripRowsLeft]
	cmp	cl,20h
	jbe	L110D
	mov	cl,20h
	sub	[StripRowsLeft],cl
	cmp	di,3B10h
	jbe	L10CD
L10C3:
	cmp	di,4590h
	jbe	L10ED
	sub	di,3ABCh
L10CD:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L10E1
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L10E1:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L10CD
	jmp	L110B
L10ED:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1101
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1101:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L10C3
L110B:
	jmp	L1094
L110D:
	cmp	di,3B10h
	jbe	L111D
L1113:
	cmp	di,4590h
	jbe	L113D
	sub	di,3ABCh
L111D:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1131
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1131:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L111D
	jmp	L115B
L113D:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1151
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1151:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L1113
L115B:
	inc	[StripColOfs]
	dec	[StripPlane]
	jne	L0FF6
	ret
endp	ColumnCoreA

proc	RightStripA	far
	mov	ax,[word ptr ScrollCol]
	add	ax,51h
	mov	bx,ax
	and	ax,7
	shl	ax,2
	mov	[StripColOfs],ax
	shr	bx,3
	mov	[StripCellRow],bx
	mov	ax,[word ptr ScrollY]
	shr	ax,5
	shl	ax,1
	mov	[StripCellCol],ax
	mov	ax,[word ptr ScrollY]
	and	ax,1Fh
	shl	ax,5
	mov	[StripLineOfs],ax
	mov	es,[word ptr SegA000]
	mov	di,[word ptr PageBaseOfs]
	add	di,50h
	cmp	di,4590h
	jbe	L11AC
	sub	di,3ABCh
L11AC:
	call	ColumnCoreA
	retf
endp	RightStripA

proc	LeftStripA	far
	mov	ax,[word ptr ScrollCol]
	and	ax,7
	shl	ax,2
	mov	[StripColOfs],ax
	mov	ax,[word ptr ScrollCol]
	shr	ax,3
	mov	[StripCellRow],ax
	mov	ax,[word ptr ScrollY]
	shr	ax,5
	shl	ax,1
	mov	[StripCellCol],ax
	mov	ax,[word ptr ScrollY]
	and	ax,1Fh
	shl	ax,5
	mov	[StripLineOfs],ax
	mov	es,[word ptr SegA000]
	mov	di,[word ptr PageBaseOfs]
	call	ColumnCoreA
	retf
endp	LeftStripA

proc	RowCoreA	near
	mov	[StripDest],di
	mov	dx,3C5h
	mov	[StripPlane],4
L11F5:
	mov	di,[StripDest]
	mov	bx,[StripPlane]
	mov	al,[byte ptr cs:bx+PlaneMask]
	out	dx,al
	lgs	si,[TileMapRaw]
	mov	ax,[StripCellRow]
	shl	ax,7
	add	ax,[StripCellCol]
	add	si,ax
	mov	[StripRowsLeft],51h
	mov	ax,[word ptr gs:si]
	add	si,80h
	xor	bh,bh
	mov	bl,al
	shl	bx,2
	add	bx,BlockPtrs
	mov	fs,[word ptr bx+2]
	mov	bx,[word ptr bx]
	add	bx,[StripColOfs]
	add	bx,[StripLineOfs]
	mov	cx,20h
	sub	cx,[StripColOfs]
	shr	cx,2
	sub	[StripRowsLeft],cl
	cmp	di,4588h
	jbe	L1256
L124C:
	cmp	di,4590h
	jbe	L1274
	sub	di,3ABCh
L1256:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L126A
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L126A:
	add	bx,4
	inc	di
	dec	cl
	jne	L1256
	jmp	L1290
L1274:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1288
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1288:
	add	bx,4
	inc	di
	dec	cl
	jne	L124C
L1290:
	mov	ax,[word ptr gs:si]
	add	si,80h
	xor	bh,bh
	mov	bl,al
	shl	bx,2
	add	bx,BlockPtrs
	mov	fs,[word ptr bx+2]
	mov	bx,[word ptr bx]
	add	bx,[StripLineOfs]
	mov	cl,[StripRowsLeft]
	cmp	cl,8
	jle	L1306
	mov	cl,8
	sub	[StripRowsLeft],cl
	cmp	di,4588h
	jbe	L12CA
L12C0:
	cmp	di,4590h
	jbe	L12E8
	sub	di,3ABCh
L12CA:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L12DE
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L12DE:
	add	bx,4
	inc	di
	dec	cl
	jne	L12CA
	jmp	L1304
L12E8:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L12FC
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L12FC:
	add	bx,4
	inc	di
	dec	cl
	jne	L12C0
L1304:
	jmp	L1290
L1306:
	cmp	di,4588h
	jbe	L1316
L130C:
	cmp	di,4590h
	jbe	L1334
	sub	di,3ABCh
L1316:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L132A
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L132A:
	add	bx,4
	inc	di
	dec	cl
	jne	L1316
	jmp	L1350
L1334:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1348
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1348:
	add	bx,4
	inc	di
	dec	cl
	jne	L130C
L1350:
	inc	[StripLineOfs]
	dec	[StripPlane]
	jne	L11F5
	ret
endp	RowCoreA

proc	TopStripA	far
	mov	ax,[word ptr ScrollCol]
	and	ax,7
	shl	ax,2
	mov	[StripColOfs],ax
	mov	ax,[word ptr ScrollCol]
	shr	ax,3
	mov	[StripCellRow],ax
	mov	ax,[word ptr ScrollY]
	shr	ax,5
	shl	ax,1
	mov	[StripCellCol],ax
	mov	ax,[word ptr ScrollY]
	and	ax,1Fh
	shl	ax,5
	mov	[StripLineOfs],ax
	mov	es,[word ptr SegA000]
	mov	di,[word ptr PageBaseOfs]
	call	RowCoreA
	retf
endp	TopStripA

proc	BottomStripA	far
	mov	ax,[word ptr ScrollCol]
	and	ax,7
	shl	ax,2
	mov	[StripColOfs],ax
	mov	ax,[word ptr ScrollCol]
	shr	ax,3
	mov	[StripCellRow],ax
	mov	ax,[word ptr ScrollY]
	add	ax,0A6h
	mov	bx,ax
	shr	ax,5
	shl	ax,1
	mov	[StripCellCol],ax
	and	bx,1Fh
	shl	bx,5
	mov	[StripLineOfs],bx
	mov	es,[word ptr SegA000]
	mov	di,[word ptr PageBaseOfs]
	add	di,3678h
	cmp	di,4590h
	jbe	L13DA
	sub	di,3ABCh
L13DA:
	call	RowCoreA
	retf
endp	BottomStripA

proc	ColumnCoreC	near
	mov	[StripDest],di
	mov	dx,3C5h
	mov	[StripPlane],4
L13EB:
	mov	bx,[word ptr ScrollY]
	mov	[StripRun],bx
	mov	ch,[byte ptr bx+78E6h]
	mov	di,[StripDest]
	mov	bx,[StripPlane]
	mov	al,[byte ptr cs:bx+PlaneMask]
	out	dx,al
	lgs	si,[TileMapRaw]
	mov	ax,[StripCellRow]
	shl	ax,7
	add	ax,[StripCellCol]
	add	si,ax
	mov	[StripRowsLeft],0A7h
	mov	ax,[word ptr gs:si]
	add	si,2
	xor	bh,bh
	mov	bl,al
	shl	bx,2
	add	bx,BlockPtrs
	mov	fs,[word ptr bx+2]
	mov	bx,[word ptr bx]
	add	bx,[StripColOfs]
	add	bx,[StripLineOfs]
	mov	al,ch
	mov	cx,400h
	sub	cx,[StripLineOfs]
	shr	cx,5
	add	[StripRun],cx
	sub	[StripRowsLeft],cl
	mov	ch,al
	test	ah,80h
	jne	L14D0
	mov	ax,[word ptr ScrollY]
	and	ax,1
	and	ax,ax
	mov	ah,55h
	je	L1462
	rol	ah,1
L1462:
	cmp	di,3B10h
	jbe	L1472
L1468:
	cmp	di,4590h
	jbe	L14A1
	sub	di,3ABCh
L1472:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L148C
	cmp	al,7Fh
	jne	L147F
	mov	al,ch
L147F:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L148C:
	add	bx,20h
	add	di,54h
	rol	ah,1
	adc	ch,0
	jne	L149B
	mov	ch,9Ch
L149B:
	dec	cl
	jne	L1472
	jmp	L14CE
L14A1:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L14BB
	cmp	al,7Fh
	jne	L14AE
	mov	al,ch
L14AE:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L14BB:
	add	bx,20h
	add	di,54h
	rol	ah,1
	adc	ch,0
	jne	L14CA
	mov	ch,9Ch
L14CA:
	dec	cl
	jne	L1468
L14CE:
	jmp	L1532
L14D0:
	cmp	di,3B10h
	jbe	L14E0
L14D6:
	cmp	di,4590h
	jbe	L1506
	sub	di,3ABCh
L14E0:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L14FA
	cmp	al,7Fh
	jne	L14ED
	mov	al,1Fh
L14ED:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L14FA:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L14E0
	jmp	L152A
L1506:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1520
	cmp	al,7Fh
	jne	L1513
	mov	al,1Fh
L1513:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1520:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L14D6
L152A:
	mov	bx,[StripRun]
	mov	ch,[byte ptr bx+78E6h]
L1532:
	mov	ax,[word ptr gs:si]
	add	si,2
	xor	bh,bh
	mov	bl,al
	shl	bx,2
	add	bx,BlockPtrs
	mov	fs,[word ptr bx+2]
	mov	bx,[word ptr bx]
	add	bx,[StripColOfs]
	mov	cl,[StripRowsLeft]
	cmp	cl,20h
	jbe	L163D
	add	[StripRun],20h
	mov	cl,20h
	sub	[StripRowsLeft],cl
	test	ah,80h
	jne	L15D8
	mov	ah,55h
	cmp	di,3B10h
	jbe	L1579
L156F:
	cmp	di,4590h
	jbe	L15A8
	sub	di,3ABCh
L1579:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1593
	cmp	al,7Fh
	jne	L1586
	mov	al,ch
L1586:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1593:
	add	bx,20h
	add	di,54h
	rol	ah,1
	adc	ch,0
	jne	L15A2
	mov	ch,9Ch
L15A2:
	dec	cl
	jne	L1579
	jmp	L15D5
L15A8:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L15C2
	cmp	al,7Fh
	jne	L15B5
	mov	al,ch
L15B5:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L15C2:
	add	bx,20h
	add	di,54h
	rol	ah,1
	adc	ch,0
	jne	L15D1
	mov	ch,9Ch
L15D1:
	dec	cl
	jne	L156F
L15D5:
	jmp	L1532
L15D8:
	cmp	di,3B10h
	jbe	L15E8
L15DE:
	cmp	di,4590h
	jbe	L160E
	sub	di,3ABCh
L15E8:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1602
	cmp	al,7Fh
	jne	L15F5
	mov	al,1Fh
L15F5:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1602:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L15E8
	jmp	L1632
L160E:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1628
	cmp	al,7Fh
	jne	L161B
	mov	al,1Fh
L161B:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1628:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L15DE
L1632:
	mov	bx,[StripRun]
	mov	ch,[byte ptr bx+78E6h]
	jmp	L1532
L163D:
	test	ah,80h
	jne	L16B2
	mov	ah,55h
	cmp	di,3B10h
	jbe	L1654
L164A:
	cmp	di,4590h
	jbe	L1683
	sub	di,3ABCh
L1654:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L166E
	cmp	al,7Fh
	jne	L1661
	mov	al,ch
L1661:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L166E:
	add	bx,20h
	add	di,54h
	rol	ah,1
	adc	ch,0
	jne	L167D
	mov	ch,9Ch
L167D:
	dec	cl
	jne	L1654
	jmp	L16B0
L1683:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L169D
	cmp	al,7Fh
	jne	L1690
	mov	al,ch
L1690:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L169D:
	add	bx,20h
	add	di,54h
	rol	ah,1
	adc	ch,0
	jne	L16AC
	mov	ch,9Ch
L16AC:
	dec	cl
	jne	L164A
L16B0:
	jmp	L170C
L16B2:
	cmp	di,3B10h
	jbe	L16C2
L16B8:
	cmp	di,4590h
	jbe	L16E8
	sub	di,3ABCh
L16C2:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L16DC
	cmp	al,7Fh
	jne	L16CF
	mov	al,1Fh
L16CF:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L16DC:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L16C2
	jmp	L170C
L16E8:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1702
	cmp	al,7Fh
	jne	L16F5
	mov	al,1Fh
L16F5:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1702:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L16B8
L170C:
	inc	[StripColOfs]
	dec	[StripPlane]
	jne	L13EB
	ret
endp	ColumnCoreC

proc	RightStripC	far
	mov	ax,[word ptr ScrollCol]
	add	ax,51h
	mov	bx,ax
	and	ax,7
	shl	ax,2
	mov	[StripColOfs],ax
	shr	bx,3
	mov	[StripCellRow],bx
	mov	ax,[word ptr ScrollY]
	shr	ax,5
	shl	ax,1
	mov	[StripCellCol],ax
	mov	ax,[word ptr ScrollY]
	and	ax,1Fh
	shl	ax,5
	mov	[StripLineOfs],ax
	mov	es,[word ptr SegA000]
	mov	di,[word ptr PageBaseOfs]
	add	di,50h
	cmp	di,4590h
	jbe	L175D
	sub	di,3ABCh
L175D:
	call	ColumnCoreC
	retf
endp	RightStripC

proc	LeftStripC	far
	mov	ax,[word ptr ScrollCol]
	and	ax,7
	shl	ax,2
	mov	[StripColOfs],ax
	mov	ax,[word ptr ScrollCol]
	shr	ax,3
	mov	[StripCellRow],ax
	mov	ax,[word ptr ScrollY]
	shr	ax,5
	shl	ax,1
	mov	[StripCellCol],ax
	mov	ax,[word ptr ScrollY]
	and	ax,1Fh
	shl	ax,5
	mov	[StripLineOfs],ax
	mov	es,[word ptr SegA000]
	mov	di,[word ptr PageBaseOfs]
	call	ColumnCoreC
	retf
endp	LeftStripC

proc	RowCoreC	near
	mov	[StripDest],di
	mov	dx,3C5h
	mov	[StripPlane],4
L17A6:
	mov	di,[StripDest]
	mov	bx,[StripPlane]
	mov	al,[byte ptr cs:bx+PlaneMask]
	out	dx,al
	lgs	si,[TileMapRaw]
	mov	ax,[StripCellRow]
	shl	ax,7
	add	ax,[StripCellCol]
	add	si,ax
	mov	[StripRowsLeft],51h
	mov	ax,[word ptr gs:si]
	add	si,80h
	xor	bh,bh
	mov	bl,al
	shl	bx,2
	add	bx,BlockPtrs
	mov	fs,[word ptr bx+2]
	mov	bx,[word ptr bx]
	add	bx,[StripColOfs]
	add	bx,[StripLineOfs]
	mov	al,ch
	mov	cx,20h
	sub	cx,[StripColOfs]
	shr	cx,2
	sub	[StripRowsLeft],cl
	mov	ch,al
	test	ah,80h
	jne	L1858
	cmp	di,4588h
	jbe	L1810
L1806:
	cmp	di,4590h
	jbe	L1834
	sub	di,3ABCh
L1810:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L182A
	cmp	al,7Fh
	jne	L181D
	mov	al,ch
L181D:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L182A:
	add	bx,4
	inc	di
	dec	cl
	jne	L1810
	jmp	L1856
L1834:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L184E
	cmp	al,7Fh
	jne	L1841
	mov	al,ch
L1841:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L184E:
	add	bx,4
	inc	di
	dec	cl
	jne	L1806
L1856:
	jmp	L18AE
L1858:
	cmp	di,4588h
	jbe	L1868
L185E:
	cmp	di,4590h
	jbe	L188C
	sub	di,3ABCh
L1868:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1882
	cmp	al,7Fh
	jne	L1875
	mov	al,1Fh
L1875:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1882:
	add	bx,4
	inc	di
	dec	cl
	jne	L1868
	jmp	L18AE
L188C:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L18A6
	cmp	al,7Fh
	jne	L1899
	mov	al,1Fh
L1899:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L18A6:
	add	bx,4
	inc	di
	dec	cl
	jne	L185E
L18AE:
	mov	ax,[word ptr gs:si]
	add	si,80h
	xor	bh,bh
	mov	bl,al
	shl	bx,2
	add	bx,BlockPtrs
	mov	fs,[word ptr bx+2]
	mov	bx,[word ptr bx]
	add	bx,[StripLineOfs]
	mov	cl,[StripRowsLeft]
	cmp	cl,8
	jle	L1991
	mov	cl,8
	sub	[StripRowsLeft],cl
	test	ah,80h
	jne	L1938
	cmp	di,4588h
	jbe	L18EF
L18E5:
	cmp	di,4590h
	jbe	L1913
	sub	di,3ABCh
L18EF:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1909
	cmp	al,7Fh
	jne	L18FC
	mov	al,ch
L18FC:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1909:
	add	bx,4
	inc	di
	dec	cl
	jne	L18EF
	jmp	L1935
L1913:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L192D
	cmp	al,7Fh
	jne	L1920
	mov	al,ch
L1920:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L192D:
	add	bx,4
	inc	di
	dec	cl
	jne	L18E5
L1935:
	jmp	L18AE
L1938:
	cmp	di,4588h
	jbe	L1948
L193E:
	cmp	di,4590h
	jbe	L196C
	sub	di,3ABCh
L1948:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1962
	cmp	al,7Fh
	jne	L1955
	mov	al,1Fh
L1955:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1962:
	add	bx,4
	inc	di
	dec	cl
	jne	L1948
	jmp	L198E
L196C:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1986
	cmp	al,7Fh
	jne	L1979
	mov	al,1Fh
L1979:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1986:
	add	bx,4
	inc	di
	dec	cl
	jne	L193E
L198E:
	jmp	L18AE
L1991:
	test	ah,80h
	jne	L19EE
	cmp	di,4588h
	jbe	L19A6
L199C:
	cmp	di,4590h
	jbe	L19CA
	sub	di,3ABCh
L19A6:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L19C0
	cmp	al,7Fh
	jne	L19B3
	mov	al,ch
L19B3:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L19C0:
	add	bx,4
	inc	di
	dec	cl
	jne	L19A6
	jmp	L19EC
L19CA:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L19E4
	cmp	al,7Fh
	jne	L19D7
	mov	al,ch
L19D7:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L19E4:
	add	bx,4
	inc	di
	dec	cl
	jne	L199C
L19EC:
	jmp	L1A44
L19EE:
	cmp	di,4588h
	jbe	L19FE
L19F4:
	cmp	di,4590h
	jbe	L1A22
	sub	di,3ABCh
L19FE:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1A18
	cmp	al,7Fh
	jne	L1A0B
	mov	al,1Fh
L1A0B:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1A18:
	add	bx,4
	inc	di
	dec	cl
	jne	L19FE
	jmp	L1A44
L1A22:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1A3C
	cmp	al,7Fh
	jne	L1A2F
	mov	al,1Fh
L1A2F:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1A3C:
	add	bx,4
	inc	di
	dec	cl
	jne	L19F4
L1A44:
	inc	[StripLineOfs]
	dec	[StripPlane]
	jne	L17A6
	ret
endp	RowCoreC

proc	TopStripC	far
	mov	ax,[word ptr ScrollCol]
	and	ax,7
	shl	ax,2
	mov	[StripColOfs],ax
	mov	ax,[word ptr ScrollCol]
	shr	ax,3
	mov	[StripCellRow],ax
	mov	ax,[word ptr ScrollY]
	shr	ax,5
	shl	ax,1
	mov	[StripCellCol],ax
	mov	ax,[word ptr ScrollY]
	and	ax,1Fh
	shl	ax,5
	mov	[StripLineOfs],ax
	mov	bx,[word ptr ScrollY]
	mov	ch,[byte ptr bx+78E6h]
	mov	es,[word ptr SegA000]
	mov	di,[word ptr PageBaseOfs]
	call	RowCoreC
	retf
endp	TopStripC

proc	BottomStripC	far
	mov	ax,[word ptr ScrollCol]
	and	ax,7
	shl	ax,2
	mov	[StripColOfs],ax
	mov	ax,[word ptr ScrollCol]
	shr	ax,3
	mov	[StripCellRow],ax
	mov	ax,[word ptr ScrollY]
	add	ax,0A6h
	mov	bx,ax
	shr	ax,5
	shl	ax,1
	mov	[StripCellCol],ax
	and	bx,1Fh
	shl	bx,5
	mov	[StripLineOfs],bx
	mov	bx,[word ptr ScrollY]
	add	bx,0A6h
	mov	ch,[byte ptr bx+78E6h]
	mov	es,[word ptr SegA000]
	mov	di,[word ptr PageBaseOfs]
	add	di,3678h
	cmp	di,4590h
	jbe	L1AE2
	sub	di,3ABCh
L1AE2:
	call	RowCoreC
	retf
endp	BottomStripC

proc	ColumnCoreD	near
	mov	[StripDest],di
	mov	dx,3C5h
	mov	[StripPlane],4
L1AF3:
	mov	bx,[StripCountInit]
	mov	[StripCount],bx
	mov	di,[StripDest]
	mov	bx,[StripPlane]
	mov	al,[byte ptr cs:bx+PlaneMask]
	out	dx,al
	lgs	si,[TileMapRaw]
	mov	ax,[StripCellRow]
	shl	ax,7
	add	ax,[StripCellCol]
	add	si,ax
	mov	[StripRowsLeft],0A7h
	mov	ax,[word ptr gs:si]
	add	si,2
	xor	bh,bh
	mov	bl,al
	shl	bx,2
	add	bx,BlockPtrs
	mov	fs,[word ptr bx+2]
	mov	bx,[word ptr bx]
	add	bx,[StripColOfs]
	add	bx,[StripLineOfs]
	mov	cx,400h
	sub	cx,[StripLineOfs]
	shr	cx,5
	sub	[StripRowsLeft],cl
	test	ah,80h
	jne	L1BBA
	cmp	di,3B10h
	jbe	L1B60
L1B56:
	cmp	di,4590h
	jbe	L1B8D
	sub	di,3ABCh
L1B60:
	mov	al,[byte ptr fs:bx]
	dec	[StripCount]
	cmp	al,0FFh
	je	L1B81
	cmp	[StripCount],0
	jns	L1B74
	add	al,80h
L1B74:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1B81:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L1B60
	jmp	L1BB8
L1B8D:
	mov	al,[byte ptr fs:bx]
	dec	[StripCount]
	cmp	al,0FFh
	je	L1BAE
	cmp	[StripCount],0
	jns	L1BA1
	add	al,80h
L1BA1:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1BAE:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L1B56
L1BB8:
	jmp	L1C2E
L1BBA:
	cmp	di,3B10h
	jbe	L1BCA
L1BC0:
	cmp	di,4590h
	jbe	L1BFD
	sub	di,3ABCh
L1BCA:
	mov	al,[byte ptr fs:bx]
	dec	[StripCount]
	cmp	al,0FFh
	je	L1BF1
	cmp	al,7Fh
	jne	L1BDB
	mov	al,1Fh
L1BDB:
	cmp	[StripCount],0
	jns	L1BE4
	add	al,80h
L1BE4:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1BF1:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L1BCA
	jmp	L1C2E
L1BFD:
	mov	al,[byte ptr fs:bx]
	dec	[StripCount]
	cmp	al,0FFh
	je	L1C24
	cmp	al,7Fh
	jne	L1C0E
	mov	al,1Fh
L1C0E:
	cmp	[StripCount],0
	jns	L1C17
	add	al,80h
L1C17:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1C24:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L1BC0
L1C2E:
	mov	ax,[word ptr gs:si]
	add	si,2
	xor	bh,bh
	mov	bl,al
	shl	bx,2
	add	bx,BlockPtrs
	mov	fs,[word ptr bx+2]
	mov	bx,[word ptr bx]
	add	bx,[StripColOfs]
	mov	cl,[StripRowsLeft]
	cmp	cl,20h
	jbe	L1D40
	mov	cl,20h
	sub	[StripRowsLeft],cl
	test	ah,80h
	jne	L1CC9
	cmp	di,3B10h
	jbe	L1C6E
L1C64:
	cmp	di,4590h
	jbe	L1C9B
	sub	di,3ABCh
L1C6E:
	mov	al,[byte ptr fs:bx]
	dec	[StripCount]
	cmp	al,0FFh
	je	L1C8F
	cmp	[StripCount],0
	jns	L1C82
	add	al,80h
L1C82:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1C8F:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L1C6E
	jmp	L1CC6
L1C9B:
	mov	al,[byte ptr fs:bx]
	dec	[StripCount]
	cmp	al,0FFh
	je	L1CBC
	cmp	[StripCount],0
	jns	L1CAF
	add	al,80h
L1CAF:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1CBC:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L1C64
L1CC6:
	jmp	L1C2E
L1CC9:
	cmp	di,3B10h
	jbe	L1CD9
L1CCF:
	cmp	di,4590h
	jbe	L1D0C
	sub	di,3ABCh
L1CD9:
	mov	al,[byte ptr fs:bx]
	dec	[StripCount]
	cmp	al,0FFh
	je	L1D00
	cmp	al,7Fh
	jne	L1CEA
	mov	al,1Fh
L1CEA:
	cmp	[StripCount],0
	jns	L1CF3
	add	al,80h
L1CF3:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1D00:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L1CD9
	jmp	L1D3D
L1D0C:
	mov	al,[byte ptr fs:bx]
	dec	[StripCount]
	cmp	al,0FFh
	je	L1D33
	cmp	al,7Fh
	jne	L1D1D
	mov	al,1Fh
L1D1D:
	cmp	[StripCount],0
	jns	L1D26
	add	al,80h
L1D26:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1D33:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L1CCF
L1D3D:
	jmp	L1C2E
L1D40:
	test	ah,80h
	jne	L1DAF
	cmp	di,3B10h
	jbe	L1D55
L1D4B:
	cmp	di,4590h
	jbe	L1D82
	sub	di,3ABCh
L1D55:
	mov	al,[byte ptr fs:bx]
	dec	[StripCount]
	cmp	al,0FFh
	je	L1D76
	cmp	[StripCount],0
	jns	L1D69
	add	al,80h
L1D69:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1D76:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L1D55
	jmp	L1DAD
L1D82:
	mov	al,[byte ptr fs:bx]
	dec	[StripCount]
	cmp	al,0FFh
	je	L1DA3
	cmp	[StripCount],0
	jns	L1D96
	add	al,80h
L1D96:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1DA3:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L1D4B
L1DAD:
	jmp	L1E23
L1DAF:
	cmp	di,3B10h
	jbe	L1DBF
L1DB5:
	cmp	di,4590h
	jbe	L1DF2
	sub	di,3ABCh
L1DBF:
	mov	al,[byte ptr fs:bx]
	dec	[StripCount]
	cmp	al,0FFh
	je	L1DE6
	cmp	al,7Fh
	jne	L1DD0
	mov	al,1Fh
L1DD0:
	cmp	[StripCount],0
	jns	L1DD9
	add	al,80h
L1DD9:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1DE6:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L1DBF
	jmp	L1E23
L1DF2:
	mov	al,[byte ptr fs:bx]
	dec	[StripCount]
	cmp	al,0FFh
	je	L1E19
	cmp	al,7Fh
	jne	L1E03
	mov	al,1Fh
L1E03:
	cmp	[StripCount],0
	jns	L1E0C
	add	al,80h
L1E0C:
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1E19:
	add	bx,20h
	add	di,54h
	dec	cl
	jne	L1DB5
L1E23:
	inc	[StripColOfs]
	dec	[StripPlane]
	jne	L1AF3
	ret
endp	ColumnCoreD

proc	RightStripD	far
	mov	ax,[word ptr ScrollCol]
	add	ax,51h
	mov	bx,ax
	and	ax,7
	shl	ax,2
	mov	[StripColOfs],ax
	shr	bx,3
	mov	[StripCellRow],bx
	mov	ax,[word ptr ScrollY]
	shr	ax,5
	shl	ax,1
	mov	[StripCellCol],ax
	mov	ax,[word ptr ScrollY]
	and	ax,1Fh
	shl	ax,5
	mov	[StripLineOfs],ax
	mov	ax,[word ptr 0E180h]
	sub	ax,[word ptr ScrollY]
	mov	[StripCountInit],ax
	mov	es,[word ptr SegA000]
	mov	di,[word ptr PageBaseOfs]
	add	di,50h
	cmp	di,4590h
	jbe	L1E7E
	sub	di,3ABCh
L1E7E:
	call	ColumnCoreD
	retf
endp	RightStripD

proc	LeftStripD	far
	mov	ax,[word ptr ScrollCol]
	and	ax,7
	shl	ax,2
	mov	[StripColOfs],ax
	mov	ax,[word ptr ScrollCol]
	shr	ax,3
	mov	[StripCellRow],ax
	mov	ax,[word ptr ScrollY]
	shr	ax,5
	shl	ax,1
	mov	[StripCellCol],ax
	mov	ax,[word ptr ScrollY]
	and	ax,1Fh
	shl	ax,5
	mov	[StripLineOfs],ax
	mov	ax,[word ptr 0E180h]
	sub	ax,[word ptr ScrollY]
	mov	[StripCountInit],ax
	mov	es,[word ptr SegA000]
	mov	di,[word ptr PageBaseOfs]
	call	ColumnCoreD
	retf
endp	LeftStripD

proc	RowCoreD	near
	mov	[StripDest],di
	mov	dx,3C5h
	mov	[StripPlane],4
L1ED1:
	mov	di,[StripDest]
	mov	bx,[StripPlane]
	mov	al,[byte ptr cs:bx+PlaneMask]
	out	dx,al
	lgs	si,[TileMapRaw]
	mov	ax,[StripCellRow]
	shl	ax,7
	add	ax,[StripCellCol]
	add	si,ax
	mov	[StripRowsLeft],51h
	mov	ax,[word ptr gs:si]
	add	si,80h
	xor	bh,bh
	mov	bl,al
	shl	bx,2
	add	bx,BlockPtrs
	mov	fs,[word ptr bx+2]
	mov	bx,[word ptr bx]
	add	bx,[StripColOfs]
	add	bx,[StripLineOfs]
	mov	cx,20h
	sub	cx,[StripColOfs]
	shr	cx,2
	sub	[StripRowsLeft],cl
	test	ah,80h
	jne	L1F7B
	cmp	di,4588h
	jbe	L1F37
L1F2D:
	cmp	di,4590h
	jbe	L1F59
	sub	di,3ABCh
L1F37:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1F4F
	or	al,[byte ptr StripCount+1]
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1F4F:
	add	bx,4
	inc	di
	dec	cl
	jne	L1F37
	jmp	L1F79
L1F59:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1F71
	or	al,[byte ptr StripCount+1]
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1F71:
	add	bx,4
	inc	di
	dec	cl
	jne	L1F2D
L1F79:
	jmp	L1FD9
L1F7B:
	cmp	di,4588h
	jbe	L1F8B
L1F81:
	cmp	di,4590h
	jbe	L1FB3
	sub	di,3ABCh
L1F8B:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1FA9
	cmp	al,7Fh
	jne	L1F98
	mov	al,1Fh
L1F98:
	or	al,[byte ptr StripCount+1]
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1FA9:
	add	bx,4
	inc	di
	dec	cl
	jne	L1F8B
	jmp	L1FD9
L1FB3:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L1FD1
	cmp	al,7Fh
	jne	L1FC0
	mov	al,1Fh
L1FC0:
	or	al,[byte ptr StripCount+1]
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L1FD1:
	add	bx,4
	inc	di
	dec	cl
	jne	L1F81
L1FD9:
	mov	ax,[word ptr gs:si]
	add	si,80h
	xor	bh,bh
	mov	bl,al
	shl	bx,2
	add	bx,BlockPtrs
	mov	fs,[word ptr bx+2]
	mov	bx,[word ptr bx]
	add	bx,[StripLineOfs]
	mov	cl,[StripRowsLeft]
	cmp	cl,8
	jle	L20C0
	mov	cl,8
	sub	[StripRowsLeft],cl
	test	ah,80h
	jne	L205F
	cmp	di,4588h
	jbe	L201A
L2010:
	cmp	di,4590h
	jbe	L203C
	sub	di,3ABCh
L201A:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L2032
	or	al,[byte ptr StripCount+1]
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L2032:
	add	bx,4
	inc	di
	dec	cl
	jne	L201A
	jmp	L205C
L203C:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L2054
	or	al,[byte ptr StripCount+1]
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L2054:
	add	bx,4
	inc	di
	dec	cl
	jne	L2010
L205C:
	jmp	L1FD9
L205F:
	cmp	di,4588h
	jbe	L206F
L2065:
	cmp	di,4590h
	jbe	L2097
	sub	di,3ABCh
L206F:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L208D
	cmp	al,7Fh
	jne	L207C
	mov	al,1Fh
L207C:
	or	al,[byte ptr StripCount+1]
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L208D:
	add	bx,4
	inc	di
	dec	cl
	jne	L206F
	jmp	L20BD
L2097:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L20B5
	cmp	al,7Fh
	jne	L20A4
	mov	al,1Fh
L20A4:
	or	al,[byte ptr StripCount+1]
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L20B5:
	add	bx,4
	inc	di
	dec	cl
	jne	L2065
L20BD:
	jmp	L1FD9
L20C0:
	test	ah,80h
	jne	L2119
	cmp	di,4588h
	jbe	L20D5
L20CB:
	cmp	di,4590h
	jbe	L20F7
	sub	di,3ABCh
L20D5:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L20ED
	or	al,[byte ptr StripCount+1]
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L20ED:
	add	bx,4
	inc	di
	dec	cl
	jne	L20D5
	jmp	L2117
L20F7:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L210F
	or	al,[byte ptr StripCount+1]
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L210F:
	add	bx,4
	inc	di
	dec	cl
	jne	L20CB
L2117:
	jmp	L2177
L2119:
	cmp	di,4588h
	jbe	L2129
L211F:
	cmp	di,4590h
	jbe	L2151
	sub	di,3ABCh
L2129:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L2147
	cmp	al,7Fh
	jne	L2136
	mov	al,1Fh
L2136:
	or	al,[byte ptr StripCount+1]
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L2147:
	add	bx,4
	inc	di
	dec	cl
	jne	L2129
	jmp	L2177
L2151:
	mov	al,[byte ptr fs:bx]
	cmp	al,0FFh
	je	L216F
	cmp	al,7Fh
	jne	L215E
	mov	al,1Fh
L215E:
	or	al,[byte ptr StripCount+1]
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+3ABCh],al
	mov	[byte ptr es:di+7578h],al
L216F:
	add	bx,4
	inc	di
	dec	cl
	jne	L211F
L2177:
	inc	[StripLineOfs]
	dec	[StripPlane]
	jne	L1ED1
	ret
endp	RowCoreD

proc	TopStripD	far
	mov	ax,[word ptr ScrollCol]
	and	ax,7
	shl	ax,2
	mov	[StripColOfs],ax
	mov	ax,[word ptr ScrollCol]
	shr	ax,3
	mov	[StripCellRow],ax
	mov	ax,[word ptr ScrollY]
	shr	ax,5
	shl	ax,1
	mov	[StripCellCol],ax
	mov	ax,[word ptr ScrollY]
	and	ax,1Fh
	shl	ax,5
	mov	[StripLineOfs],ax
	mov	ax,[word ptr 0E180h]
	sub	ax,[word ptr ScrollY]
	and	ax,80FFh
	mov	[StripCount],ax
	mov	es,[word ptr SegA000]
	mov	di,[word ptr PageBaseOfs]
	call	RowCoreD
	retf
endp	TopStripD

proc	BottomStripD	far
	mov	ax,[word ptr ScrollCol]
	and	ax,7
	shl	ax,2
	mov	[StripColOfs],ax
	mov	ax,[word ptr ScrollCol]
	shr	ax,3
	mov	[StripCellRow],ax
	mov	ax,[word ptr ScrollY]
	add	ax,0A6h
	mov	bx,ax
	shr	ax,5
	shl	ax,1
	mov	[StripCellCol],ax
	and	bx,1Fh
	shl	bx,5
	mov	[StripLineOfs],bx
	mov	ax,[word ptr 0E180h]
	sub	ax,0A6h
	sub	ax,[word ptr ScrollY]
	and	ax,80FFh
	mov	[StripCount],ax
	mov	es,[word ptr SegA000]
	mov	di,[word ptr PageBaseOfs]
	add	di,3678h
	cmp	di,4590h
	jbe	L221E
	sub	di,3ABCh
L221E:
	call	RowCoreD
	retf
endp	BottomStripD

	end
