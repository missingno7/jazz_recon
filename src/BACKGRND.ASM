; BACKGRND.ASM - background strips: draws the one byte column or one pixel row of level background that
; a scroll step brings into view.  Assembler part of the unit Backgrnd (386 code).
;
; The video window is 81 byte columns (324 pixels) by 167 rows of unchained VGA memory and lies in a ring
; of three pages of RING_PAGE bytes (two display pages and a clean copy of the background).  Every byte is
; written to all three, at di, di+RING_PAGE and di+2*RING_PAGE; only di itself is kept inside the first page.
;
; Four variants, installed by PlayLevel according to the level theme.  They differ in what happens to the
; sky pixels (colour SKY) of the blocks:
;   Plain     nothing
;   Dark      blocks of map words with bit 15 set get BLACK instead
;   Gradient  as Dark, and all other sky pixels get the gradient colour of their level row (RowShade)
;   Water     as Dark, and everything below the water line gets the upper half of the palette (colour + 80h)
; Each variant has a column core and a row core, and one far entry point for each edge of the window.
;
; A core makes four passes.  The first writes pixel 0 of every group of four to all planes; the other three
; write pixels 1..3 to their own plane, leaving out bytes equal to SAME_AS_0, with which LoadBlocks has
; replaced every pixel that has the colour of pixel 0.
;
; Build: TASM /ml /m BACKGRND.ASM

	jumps
	ideal
	model	large,pascal
	P386

; video window
ROW_BYTES	=	84		; bytes in a video row
WINDOW_COLS	=	81		; byte columns in the window
WINDOW_ROWS	=	167		; pixel rows in the window
RING_PAGE	=	3ABCh		; one page of the ring: 179 rows
RING_LAST	=	4590h		; last start of a window row in the first page; beyond it the ring wraps
NOWRAP_COL	=	RING_LAST-32*ROW_BYTES	; a whole block column starting here cannot wrap
NOWRAP_ROW	=	RING_LAST-8	; a whole block row starting here cannot wrap
MAP_MASK_DATA	=	3C5h		; VGA sequencer data port (register 2, plane mask, is selected)

; blocks: 32x32 pixels, stored row by row
BLOCK_PIXELS	=	32
BLOCK_COLS	=	8		; byte columns in a block
MAP_DOWN	=	2		; distance of the map word below (the level map is stored by columns)
MAP_RIGHT	=	80h		; distance of the map word to the right
SAME_AS_0	=	0FFh		; block pixel: same colour as pixel 0 of its group of four
SKY		=	7Fh		; block pixel: sky
BLACK		=	1Fh
FIRST_SHADE	=	9Ch		; first colour of the sky gradient
WATER_HALF	=	80h		; added to a colour below the water line

	dataseg
	extrn	SegA000:word
	extrn	TileMapRaw:dword, BlockPtrs:dword	; level map; pictures of the 256 blocks
	extrn	RowShade:byte				; gradient colour of each level row
	extrn	PageBaseOfs:word			; video offset of the window
	extrn	ScrollCol:word, ScrollY:word		; window position: byte columns, pixel rows
	extrn	WaterLevel:word				; level row of the water line

	extrn	StripMapCol:word, StripMapRowOfs:word	; first map cell: column, 2 * row
	extrn	StripBlockX:word, StripPixelOfs:word	; first pixel inside its block: x, 32 * y
	extrn	StripDest:word		; video offset of the strip
	extrn	StripPass:word		; passes left
	extrn	StripLeft:byte	; bytes left after the current block
	extrn	StripShadeRow:word		; Gradient: level row after the current block
	extrn	StripWaterRows:word		; Water, column: rows left above the water line; row: high byte = WATER_HALF or 0
	extrn	StripWaterStart:word

	codeseg
	assume	ds:@data

	public	RightStripDark, LeftStripDark, TopStripDark, BottomStripDark
	public	RightStripPlain, LeftStripPlain, TopStripPlain, BottomStripPlain
	public	RightStripGradient, LeftStripGradient, TopStripGradient, BottomStripGradient
	public	RightStripWater, LeftStripWater, TopStripWater, BottomStripWater

