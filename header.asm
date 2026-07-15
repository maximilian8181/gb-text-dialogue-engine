
INCLUDE "hardware.inc"
	rev_Check_hardware_inc 4.0
INCLUDE "common_defs.inc"

SECTION "Variables", WRAM0

vblankFlag:
	ds 1

new_len:
	ds 1

old_len:
	ds 1

line_counter:
	ds 1

row_1:
	ds 2

row_2:
	ds 2

row_3:
	ds 2

row_4:
	ds 2

SECTION "Input vars", HRAM

buttonState:
	ds 1

risingEdge:
	ds 1

SECTION "Interrupts", ROM0[$40]		; $0040 - Vblank

	jp vblankHandler
	ds 5, 0

SECTION "Header", ROM0[$100]

	; This is your ROM's entry point
	; You have 4 bytes of code to do... something
	di
	jp EntryPoint

	; Make sure to allocate some space for the header, so no important
	; code gets put there and later overwritten by RGBFIX.
	; RGBFIX is designed to operate over a zero-filled header, so make
	; sure to put zeros regardless of the padding value. (This feature
	; was introduced in RGBDS 0.4.0, but the -MG etc flags were also
	; introduced in that version.)
	ds $150 - @, 0

SECTION "Entry point", ROM0

EntryPoint:
	; Here is where the fun begins, happy coding :)
	call Setup

	ld hl, Font
	ld de, $8800
	ld bc, TOTAL_TILES*BYTES_PER_TILE
	call loadTiles

	ld hl, line
	ld de, $9841
	call WriteText

	ld hl, otherLine
	ld de, $9881
	call WriteText

	ld hl, otherOtherLine
	ld de, $98C1
	call WriteText

	ld hl, paragraph2
	ld de, $9C21
	call WriteDialogueScroll

	jr @

InterruptSetup:
	ld a, %00000001
	ld [rIE], a		; using ldh instead of ld should be better here :D
	reti

Setup:
	call InterruptSetup
	call ClearScreen
	call PrepWindow
	ret

PrepWindow:
	ld a, %11110001
	ld [rLCDC], a	; Window gets activated
	ld a, 7
	ld [rWX], a		; Window x-offset
	ld a, 96
	ld [rWY], a		; Window y-offset
	ret 

vblankHandler:
	push de
	push bc
	push hl
	push af
	call readButtons
	ld hl, vblankFlag
	ld a, 1
	ld [hl], a
	pop af
	pop hl
	pop bc
	pop de
	reti

waitVBlank:
	ld hl, vblankFlag
	xor a
	ld [hl], a
.wait:
	halt
	cp a, [hl]
	jr z, waitVBlank.wait
	ret

readButtons:
	ld a, $20
	ldh [rP1], a
	ldh a, [rP1]
	ldh a, [rP1]
	ldh a, [rP1]
	cpl 
	and $0F
	swap a
	ld b, a

	ld a, $10
	ldh [rP1], a
	ldh a, [rP1]
	ldh a, [rP1]
	ldh a, [rP1]
	cpl 
	and $0F

	or b

	ld b, a
	ldh a, [buttonState]
	xor b
	and b
	ldh [risingEdge], a
	
	ldh a, [risingEdge]
    and PADF_A
    jr z, .no_msg
    ld d, d
    jr .end_msg
    dw $6464
    dw $0000
    db "A WAS PRESSED!", 0
.end_msg:
.no_msg:

    ld a, b
    ldh [buttonState], a

    ld a, $30
    ldh [rP1], a

	ret

waitAPressed:
	ldh a, [risingEdge]
	cp PADF_A
	ret z
	halt
	jr waitAPressed

; WriteText func
; Input HL: Input text string to show on display
; Input DE: Position on screen where text will be placed at
WriteText:
	call SetupVidmem
	ld a, [hl]
	cp a, 0
	jr z, WriteText.end
	ld [de], a
	inc hl
	inc de
	jr WriteText
.end:
	ret

; WriteTextSlow func
; Input HL: Input text string to show on display
; Input DE: Position on screen where text will be placed at
WriteTextSlow:
.init:
	ld b, 0		; b is char counter
