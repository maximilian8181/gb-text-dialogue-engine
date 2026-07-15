
INCLUDE "hardware.inc"
    rev_Check_hardware_inc 4.0

SECTION "Utils", ROM0

; SetupVidmem func
; Unlocks video memory so it can be freely used while in modes 0 and 1
SetupVidmem::
	ld a, [rSTAT]		; ld a, [rLY]
	and %00000010		; cp 144
	jr nz, SetupVidmem
	ret

; DrawLineH func
; Input E: Tile id to write to display memory
; Input B: Line length (horizontally)
; Input HL: Display memory address where writing should begin
DrawLineH::
	call SetupVidmem
	ld [hl], e		; ld [hl+], a == ld [hl], a; inc hl
	inc hl 
	dec b
	jr nz, DrawLineH
	ret

; DrawLineV func
; Input E: Tile id to write to display memory
; Input B: Line length (vertically)
; Input HL: Display memory address where writing should begin
DrawLineV::
	call SetupVidmem
	ld [hl], e
	ld a, e
	ld de, $0020
	add hl, de
	ld e, a
	dec b
	jr nz, DrawLineV
	ret

; DrawTriangle func
; Input E: Tile id to write to display memory
; Input B: Size of triangle
; Input HL: Display memory address where writing should begin
DrawTriangle::
.validate_sizes:
	ld a, b		; check if triangle size is smaller than 1 or bigger or equal than 33
	cp a, 1		; if, so, jump to .end (size cannot be smaller than 1 or bigger or equal than 33)
	jr c, DrawTriangle.end ; if b < 1, jump to .end
	cp a, 33
	jr nc, DrawTriangle.end ; if b >= 33, jump to .end
.begin_drawing:
	ld c, b
.outerLoop:
	call SetupVidmem
	ld [hl], e
	inc hl
	dec c
	jr nz, DrawTriangle.outerLoop
	jr z, DrawTriangle.innerLoop
.innerLoop:
	;ld d, e		; copy tile id in E to D 
	ld a, l		; load address right byte in L into A (e.g. L = 05 -> A = 05)
	sub a, b	; return to beginning of scanline (B = 05 -> A = A - B -> A = 05 - 05 = 00)
	add a, $20	; add $20 to A (e.g. A = A + 20 -> 00 + 20 -> A = 20)
	cp a, $00	; ask if A equals 00
	jr z, DrawTriangle.add_to_h		; if true, jump to add_to_h
	jr nz, DrawTriangle.theRest		; otherwise, jump to theRest
.add_to_h:
	inc h		; H = H + 1
	jr DrawTriangle.theRest
.theRest:
	ld l, a		; load number in A into L. New address is formed in HL (e.g. before: 9800; after: 9820)
	;ld a, d		; load tile id in D again into A
	dec b		; number of tiles to draw gets decremented
	ld c, b		; copy number in B to C
	jr nz, DrawTriangle.outerLoop
.end:
	ret

; ClearScreen func
; Clears the screen
ClearScreen::
	ld e, $7F
	ld b, 32
	ld c, b
	ld hl, $9800
.loop:
	call DrawLineH	; calls DrawLineH
	ld b, 32		; loads B with 32 again because WriteLine decrements it until B is equal to 0
	dec c			; c-- | loop each one of the 32 rows of the bgmap
	jr nz, ClearScreen.loop	; loop until c == 0
	ret

; loadTiles func
; Input HL: Tiles' origin address
; Input DE: First tile's byte destination address
; Input BC: Total bytes to copy
loadTiles::
	call SetupVidmem
	ld a, [hl]		; copy byte in HL to A
	ld [de], a		; copy byte in A to DE
	inc hl			; point to next tile byte
	inc de			; point to next tile cell
	dec bc			; decrement byte counter
	ld a, b			; and check
	or a, c			; if it has reached 0
	jr nz, loadTiles	; if not, loop again
	ret

; DrawCastle func
; Draws a castle
DrawCastle::
	ld e, $0f
	ld b, 4
	ld hl, $9862
	call DrawLineH

	ld b, 4
	ld hl, $9868
	call DrawLineH

	ld b, 4
	ld hl, $986E
	call DrawLineH

	ld e, $02
	ld b, 9
	ld hl, $9882
	call DrawLineV

	ld b, 9
	ld hl, $9891
	call DrawLineV

	ld e, $0c
	ld b, 16
	ld hl, $99A2
	call DrawLineH

	ld e, $02
	ld b, 2
	ld hl, $9885
	call DrawLineV

	ld b, 2
	ld hl, $9888
	call DrawLineV

	ld b, 2
	ld hl, $988B
	call DrawLineV

	ld b, 2
	ld hl, $988E
	call DrawLineV

	ld e, $0c
	ld b, 4
	ld hl, $98C5
	call DrawLineH

	ld b, 4
	ld hl, $98CB
	call DrawLineH

	ld e, $16
	ld b, 1
	ld hl, $9905
	call DrawLineH

	ld b, 1
	ld hl, $9945
	call DrawLineH

	ld b, 1
	ld hl, $990E
	call DrawLineH

	ld b, 1
	ld hl, $994E
	call DrawLineH

	ld e, $0c
	ld b, 4
	ld hl, $9948
	call DrawLineH

	ld e, $02
	ld b, 2
	ld hl, $9968
	call DrawLineV

	ld b, 2
	ld hl, $996B
	call DrawLineV

	ret