PlaneMask	db	0,8,4,2,0Fh	; planes written, by the number of passes left (4..1)

; ---- pixels ----
; Pix...: one byte at fs:bx to es:di in the three pages, skipped if SAME_AS_0.

macro	Store
	mov	[byte ptr es:di],al
	mov	[byte ptr es:di+RING_PAGE],al
	mov	[byte ptr es:di+2*RING_PAGE],al
endm

macro	SkyTo	Colour			;; sky pixel -> Colour
	local	NotSky
	cmp	al,SKY
	jne	NotSky
	mov	al,Colour
NotSky:
endm

macro	WaterByRow			;; one row further down: is it below the water line?
	local	Above
	cmp	[StripWaterRows],0
	jns	Above
	add	al,WATER_HALF
Above:
endm

macro	PixPlain
	local	Skip
	mov	al,[byte ptr fs:bx]
	cmp	al,SAME_AS_0
	je	Skip
	Store
Skip:
endm

macro	PixBlack			;; sky -> black
	local	Skip
	mov	al,[byte ptr fs:bx]
	cmp	al,SAME_AS_0
	je	Skip
	SkyTo	BLACK
	Store
Skip:
endm

macro	PixShade			;; sky -> gradient colour in ch
	local	Skip
	mov	al,[byte ptr fs:bx]
	cmp	al,SAME_AS_0
	je	Skip
	SkyTo	ch
	Store
Skip:
endm

macro	PixWaterCol			;; column that may reach the water
	local	Skip
	mov	al,[byte ptr fs:bx]
	dec	[StripWaterRows]
	cmp	al,SAME_AS_0
	je	Skip
	WaterByRow
	Store
Skip:
endm

macro	PixWaterColBlack
	local	Skip
	mov	al,[byte ptr fs:bx]
	dec	[StripWaterRows]
	cmp	al,SAME_AS_0
	je	Skip
	SkyTo	BLACK
	WaterByRow
	Store
Skip:
endm

macro	PixWaterRow			;; row above or below the water line
	local	Skip
	mov	al,[byte ptr fs:bx]
	cmp	al,SAME_AS_0
	je	Skip
	or	al,[byte ptr StripWaterRows+1]
	Store
Skip:
endm

macro	PixWaterRowBlack
	local	Skip
	mov	al,[byte ptr fs:bx]
	cmp	al,SAME_AS_0
	je	Skip
	SkyTo	BLACK
	or	al,[byte ptr StripWaterRows+1]
	Store
Skip:
endm

; Step...: to the next byte of the strip.

macro	StepDown
	add	bx,BLOCK_PIXELS
	add	di,ROW_BYTES
endm

macro	StepDownShade			;; the gradient changes every second row: ah = 55h or 0AAh tells which
	local	Same
	StepDown
	rol	ah,1
	adc	ch,0
	jne	Same
	mov	ch,FIRST_SHADE		;; colour 0FFh is followed by the first one
Same:
endm

macro	StepRight
	add	bx,4
	inc	di
endm

; ---- runs ----

; Draws cl bytes of one block.  If the run cannot reach the end of the ring (di <= NoWrap) the fast loop does
; it; otherwise di is checked before every byte, until it has wrapped.
macro	Run	Pix, Step, NoWrap
	local	Check, Fast, Near_End, Done
	cmp	di,NoWrap
	jbe	Fast
Check:
	cmp	di,RING_LAST
	jbe	Near_End
	sub	di,RING_PAGE
Fast:
	Pix
	Step
	dec	cl
	jne	Fast
	jmp	Done
Near_End:
	Pix
	Step
	dec	cl
	jne	Check
Done:
endm

; The same for variants that treat map words with bit 15 set differently (pixel macro PixMarked).
; The other blocks leave through After.
macro	RunMarked	Pix, PixMarked, Step, NoWrap, After
	local	Marked
	test	ah,80h
	jne	Marked
	Run	Pix, Step, NoWrap
	jmp	After
Marked:
	Run	PixMarked, Step, NoWrap
endm

; ---- frame of a core ----

macro	BeginPasses
	mov	[StripDest],di
	mov	dx,MAP_MASK_DATA
	mov	[StripPass],4
