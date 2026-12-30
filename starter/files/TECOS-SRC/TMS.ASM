; VDP presence probe. BEh is VRAM
; data, BFh control. Console and
; graphics entries are in vdp.asm.


; Write and read 3FFFh twice under DI.
; Z: both patterns matched. Changes AF,
; B and the byte at VRAM 3FFFh.

TMSINIT:
  ld a,$5A       ; Complementary
                 ; patterns.
  call TMSTRY
  ret nz
  ld a,$A5

; Write pattern A to VRAM 3FFFh and read
; it back. Return A=readback, B=pattern,
; flags from CP B. Keeps C, DE, HL and
; I. Raw pairs have no local interrupt
; guard. VRAM and address/prefetch state
; are not restored.

TMSTRY:
  ld b,a
  ld a,$FF
  out (VDPCTL),a
  ld a,$3F+$40
  out (VDPCTL),a
  ld a,b
  out (VDPDAT),a
  ld a,$FF
  out (VDPCTL),a
  ld a,$3F
  out (VDPCTL),a
  in a,(VDPDAT)
  cp b
  ret