.loop:
	call SetupVidmem
	ld a, [hl]
	cp a, 0
	jr z, WriteTextSlow.end
	cp a, 10
	jr z, WriteTextSlow.reset
	ld [de], a
	inc hl
	inc de
	inc b
	push af
	push hl
	ld c, 2		; wait 2 frames to draw next char
	call WaitNFrames
	pop hl
	pop af
	jr WriteTextSlow.loop
.reset:
	push af
	push hl
	ld c, 90	; wait 90 frames to jump to next line
	call WaitNFrames
	pop hl
	pop af

	inc hl		; go to next char in paragraph

	ld a, e		
	sub a, b	; subtract char count from display address
	ld e, a		; form address low-byte

	push de
	push bc
	push hl
	ld h, d
	ld l, e
	ld e, $80
	call DrawLineH
	pop hl
	pop bc
	pop de
	ld b, 0		; make counter 0 again
	jr WriteTextSlow.loop
.end:
	ret

; WriteTextSlowScroll func
; Input HL: Input text string to show on display
; Input DE: Position on screen where text will be placed at
WriteTextSlowScroll:
.init:
	ld b, 0			; b is char counter
	ld a, 1
	ld [old_len], a	; old_len gets initialized to 1
	ld a, 0
	ld [line_counter], a	; line_counter gets initialized to 0
.setup_starting_row:
	push hl
	push de
	ld hl, row_2
	ld [hl], e
	inc hl			; Input address in DE gets stored in row_2
	ld [hl], d		; DE = row_2
	pop de
	pop hl
.setup_other_rows:
	push hl
	push de
	ld a, [row_2]
	ld l, a
	ld a, [row_2 + 1]		; row_1 = row_2 - $0020 (32)
	ld h, a
	ld de, $0020
	ld a, l
	sub a, e
	ld l, a
	ld a, h
	sbc a, d
	ld h, a
	ld a, l
	ld [row_1], a
	ld a, h
	ld [row_1 + 1], a

	ld a, [row_2]
	ld l, a
	ld a, [row_2 + 1]		; row_3 = row_2 + $0020 (32)
	ld h, a
	ld de, $0020
	add hl, de
	ld a, l
	ld [row_3], a
	ld a, h
	ld [row_3 + 1], a

	ld a, [row_2]
	ld l, a
	ld a, [row_2 + 1]		; row_4 = row_2 + $0040 (64)
	ld h, a
	ld de, $0040
	add hl, de
	ld a, l
	ld [row_4], a
	ld a, h
	ld [row_4 + 1], a
	pop de
	pop hl
.loop:
	call SetupVidmem
	ld a, [hl]
	cp a, 0
	jp z, WriteTextSlowScroll.end
	cp a, 10
	jp z, WriteTextSlowScroll.reset
	ld [de], a
	inc hl
	inc de
	inc b

	push af
	push hl
	ld c, 2		; wait 2 frames to draw next char
	call WaitNFrames
	pop hl
	pop af

	jp WriteTextSlowScroll.loop
.reset:
	;push af
	;push hl
	;ld c, 30	; wait 90 frames to jump to next line
	;call WaitNFrames
	;pop hl
	;pop af

	push af
	push bc
	call waitAPressed
	pop bc
	pop af

	ld a, b
	ld [new_len], a

	ld a, [line_counter]
	add a, 1
	ld [line_counter], a

	ld a, [line_counter]
	cp a, 2
	jr nc, WriteTextSlowScroll.begin_scroll
	jp WriteTextSlowScroll.go_to_next_line