endm

macro	SelectPlanes
	mov	di,[StripDest]
	mov	bx,[StripPass]
	mov	al,[byte ptr cs:bx+PlaneMask]
	out	dx,al
endm

macro	MapCell				;; gs:si = first map cell
	lgs	si,[TileMapRaw]
	mov	ax,[StripMapCol]
	shl	ax,7
	add	ax,[StripMapRowOfs]
	add	si,ax
endm

macro	NextBlock	Distance	;; ax = map word, fs:bx = picture of its block; gs:si to the next cell
	mov	ax,[word ptr gs:si]
	add	si,Distance
	xor	bh,bh
	mov	bl,al
	shl	bx,2
	add	bx,offset BlockPtrs
	mov	fs,[word ptr bx+2]
	mov	bx,[word ptr bx]
endm

macro	FirstPixel
	add	bx,[StripBlockX]
	add	bx,[StripPixelOfs]
endm

macro	RowsInFirst			;; cx = rows of the first block in the window
	mov	cx,BLOCK_PIXELS*BLOCK_PIXELS
	sub	cx,[StripPixelOfs]
	shr	cx,5
endm

macro	ColsInFirst			;; cx = byte columns of the first block in the window
	mov	cx,BLOCK_PIXELS
	sub	cx,[StripBlockX]
	shr	cx,2
endm

macro	NextPass	First, Pass	;; next of the four pixels
	inc	[First]
	dec	[StripPass]
	jne	Pass
endm

; ---- frame of an entry point ----

macro	FromLeft			;; strip starts at the left edge of the window
	mov	ax,[ScrollCol]
	and	ax,BLOCK_COLS-1
	shl	ax,2
	mov	[StripBlockX],ax
	mov	ax,[ScrollCol]
	shr	ax,3
	mov	[StripMapCol],ax
endm

macro	FromRight			;; strip on the right of the window: ScrollCol is not yet incremented
	mov	ax,[ScrollCol]
	add	ax,WINDOW_COLS
	mov	bx,ax
	and	ax,BLOCK_COLS-1
	shl	ax,2
	mov	[StripBlockX],ax
	shr	bx,3
	mov	[StripMapCol],bx
endm

macro	FromTop				;; strip starts at the top of the window
	mov	ax,[ScrollY]
	shr	ax,5
	shl	ax,1
	mov	[StripMapRowOfs],ax
	mov	ax,[ScrollY]
	and	ax,BLOCK_PIXELS-1
	shl	ax,5
	mov	[StripPixelOfs],ax
endm

macro	FromBottom			;; strip in the bottom row of the window: ScrollY is already incremented
	mov	ax,[ScrollY]
	add	ax,WINDOW_ROWS-1
	mov	bx,ax
	shr	ax,5
	shl	ax,1
	mov	[StripMapRowOfs],ax
	and	bx,BLOCK_PIXELS-1
	shl	bx,5
	mov	[StripPixelOfs],bx
endm

macro	Window				;; es:di = top left corner of the window in video memory
	mov	es,[SegA000]
	mov	di,[PageBaseOfs]
endm

macro	WindowAt	Distance	;; es:di = byte of the window
	local	Inside
	Window
	add	di,Distance
	cmp	di,RING_LAST
	jbe	Inside
	sub	di,RING_PAGE
Inside:
endm

; ---- Dark: sky pixels of marked map words are black ----

proc	ColumnCoreDark	near
	BeginPasses
@@Pass:
	SelectPlanes
	MapCell
	mov	[StripLeft],WINDOW_ROWS
	NextBlock	MAP_DOWN
	FirstPixel
	RowsInFirst
	sub	[StripLeft],cl
	RunMarked	PixPlain, PixBlack, StepDown, NOWRAP_COL, @@Block
@@Block:
	NextBlock	MAP_DOWN
	add	bx,[StripBlockX]
	mov	cl,[StripLeft]
	cmp	cl,BLOCK_PIXELS
	jbe	@@Last
	mov	cl,BLOCK_PIXELS
	sub	[StripLeft],cl
	RunMarked	PixPlain, PixBlack, StepDown, NOWRAP_COL, @@Block
	jmp	@@Block
@@Last:
	RunMarked	PixPlain, PixBlack, StepDown, NOWRAP_COL, @@Next
@@Next:
	NextPass	StripBlockX, @@Pass
	ret
endp	ColumnCoreDark

proc	RightStripDark	far
	FromRight
	FromTop
	WindowAt	WINDOW_COLS-1
	call	ColumnCoreDark
	retf
endp	RightStripDark

proc	LeftStripDark	far
	FromLeft
	FromTop
	Window
	call	ColumnCoreDark
	retf
endp	LeftStripDark

proc	RowCoreDark	near
	BeginPasses
@@Pass:
	SelectPlanes
	MapCell
	mov	[StripLeft],WINDOW_COLS
	NextBlock	MAP_RIGHT
	FirstPixel
	ColsInFirst
	sub	[StripLeft],cl
	RunMarked	PixPlain, PixBlack, StepRight, NOWRAP_ROW, @@Block
@@Block:
	NextBlock	MAP_RIGHT
	add	bx,[StripPixelOfs]
	mov	cl,[StripLeft]
	cmp	cl,BLOCK_COLS
	jle	@@Last
	mov	cl,BLOCK_COLS
	sub	[StripLeft],cl
	RunMarked	PixPlain, PixBlack, StepRight, NOWRAP_ROW, @@Block
	jmp	@@Block
@@Last:
	RunMarked	PixPlain, PixBlack, StepRight, NOWRAP_ROW, @@Next
@@Next:
	NextPass	StripPixelOfs, @@Pass
	ret
endp	RowCoreDark

proc	TopStripDark	far
	FromLeft
	FromTop
	Window
	call	RowCoreDark
	retf
endp	TopStripDark

proc	BottomStripDark	far
	FromLeft
	FromBottom
	WindowAt	(WINDOW_ROWS-1)*ROW_BYTES
	call	RowCoreDark
	retf
endp	BottomStripDark

; ---- Plain: all pixels as they are ----

proc	ColumnCorePlain	near
	BeginPasses
@@Pass:
	SelectPlanes
	MapCell
	mov	[StripLeft],WINDOW_ROWS
	NextBlock	MAP_DOWN
	FirstPixel
	RowsInFirst
	sub	[StripLeft],cl
	Run	PixPlain, StepDown, NOWRAP_COL
@@Block:
	NextBlock	MAP_DOWN
	add	bx,[StripBlockX]
	mov	cl,[StripLeft]
	cmp	cl,BLOCK_PIXELS
	jbe	@@Last
	mov	cl,BLOCK_PIXELS
	sub	[StripLeft],cl
	Run	PixPlain, StepDown, NOWRAP_COL
	jmp	@@Block
@@Last:
	Run	PixPlain, StepDown, NOWRAP_COL
	NextPass	StripBlockX, @@Pass
	ret
endp	ColumnCorePlain

proc	RightStripPlain	far
	FromRight
	FromTop
	WindowAt	WINDOW_COLS-1
	call	ColumnCorePlain
	retf
endp	RightStripPlain

proc	LeftStripPlain	far
	FromLeft
	FromTop
	Window
	call	ColumnCorePlain
	retf
endp	LeftStripPlain

proc	RowCorePlain	near
	BeginPasses
@@Pass:
	SelectPlanes
	MapCell
	mov	[StripLeft],WINDOW_COLS
	NextBlock	MAP_RIGHT
	FirstPixel
	ColsInFirst
	sub	[StripLeft],cl
	Run	PixPlain, StepRight, NOWRAP_ROW
@@Block:
	NextBlock	MAP_RIGHT
	add	bx,[StripPixelOfs]
	mov	cl,[StripLeft]
	cmp	cl,BLOCK_COLS
	jle	@@Last
	mov	cl,BLOCK_COLS
	sub	[StripLeft],cl
	Run	PixPlain, StepRight, NOWRAP_ROW
	jmp	@@Block
@@Last:
	Run	PixPlain, StepRight, NOWRAP_ROW
	NextPass	StripPixelOfs, @@Pass
	ret
endp	RowCorePlain