.begin_scroll:
	push af
	push hl
	ld c, 30
	call WaitNFrames
	pop hl
	pop af

	push bc
	push de
	push hl
	ld hl, new_len		; copy content from row_4 to row_3
	ld b, [hl]
	ld a, [row_4]
	ld l, a
	ld a, [row_4 + 1]
	ld h, a
	ld a, [row_3]
	ld e, a
	ld a, [row_3 + 1]
	ld d, a
	call CopyLine

	ld hl, new_len		; erase content in row_4
	ld b, [hl]
	ld e, $80
	ld a, [row_4]
	ld l, a
	ld a, [row_4 + 1]
	ld h, a
	call DrawLineH
	pop hl
	pop de
	pop bc

	push bc
	push de
	push hl
	ld hl, old_len		; copy content from row_2 to row_1
	ld b, [hl]
	ld a, [row_2]
	ld l, a
	ld a, [row_2 + 1]
	ld h, a
	ld a, [row_1]
	ld e, a
	ld a, [row_1 + 1]
	ld d, a
	call CopyLine

	ld hl, old_len		; erase content in row_2
	ld b, [hl]
	ld e, $80
	ld a, [row_2]
	ld l, a
	ld a, [row_2 + 1]
	ld h, a
	call DrawLineH
	pop hl
	pop de
	pop bc

	push af
	push hl
	ld c, 30
	call WaitNFrames
	pop hl
	pop af

	push bc
	push de
	push hl
	ld hl, new_len		; copy content from row_3 to row_2
	ld b, [hl]
	ld a, [row_3]
	ld l, a
	ld a, [row_3 + 1]
	ld h, a
	ld a, [row_2]
	ld e, a
	ld a, [row_2 + 1]
	ld d, a
	call CopyLine

	ld hl, new_len		; erase content in row_3
	ld b, [hl]
	ld e, $80
	ld a, [row_3]
	ld l, a
	ld a, [row_3 + 1]
	ld h, a
	call DrawLineH

	ld hl, old_len		; erase content in row_1
	ld b, [hl]
	ld e, $80
	ld a, [row_1]
	ld l, a
	ld a, [row_1 + 1]
	ld h, a
	call DrawLineH
	pop hl
	pop de
	pop bc

	ld a, e		
	sub a, b	; subtract char count from display address
	ld e, a		; form address low-byte

	jr WriteTextSlowScroll.go_to_next_line
.go_to_next_line:
	inc hl		; go to next char in paragraph
.final_phase:
	ld a, [row_4]
	ld e, a
	ld a, [row_4 + 1]
	ld d, a

	push hl
	ld hl, new_len
	ld a, [new_len]
	ld [old_len], a
	pop hl

	ld b, 0		; make counter 0 again
	jp WriteTextSlowScroll.loop
.end:
	;push af
	;push hl
	;ld c, 30
	;call WaitNFrames
	;pop hl
	;pop af

	push af
	push bc
	call waitAPressed
	pop bc
	pop af

	ld a, [row_4]		; load row_4 to HL
	ld l, a
	ld a, [row_4 + 1]
	ld h, a

	ld a, b				; add to L char count in row_4
	ld c, a				; b contains char count of last line
	ld b, 0
	add hl, bc			; load result to L (row_4 + b)

	ld a, [row_1]		; load row_1 to DE
	ld e, a
	ld a, [row_1 + 1]
	ld d, a

	ld a, l
	sub a, e
	ld l, a

	ld a, h
	sbc a, d
	ld h, a				; now HL contains total num of tiles to erase

	ld e, $80
	ld b, l
	ld a, [row_1]
	ld l, a
	ld a, [row_1 + 1]
	ld h, a
	call DrawLineH		; erase all content from row_1 to row_4 + new_len

	ret 

; WriteDialogue func
; Does the same as the WriteText func,
; only this time text position is locked
; to one area in bgmap
; Input HL: Input text string to show on display
; Input DE: Destination address
WriteDialogue:
	call WriteTextSlow
	ret

; WriteDialogueScroll func
; Input HL: Input text string to show on display
; Input DE: Destination address
WriteDialogueScroll:
	call WriteTextSlowScroll
	ret

; Input C: Number of frames to wait for vblank
WaitNFrames:
	push bc
.loop
	call waitVBlank
	dec c
	jr nz, WaitNFrames.loop
	pop bc
	ret

; CopyLine func
; Input HL: Source address
; Input DE: Destination address
; Input B: Char count
CopyLine:
	call SetupVidmem
	ld a, [hl]
	ld [de], a
	inc hl
	inc de
	dec b
	jr nz, CopyLine
	ret