proc	TopStripPlain	far
	FromLeft
	FromTop
	Window
	call	RowCorePlain
	retf
endp	TopStripPlain

proc	BottomStripPlain	far
	FromLeft
	FromBottom
	WindowAt	(WINDOW_ROWS-1)*ROW_BYTES
	call	RowCorePlain
	retf
endp	BottomStripPlain

; ---- Gradient: sky gradient ----
; ch is the gradient colour of the current row.  Marked blocks do not count it, so it is reloaded after them.

macro	ShadeAt	RowVar			;; ch = gradient colour of a level row
	mov	bx,[RowVar]
	mov	ch,[byte ptr bx+RowShade]
endm

proc	ColumnCoreGradient	near
	BeginPasses
@@Pass:
	mov	bx,[ScrollY]
	mov	[StripShadeRow],bx
	mov	ch,[byte ptr bx+RowShade]
	SelectPlanes
	MapCell
	mov	[StripLeft],WINDOW_ROWS
	NextBlock	MAP_DOWN
	FirstPixel
	mov	al,ch			; RowsInFirst needs cx
	RowsInFirst
	add	[StripShadeRow],cx
	sub	[StripLeft],cl
	mov	ch,al
	test	ah,80h
	jne	@@FirstMarked
	mov	ax,[ScrollY]
	and	ax,1
	and	ax,ax
	mov	ah,55h			; even row: the colour changes after the next row
	je	@@Even
	rol	ah,1
@@Even:
	Run	PixShade, StepDownShade, NOWRAP_COL
	jmp	@@Block
@@FirstMarked:
	Run	PixBlack, StepDown, NOWRAP_COL
	ShadeAt	StripShadeRow
@@Block:
	NextBlock	MAP_DOWN
	add	bx,[StripBlockX]
	mov	cl,[StripLeft]
	cmp	cl,BLOCK_PIXELS
	jbe	@@Last
	add	[StripShadeRow],BLOCK_PIXELS
	mov	cl,BLOCK_PIXELS
	sub	[StripLeft],cl
	test	ah,80h
	jne	@@Marked
	mov	ah,55h
	Run	PixShade, StepDownShade, NOWRAP_COL
	jmp	@@Block
@@Marked:
	Run	PixBlack, StepDown, NOWRAP_COL
	ShadeAt	StripShadeRow
	jmp	@@Block
@@Last:
	test	ah,80h
	jne	@@LastMarked
	mov	ah,55h
	Run	PixShade, StepDownShade, NOWRAP_COL
	jmp	@@Next
@@LastMarked:
	Run	PixBlack, StepDown, NOWRAP_COL
@@Next:
	NextPass	StripBlockX, @@Pass
	ret
endp	ColumnCoreGradient

proc	RightStripGradient	far
	FromRight
	FromTop
	WindowAt	WINDOW_COLS-1
	call	ColumnCoreGradient
	retf
endp	RightStripGradient

proc	LeftStripGradient	far
	FromLeft
	FromTop
	Window
	call	ColumnCoreGradient
	retf
endp	LeftStripGradient

proc	RowCoreGradient	near		; in: ch = gradient colour of the row
	BeginPasses
@@Pass:
	SelectPlanes
	MapCell
	mov	[StripLeft],WINDOW_COLS
	NextBlock	MAP_RIGHT
	FirstPixel
	mov	al,ch			; ColsInFirst needs cx
	ColsInFirst
	sub	[StripLeft],cl
	mov	ch,al
	RunMarked	PixShade, PixBlack, StepRight, NOWRAP_ROW, @@Block
@@Block:
	NextBlock	MAP_RIGHT
	add	bx,[StripPixelOfs]
	mov	cl,[StripLeft]
	cmp	cl,BLOCK_COLS
	jle	@@Last
	mov	cl,BLOCK_COLS
	sub	[StripLeft],cl
	RunMarked	PixShade, PixBlack, StepRight, NOWRAP_ROW, @@Block
	jmp	@@Block
@@Last:
	RunMarked	PixShade, PixBlack, StepRight, NOWRAP_ROW, @@Next
@@Next:
	NextPass	StripPixelOfs, @@Pass
	ret
endp	RowCoreGradient

proc	TopStripGradient	far
	FromLeft
	FromTop
	ShadeAt	ScrollY
	Window
	call	RowCoreGradient
	retf
endp	TopStripGradient

proc	BottomStripGradient	far
	FromLeft
	FromBottom
	mov	bx,[ScrollY]
	add	bx,WINDOW_ROWS-1
	mov	ch,[byte ptr bx+RowShade]
	WindowAt	(WINDOW_ROWS-1)*ROW_BYTES
	call	RowCoreGradient
	retf
endp	BottomStripGradient

; ---- Water ----
; The rows above the water line are WaterLevel - (row of the strip); a negative count means below it.

proc	ColumnCoreWater	near
	BeginPasses
@@Pass:
	mov	bx,[StripWaterStart]
	mov	[StripWaterRows],bx
	SelectPlanes
	MapCell
	mov	[StripLeft],WINDOW_ROWS
	NextBlock	MAP_DOWN
	FirstPixel
	RowsInFirst
	sub	[StripLeft],cl
	RunMarked	PixWaterCol, PixWaterColBlack, StepDown, NOWRAP_COL, @@Block
@@Block:
	NextBlock	MAP_DOWN
	add	bx,[StripBlockX]
	mov	cl,[StripLeft]
	cmp	cl,BLOCK_PIXELS
	jbe	@@Last
	mov	cl,BLOCK_PIXELS
	sub	[StripLeft],cl
	RunMarked	PixWaterCol, PixWaterColBlack, StepDown, NOWRAP_COL, @@Block
	jmp	@@Block
@@Last:
	RunMarked	PixWaterCol, PixWaterColBlack, StepDown, NOWRAP_COL, @@Next
@@Next:
	NextPass	StripBlockX, @@Pass
	ret
endp	ColumnCoreWater

proc	RightStripWater	far
	FromRight
	FromTop
	mov	ax,[WaterLevel]
	sub	ax,[ScrollY]
	mov	[StripWaterStart],ax
	WindowAt	WINDOW_COLS-1
	call	ColumnCoreWater
	retf
endp	RightStripWater

proc	LeftStripWater	far
	FromLeft
	FromTop
	mov	ax,[WaterLevel]
	sub	ax,[ScrollY]
	mov	[StripWaterStart],ax
	Window
	call	ColumnCoreWater
	retf
endp	LeftStripWater

proc	RowCoreWater	near
	BeginPasses
@@Pass:
	SelectPlanes
	MapCell
	mov	[StripLeft],WINDOW_COLS
	NextBlock	MAP_RIGHT
	FirstPixel
	ColsInFirst
	sub	[StripLeft],cl
	RunMarked	PixWaterRow, PixWaterRowBlack, StepRight, NOWRAP_ROW, @@Block
@@Block:
	NextBlock	MAP_RIGHT
	add	bx,[StripPixelOfs]
	mov	cl,[StripLeft]
	cmp	cl,BLOCK_COLS
	jle	@@Last
	mov	cl,BLOCK_COLS
	sub	[StripLeft],cl
	RunMarked	PixWaterRow, PixWaterRowBlack, StepRight, NOWRAP_ROW, @@Block
	jmp	@@Block
@@Last:
	RunMarked	PixWaterRow, PixWaterRowBlack, StepRight, NOWRAP_ROW, @@Next
@@Next:
	NextPass	StripPixelOfs, @@Pass
	ret
endp	RowCoreWater

proc	TopStripWater	far
	FromLeft
	FromTop
	mov	ax,[WaterLevel]
	sub	ax,[ScrollY]
	and	ax,80FFh		; high byte = WATER_HALF or 0
	mov	[StripWaterRows],ax
	Window
	call	RowCoreWater
	retf
endp	TopStripWater

proc	BottomStripWater	far
	FromLeft
	FromBottom
	mov	ax,[WaterLevel]
	sub	ax,WINDOW_ROWS-1
	sub	ax,[ScrollY]
	and	ax,80FFh
	mov	[StripWaterRows],ax
	WindowAt	(WINDOW_ROWS-1)*ROW_BYTES
	call	RowCoreWater
	retf
endp	BottomStripWater

end
