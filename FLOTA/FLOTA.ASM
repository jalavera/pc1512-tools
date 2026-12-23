; =====================================================================
;  FLOTA  -  enfonsar la flota per a GEM desktop 2 (Amstrad PC1512)
;  Versio 0.8
;
;  Compilar:  python3 build.py FLOTA.ASM FLOTA.APP   (requereix nasm)
;
;  Regles com al VAIXELLS (Turbo Pascal): graella de 8 columnes (A-H) per
;  10 files, nou vaixells (5,4,3,3,2,2,1,1,1) rectes, en diagonal si
;  l'opcio ho permet. Primer el jugador posa els vaixells fent clic als
;  dos extrems; despres es dispara alternativament contra l'ordinador.
;  Opcions: torn extra en tocar, diagonals, nivell de l'ordinador
;  (facil, normal, dificil), respostes automatiques o manuals, so.
;  Crides GEM:  AES -> INT EFh, CX=200, ES:BX   VDI -> CX=473h, DS:DX
; =====================================================================

%include "exe.inc"

; ---------- geometria (px dins de la finestra) ----------
CW      equ 32                  ; amplada d'una casella
CELH      equ 13                  ; alcada (vora compartida: 12 d'interior)
GX0     equ 44                  ; graella del jugador
GX1     equ 340                 ; graella enemiga
GY0     equ 24
GSY     equ 160
TXTC    equ 12                  ; color dels textos de titol i estat                 ; linia d'estat
BG      equ 5                   ; color de fons (cian)
CDELAY  equ 12                  ; retard abans del tret de l'ordinador (x 50 ms)
TICK_MS equ 50

TIPUS_FIN   equ 0003h
WF_WORKXYWH equ 4
WF_FIRSTXYWH equ 11
WF_NEXTXYWH equ 12
WF_NAME     equ 2
WM_REDRAW   equ 20
WM_CLOSED   equ 22
MU_EVT      equ 51              ; MU_KEYBD | MU_BUTTON | MU_MESAG | MU_TIMER

%macro AES 5
        call aes_t
        db %1, %2, %3, %4, %5
%endmacro

%macro VDI 3-4 0
        call vdi_t
        db %1, %2, %3, %4
%endmacro

%macro OB 12                    ; next head tail type flags state spec_lo spec_hi x y w h
        dw %1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12
%endmacro

; =====================================================================
inici:
        mov ax, cs
        mov ds, ax
        mov es, ax
        cld
        mov di, fi_imatge
        mov cx, fi_bss - fi_imatge
        xor al, al
        rep stosb
        call init_punters

        AES 10,0,1,0,0                  ; appl_init
        cmp ax, -1
        jne .g1
        jmp dos_fi
.g1:    AES 77,0,5,0,0                  ; graf_handle
        mov [vhandle], ax

        mov di, intin                   ; v_opnvwk
        mov cx, 10
        mov ax, 1
        rep stosw
        mov word [intin+20], 2
        VDI 100,0,11
        mov ax, [contrl+12]
        mov [vhandle], ax
        or ax, ax
        jnz .g2
        mov ax, msg_vdi
        call alerta
        jmp aes_fi
.g2:    mov word [intin], 2             ; vswr_mode: transparent
        VDI 32,0,1
        mov word [intin], 0             ; alineacio: esquerra, dalt
        mov word [intin+2], 5
        VDI 39,0,2
        mov word [intin], 1
        VDI 104,0,1                     ; vsf_perimeter

        call fes_menu
        mov word [int_in], 1
        mov word [addr_in], menu_tree
        mov [addr_in+2], ds
        AES 30,1,1,1,0                  ; menu_bar
        mov word [int_in], 0
        mov word [int_in+2], WF_WORKXYWH
        AES 104,2,5,0,0
        mov si, int_out+2
        mov di, escr
        mov cx, 4
        rep movsw
        mov si, escr
        mov di, int_in+2
        mov cx, 4
        rep movsw
        mov word [int_in], TIPUS_FIN
        AES 100,5,1,0,0                 ; wind_create
        or ax, ax
        jns .g3
        mov ax, msg_win
        call alerta
        jmp vdi_fi
.g3:    mov [whandle], ax

        call posa_wh
        mov word [int_in+2], WF_NAME
        mov word [int_in+4], titol
        mov [int_in+6], ds
        mov word [int_in+8], 0
        mov word [int_in+10], 0
        AES 105,6,1,0,0

        call posa_wh
        mov si, escr
        mov di, int_in+2
        mov cx, 4
        rep movsw
        AES 101,5,1,0,0                 ; wind_open

        call posa_wh
        mov word [int_in+2], WF_WORKXYWH
        AES 104,2,5,0,0
        mov ax, [int_out+2]
        mov [ox], ax
        mov ax, [int_out+4]
        mov [oy], ax
        mov ax, [int_out+6]
        mov [ww], ax
        mov ax, [int_out+8]
        mov [wh], ax
        call clip_work

        mov ah, 0
        int 1Ah
        mov [seed], dx
        mov word [nz], 0ACE1h
        mov word [o_extra], 1
        mov word [o_diag], 1
        mov word [o_lev], 2
        mov word [o_auto], 0
        mov word [o_so], 1
        call marques
        AES 79,0,5,0,0
        mov ax, [int_out+6]
        mov [mn_prevb], ax
        call new_game
        call redraw_all

; ---------- bucle principal ----------
main_loop:
.lp:    call wait_ev
        mov ax, [int_out]
        test ax, 16
        jz .nm
        mov ax, [msgbuf]
        cmp ax, WM_REDRAW
        jne .m2
        call redraw_rects
        jmp .lp
.m2:    cmp ax, WM_CLOSED
        jne .m3
        call ask_quit
        jmp .lp
.m3:    cmp ax, 10
        jne .lp
        call menu_sel
        jmp .lp
.nm:    mov ax, [int_out]
        test ax, 1
        jz .nt
        mov al, [int_out+10]
        call do_key
        jmp .lp
.nt:    mov ax, [int_out]
        test ax, 2
        jz .tk
        call mouse_poll
.tk:    mov ax, [int_out]
        test ax, 32
        jz .lp
        call on_tick
        jmp .lp

wait_ev:
        mov di, int_in
        mov cx, 16
        xor ax, ax
        rep stosw
        mov word [int_in], MU_EVT
        mov word [int_in+2], 1
        mov word [int_in+4], 1
        mov word [int_in+6], 1
        mov word [int_in+28], TICK_MS
        mov word [int_in+30], 0
        mov word [addr_in], msgbuf
        mov [addr_in+2], ds
        AES 25,16,7,1,0
        ret

; tecles: N nova, A vaixells a l'atzar, Q o ESC sortir
do_key:
        cmp al, 'N'
        je .nw
        cmp al, 'n'
        je .nw
        cmp al, 'A'
        je .at
        cmp al, 'a'
        je .at
        cmp al, 'Q'
        je .q
        cmp al, 'q'
        je .q
        cmp al, 27
        je .q
        ret
.nw:    jmp accio_nova
.at:    jmp accio_atzar
.q:     jmp ask_quit

; confirma: partida en marxa (gst 1 o 2)? AX = avis; CF=1 si es cancel.la
confirma:
        cmp word [gst], 1
        je .q
        cmp word [gst], 2
        jne .ok
.q:     mov word [int_in], 2
        mov [addr_in], ax
        mov [addr_in+2], ds
        AES 52,1,1,1,0
        call sync_mouse
        cmp word [int_out], 1
        je .ok
        stc
        ret
.ok:    clc
        ret

accio_nova:
        mov ax, msg_nova
        call confirma
        jc .no
        call new_game
        call redraw_all
.no:    ret

accio_atzar:
        cmp word [gst], 0
        je .ok
        call snd_err
        ret
.ok:    call neteja_jug
        mov word [p_q], 0
        call po_all
        mov word [pv], 10
        call pinta_jug
        jmp finish_place

; ---------- rellotge: torn de l'ordinador i ratoli ----------
on_tick:
        cmp word [gst], 2
        jne .ck
        cmp word [cdelay], 0
        je .ct
        dec word [cdelay]
        jmp .ck
.ct:    call comp_turn
.ck:    call mouse_poll
        ret

sync_mouse:                             ; no ha de trepitjar la resposta del form_alert
        push word [int_out]
        AES 79,0,5,0,0
        mov ax, [int_out+6]
        mov [mn_prevb], ax
        pop word [int_out]
        ret

mouse_poll:
        AES 79,0,5,0,0
        mov ax, [int_out+2]
        mov [mn_mx], ax
        mov ax, [int_out+4]
        mov [mn_my], ax
        mov ax, [int_out+6]
        mov bx, [mn_prevb]
        mov [mn_prevb], ax
        not bx
        and ax, bx
        test ax, 1
        jz .r
        call click_at
.r:     ret

; clic a (mn_mx, mn_my)
click_at:
        mov ax, [mn_my]
        sub ax, [oy]
        sub ax, GY0
        js .out
        xor dx, dx
        mov bx, CELH
        div bx
        cmp ax, 10
        jae .out
        mov [c_y], ax
        mov ax, [mn_mx]
        sub ax, [ox]
        cmp word [gst], 0
        jne .play
        sub ax, GX0
        js .out
        xor dx, dx
        mov bx, CW
        div bx
        cmp ax, 8
        jae .out
        mov [c_x], ax
        jmp place_click
.play:  cmp word [gst], 1
        jne .out
        sub ax, GX1
        js .out
        xor dx, dx
        mov bx, CW
        div bx
        cmp ax, 8
        jae .out
        mov [c_x], ax
        jmp play_click
.out:   ret

; =====================================================================
;  COL.LOCACIO DELS VAIXELLS DEL JUGADOR
; =====================================================================
place_click:
        mov bx, [pv]
        dec bx
        mov al, [lv+bx]
        xor ah, ah
        mov [pl], ax
        cmp ax, 1
        jne .multi
        mov ax, [c_x]
        mov [p_x], ax
        mov ax, [c_y]
        mov [p_y], ax
        mov word [p_sx], 0
        mov word [p_sy], 0
        jmp col_loca
.multi: cmp word [phave], 0
        jne .second
        mov ax, [c_x]
        mov [px], ax
        mov ax, [c_y]
        mov [py], ax
        mov word [phave], 1
        call idx_c
        mov [pend], ax
        mov word [dq], 0
        mov [dix], ax
        call draw1
        mov ax, s_altre
        jmp set_stat
.second:
        mov ax, [c_x]
        sub ax, [px]
        mov [ddx], ax
        mov ax, [c_y]
        sub ax, [py]
        mov [ddy], ax
        or ax, [ddx]
        jnz .nc
        call cancela_pend               ; mateix clic: anul.la
        jmp prompt_ship
.nc:    mov cx, [pl]
        dec cx                          ; CX = L-1
        mov ax, [ddx]
        call abs_ax
        or ax, ax
        jz .xo
        cmp ax, cx
        jne .bad
.xo:    mov ax, [ddy]
        call abs_ax
        or ax, ax
        jz .yo
        cmp ax, cx
        jne .bad
.yo:    cmp word [o_diag], 0
        jne .dg
        cmp word [ddx], 0
        je .dg
        cmp word [ddy], 0
        jne .bad
.dg:    mov ax, [px]
        mov [p_x], ax
        mov ax, [py]
        mov [p_y], ax
        mov ax, [ddx]
        call sgn_ax
        mov [p_sx], ax
        mov ax, [ddy]
        call sgn_ax
        mov [p_sy], ax
        jmp col_loca
.bad:   call cancela_pend
        call snd_err
        mov ax, s_long
        jmp set_stat

cancela_pend:
        mov word [phave], 0
        mov ax, [pend]
        mov word [dq], 0
        mov [dix], ax
        jmp draw1

abs_ax: cwd
        xor ax, dx
        sub ax, dx
        ret
sgn_ax: or ax, ax
        jz .r
        js .n
        mov ax, 1
        ret
.n:     mov ax, -1
.r:     ret

idx_c:  mov ax, [c_y]                   ; AX = c_y*8 + c_x
        shl ax, 1
        shl ax, 1
        shl ax, 1
        add ax, [c_x]
        ret

; posa el vaixell pv amb p_x,p_y,p_sx,p_sy,pl al tauler del jugador
col_loca:
        mov word [p_q], 0
        mov ax, [pv]
        mov [p_v], ax
        mov ax, [pl]
        mov [p_l], ax
        call posa
        or al, al
        jnz .ok
        mov word [phave], 0
        mov ax, [pend]
        mov word [dq], 0
        mov [dix], ax
        call draw1
        call snd_err
        mov ax, s_dup
        jmp set_stat
.ok:    mov word [phave], 0
        call hide_m
        mov word [dq], 0
        mov cx, [pl]
        xor si, si
.d:     push cx
        mov ax, [p_sy]
        imul si
        add ax, [p_y]
        shl ax, 1
        shl ax, 1
        shl ax, 1
        mov bx, ax
        mov ax, [p_sx]
        imul si
        add ax, [p_x]
        add ax, bx
        mov [dix], ax
        call draw_cell
        inc si
        pop cx
        loop .d
        call show_m
        call snd_pose
        inc word [pv]
        cmp word [pv], 9
        jbe prompt_ship
        jmp finish_place

prompt_ship:
        mov bx, [pv]
        dec bx
        mov al, [lv+bx]
        cmp al, 1
        jne .m
        mov ax, s_p1
        jmp set_stat
.m:     add al, '0'
        mov [s_pm+36], al
        mov ax, s_pm
        jmp set_stat

; tots els vaixells posats: confirmacio
finish_place:
        mov ax, msg_ok
        mov [addr_in], ax
        mov [addr_in+2], ds
        mov word [int_in], 1
        AES 52,1,1,1,0
        call sync_mouse
        cmp word [int_out], 1
        je .go
        call neteja_jug
        mov word [pv], 1
        mov word [phave], 0
        call pinta_jug
        jmp prompt_ship
.go:    mov word [gst], 1
        call upd_atzar
        mov ax, s_torn
        jmp set_stat

neteja_jug:
        mov di, tb
        mov cx, 80
        xor al, al
        rep stosb
        ret

pinta_jug:                              ; repinta les 80 caselles del jugador
        call hide_m
        mov word [dq], 0
        mov word [dix], 0
.l:     call draw_cell
        inc word [dix]
        cmp word [dix], 80
        jb .l
        call show_m
        ret

; =====================================================================
;  TRETS
; =====================================================================
play_click:
        call idx_c
        mov [six], ax
        mov bx, ax
        cmp byte [mb+80+bx], 0
        je .ok
        call snd_err
        mov ax, s_ja
        jmp set_stat
.ok:    mov word [sq], 1
        call shoot
        mov si, p_tu
        call msg_res
        cmp word [fin], 0
        jne game_over
        cmp byte [shot_res], 'A'
        je .ord
        cmp word [o_extra], 0
        je .ord
        mov si, s_extra                 ; torn extra
        call cat_stat
        ret
.ord:   mov word [gst], 2
        mov word [cdelay], CDELAY
        ret

comp_turn:
        call tria_tret
        mov ax, [a_pick]
        mov [six], ax
        mov word [sq], 0
        call result
        mov [exp_res], al
        cmp word [o_auto], 0
        jne .go
        call ask_result
.go:    call shoot
        mov si, p_ord
        call msg_res
        cmp word [fin], 0
        jne game_over
        cmp byte [shot_res], 'A'
        je .t
        cmp word [o_extra], 0
        je .t
        mov word [cdelay], CDELAY
        ret
.t:     mov word [gst], 1
        mov si, s_torn2
        call cat_stat
        ret

; ask_result: l'ordinador pregunta que ha passat (mode manual).
; Sense finestra: la pregunta i tres botons (en negatiu) a la linia d'estat,
; i la casella es marca al taulell propi.
ask_result:
        mov ax, [six]
        mov [hl], ax
        mov word [ask_on], 1
        mov word [hl_on], 1
        mov word [ask_t], 0
        mov word [dq], 0
        mov ax, [six]
        mov [dix], ax
        call draw1
        mov si, q_pre
        call ask_txt
.w:     call wait_ev
        mov ax, [int_out]
        test ax, 16
        jz .nm
        mov ax, [msgbuf]
        cmp ax, WM_REDRAW
        jne .m2
        call redraw_rects
        jmp .w
.m2:    cmp ax, WM_CLOSED
        jne .m3
        call ask_quit
        jmp .w
.m3:    cmp ax, 10
        jne .w
        mov bx, [msgbuf+6]
        mov [int_in], bx
        mov word [int_in+2], 1
        mov word [addr_in], menu_tree
        mov [addr_in+2], ds
        AES 33,2,1,1,0
        cmp word [msgbuf+8], 21
        jne .w
        call ask_quit
        jmp .w
.nm:    mov ax, [int_out]
        test ax, 1
        jz .mo
        mov al, [int_out+10]
        cmp al, 27
        je .qt
        and al, 0DFh
        cmp al, 'Q'
        je .qt
        mov bx, 0
        cmp al, 'A'
        je .ans
        inc bx
        cmp al, 'T'
        je .ans
        inc bx
        cmp al, 'E'
        je .ans
.mo:    mov ax, [int_out]
        test ax, 32
        jz .pm
        inc word [ask_t]                ; parpelleig lent del marc
        cmp word [ask_t], 10
        jb .pm
        mov word [ask_t], 0
        xor word [hl_on], 1
        mov word [dq], 0
        mov ax, [six]
        mov [dix], ax
        call draw1
.pm:    AES 79,0,5,0,0
        mov ax, [int_out+2]
        mov [mn_mx], ax
        mov ax, [int_out+4]
        mov [mn_my], ax
        mov ax, [int_out+6]
        mov bx, [mn_prevb]
        mov [mn_prevb], ax
        not bx
        and ax, bx
        test ax, 1
        jz .w
        mov ax, [mn_my]
        sub ax, [oy]
        cmp ax, GSY-2
        jl .w
        cmp ax, GSY+9
        jg .w
        mov ax, [mn_mx]
        sub ax, [ox]
        xor bx, bx
.bt:    mov si, bx
        shl si, 1
        add si, bx
        shl si, 1                       ; 6 bytes per boto
        cmp ax, [btn+si]
        jb .nx
        cmp ax, [btn+si+2]
        ja .nx
        jmp .ans
.nx:    inc bx
        cmp bx, 3
        jb .bt
        jmp .w
.qt:    call ask_quit
        jmp .w
.ans:   mov al, [rtab+bx]
        cmp al, [exp_res]
        je .ok
        call snd_err
        mov si, q_pre2
        call ask_txt
        jmp .w
.ok:    mov word [ask_on], 0
        mov word [hl], -1
        mov word [hl_on], 0
        ret

; ask_txt: estat = SI + casella + text de pregunta
ask_txt:
        mov di, sbuf
        call cat
        mov ax, [six]
        call fmt_cell
        mov si, q_post
        call cat
        mov byte [di], 0
        mov ax, sbuf
        jmp set_stat

; botons de resposta (negatius) a la linia d'estat
draw_btns:
        xor bx, bx
.b:     mov si, bx
        shl si, 1
        add si, bx
        shl si, 1
        mov ax, [btn+si]
        add ax, [ox]
        mov [fr_x1], ax
        mov ax, [btn+si+2]
        add ax, [ox]
        mov [fr_x2], ax
        mov ax, GSY-2
        add ax, [oy]
        mov [fr_y1], ax
        mov ax, GSY+9
        add ax, [oy]
        mov [fr_y2], ax
        mov word [fr_col], 1
        push bx
        push si
        call fill_rect
        pop si
        pop bx
        mov ax, [btn+si]
        add ax, 6
        mov si, [btn+si+4]
        push bx
        mov bx, GSY
        mov word [tx_c], 0
        call txt_at
        mov word [tx_c], 1
        pop bx
        inc bx
        cmp bx, 3
        jb .b
        ret
btn:    dw 424,480,b_a
        dw 490,546,b_t
        dw 556,632,b_e
b_a:    db "Aigua",0
b_t:    db "Tocat",0
b_e:    db "Enfonsat",0
tx_c:   dw 1
hl:     dw -1
ask_on: dw 0
hl_on:  dw 0
ask_t:  dw 0
rtab:   db 'A','T','E'

; result: sq,six -> AL = 'A','T','E' (sense canviar res)
result:
        call base_idx
        mov al, [tb+di]
        or al, al
        jz .a
        xor ah, ah
        mov bx, ax                      ; id
        mov ax, [sq]
        mov cx, 10
        mul cx
        add ax, bx
        mov si, ax
        mov cl, [ee+si]
        inc cl
        mov al, [lv+bx-1]
        cmp cl, al
        jae .e
        mov al, 'T'
        ret
.e:     mov al, 'E'
        ret
.a:     mov al, 'A'
        ret

base_idx:                               ; DI = sq*80 + six
        mov ax, [sq]
        mov cx, 80
        mul cx
        add ax, [six]
        mov di, ax
        ret

; shoot: dispara a (sq,six); shot_res, fin; dibuixa
shoot:
        call result
        mov [shot_res], al
        call base_idx
        call hide_m
        mov bl, [tb+di]
        or bl, bl
        jnz .hit
        mov byte [mb+di], 1
        jmp .dr
.hit:   mov byte [mb+di], 2
        xor bh, bh
        mov ax, [sq]
        mov cx, 10
        mul cx
        add ax, bx
        mov si, ax
        inc byte [ee+si]
        cmp byte [shot_res], 'E'
        jne .dr
        mov bx, [sq]
        inc byte [enf+bx]
        cmp byte [enf+bx], 9
        jne .nf
        mov word [fin], 1
.nf:    mov ax, [sq]                    ; marca tot el vaixell com a enfonsat
        mov cx, 80
        mul cx
        mov si, ax
        mov bl, [tb+di]
        mov cx, 80
        xor dx, dx
.m:     mov bh, [tb+si]
        cmp bh, bl
        jne .nx
        push si
        mov [dx_t], dx
        mov byte [mb+si], 3
        pop si
        push bx
        push cx
        push dx
        push si
        mov ax, [sq]
        mov [dq], ax
        mov ax, [dx_t]
        mov [dix], ax
        call draw_cell
        pop si
        pop dx
        pop cx
        pop bx
.nx:    inc si
        inc dx
        loop .m
        call draw_titles
.dr:    mov ax, [sq]
        mov [dq], ax
        mov ax, [six]
        mov [dix], ax
        call draw_cell
        call show_m
        mov al, [shot_res]
        jmp snd_res

; ---------- final de partida ----------
game_over:
        mov word [gst], 3
        mov byte [rev], 1
        call hide_m                     ; ensenya els vaixells enemics que queden
        mov word [dq], 1
        mov word [dix], 0
.l:     call draw_cell
        inc word [dix]
        cmp word [dix], 80
        jb .l
        call show_m
        cmp byte [enf+1], 9
        jne .perd
        call snd_win
        mov ax, msg_guany
        jmp .a
.perd:  call snd_lose
        mov ax, msg_perd
.a:     mov [addr_in], ax
        mov [addr_in+2], ds
        mov word [int_in], 1
        AES 52,1,1,1,0
        call sync_mouse
        cmp word [int_out], 1
        jne .no
        call new_game
        call redraw_all
        ret
.no:    mov ax, s_fi
        jmp set_stat

; =====================================================================
;  INTEL.LIGENCIA DE L'ORDINADOR (nomes mira el tauler 0 i M0)
; =====================================================================
tria_tret:
        mov di, pes
        mov cx, 80
        xor ax, ax
        rep stosw
        cmp word [o_lev], 2
        jne .n3
        call pesa_veins
.n3:    cmp word [o_lev], 3
        jne .pk
        call pesa_pos
.pk:    mov word [a_best], -1
        mov word [a_eq], 0
        xor si, si
.l:     cmp byte [mb+si], 0
        jne .nx
        mov bx, si
        shl bx, 1
        mov ax, [pes+bx]
        cmp ax, [a_best]
        jle .eq
        mov [a_best], ax
        mov word [a_eq], 0
.eq:    cmp ax, [a_best]
        jne .nx
        inc word [a_eq]
        push si
        mov bx, [a_eq]
        call rand_n
        pop si
        or ax, ax
        jnz .nx
        mov [a_pick], si
.nx:    inc si
        cmp si, 80
        jb .l
        ret

; estocat: AX=x, BX=y (amb signe) -> AL=1 si M0 = 2 (tocat)
estocat:
        cmp ax, 0
        jl .n
        cmp ax, 7
        jg .n
        cmp bx, 0
        jl .n
        cmp bx, 9
        jg .n
        shl bx, 1
        shl bx, 1
        shl bx, 1
        add bx, ax
        cmp byte [mb+bx], 2
        jne .n
        mov al, 1
        ret
.n:     xor al, al
        ret

pesa_veins:
        mov word [a_j], 0
.j:     mov word [a_i], 0
.i:     mov ax, [a_j]
        shl ax, 1
        shl ax, 1
        shl ax, 1
        add ax, [a_i]
        mov [a_idx], ax
        mov bx, ax
        cmp byte [mb+bx], 0
        jne .ni
        mov word [a_d], 0
.d:     mov bx, [a_d]
        cmp word [o_diag], 0
        jne .ok
        test bx, 1
        jnz .nd
.ok:    mov al, [dxt+bx]
        cbw
        mov [a_ddx], ax
        mov al, [dyt+bx]
        cbw
        mov [a_ddy], ax
        mov ax, [a_i]
        add ax, [a_ddx]
        mov bx, [a_j]
        add bx, [a_ddy]
        call estocat
        or al, al
        jz .nd
        mov bx, [a_idx]
        shl bx, 1
        inc word [pes+bx]
        mov ax, [a_ddx]
        shl ax, 1
        add ax, [a_i]
        mov bx, [a_ddy]
        shl bx, 1
        add bx, [a_j]
        call estocat
        or al, al
        jz .nd
        mov bx, [a_idx]
        shl bx, 1
        add word [pes+bx], 20
.nd:    inc word [a_d]
        cmp word [a_d], 8
        jb .d
.ni:    inc word [a_i]
        cmp word [a_i], 8
        jb .i
        inc word [a_j]
        cmp word [a_j], 10
        jb .j
        ret

; pesa_pos: de quantes maneres pot haver-hi cada vaixell no enfonsat
pesa_pos:
        mov word [a_v], 1
.v:     mov bx, [a_v]
        mov al, [lv+bx-1]
        xor ah, ah
        mov [a_ll], ax
        mov cl, [ee+bx]                 ; E[0][v]
        cmp cl, al
        jae .nv
        mov word [a_j], 0
.j:     mov word [a_i], 0
.i:     mov word [a_d], 0
.d:     mov bx, [a_d]
        or bx, bx
        jz .okd
        cmp word [a_ll], 1
        jbe .nd
.okd:   cmp bx, 2
        jb .okd2
        cmp word [o_diag], 0
        je .nd
.okd2:  mov al, [dirs+bx]
        xor ah, ah
        mov bx, ax
        mov [a_dd], bx
        mov al, [dxt+bx]
        cbw
        mov [a_ddx], ax
        mov al, [dyt+bx]
        cbw
        mov [a_ddy], ax
        mov cx, [a_ll]
        dec cx
        mov ax, [a_ddx]
        imul cx
        add ax, [a_i]
        mov [a_cx], ax
        mov ax, [a_ddy]
        imul cx
        add ax, [a_j]
        mov [a_cy], ax
        mov byte [a_ok], 1
        cmp word [a_cx], 0
        jl .bad
        cmp word [a_cx], 7
        jg .bad
        cmp word [a_cy], 0
        jl .bad
        cmp word [a_cy], 9
        jg .bad
        mov word [a_tc], 0
        mov word [a_k], 0
.k:     mov ax, [a_k]
        cmp ax, [a_ll]
        jae .kd
        call a_cell                     ; BX = index de la casella k
        mov al, [mb+bx]
        cmp al, 1
        je .bad
        cmp al, 3
        je .bad
        cmp al, 2
        jne .kn
        inc word [a_tc]
.kn:    inc word [a_k]
        jmp .k
.kd:    mov ax, 1
        cmp word [a_tc], 0
        je .w
        mov ax, [a_tc]
        mov cx, 40
        mul cx
        sub ax, 20
.w:     mov [a_w], ax
        mov word [a_k], 0
.s:     mov ax, [a_k]
        cmp ax, [a_ll]
        jae .nd
        call a_cell
        cmp byte [mb+bx], 0
        jne .sn
        shl bx, 1
        mov ax, [a_w]
        add [pes+bx], ax
.sn:    inc word [a_k]
        jmp .s
.bad:   ; no hi cap
.nd:    inc word [a_d]
        cmp word [a_d], 4
        jb .d
        inc word [a_i]
        cmp word [a_i], 8
        jb .i
        inc word [a_j]
        cmp word [a_j], 10
        jb .j
.nv:    inc word [a_v]
        cmp word [a_v], 9
        jbe .v
        ret

; a_cell: BX = index (y*8+x) de la casella k del vaixell (a_i,a_j,a_dd)
a_cell:
        mov bx, [a_dd]
        mov al, [dxt+bx]
        cbw
        imul word [a_k]
        add ax, [a_i]
        push ax
        mov bx, [a_dd]
        mov al, [dyt+bx]
        cbw
        imul word [a_k]
        add ax, [a_j]
        shl ax, 1
        shl ax, 1
        shl ax, 1
        pop bx
        add bx, ax
        ret

; =====================================================================
;  COL.LOCACIO DE VAIXELLS (posa, ordinador a l'atzar)
; =====================================================================
; posa: p_q,p_v,p_l,p_x,p_y,p_sx,p_sy -> AL=1 si hi ha cabut
posa:
        mov ax, [p_l]
        dec ax
        mov cx, ax
        imul word [p_sx]
        add ax, [p_x]
        mov [p_ex], ax
        mov ax, cx
        imul word [p_sy]
        add ax, [p_y]
        mov [p_ey], ax
        cmp word [p_ex], 0
        jl .no
        cmp word [p_ex], 7
        jg .no
        cmp word [p_ey], 0
        jl .no
        cmp word [p_ey], 9
        jg .no
        mov word [p_k], 0
.c:     call p_cell
        cmp byte [tb+bx], 0
        jne .no
        inc word [p_k]
        mov ax, [p_k]
        cmp ax, [p_l]
        jb .c
        mov word [p_k], 0
.w:     call p_cell
        mov al, [p_v]
        mov [tb+bx], al
        inc word [p_k]
        mov ax, [p_k]
        cmp ax, [p_l]
        jb .w
        mov al, 1
        ret
.no:    xor al, al
        ret

p_cell:                                 ; BX = q*80 + y*8 + x de la casella k
        mov ax, [p_k]
        imul word [p_sy]
        add ax, [p_y]
        shl ax, 1
        shl ax, 1
        shl ax, 1
        mov bx, ax
        mov ax, [p_k]
        imul word [p_sx]
        add ax, [p_x]
        add bx, ax
        cmp word [p_q], 0
        je .r
        add bx, 80
.r:     ret

; po_all: posa els 9 vaixells al tauler p_q a l'atzar
po_all:
        mov word [po_v], 1
.v:     mov bx, [po_v]
        mov al, [lv+bx-1]
        xor ah, ah
        mov [p_l], ax
        mov [p_v], bx
.try:   mov bx, 8
        call rand_n
        mov [p_x], ax
        mov bx, 10
        call rand_n
        mov [p_y], ax
        mov bx, 8
        call rand_n
        mov [po_d], ax
        cmp word [o_diag], 0
        jne .dd
        and word [po_d], 6
.dd:    mov word [po_k], 0
.k:     mov bx, [po_d]
        mov al, [dxt+bx]
        cbw
        mov [p_sx], ax
        mov al, [dyt+bx]
        cbw
        mov [p_sy], ax
        call posa
        or al, al
        jnz .ok
        cmp word [o_diag], 0
        je .d2
        inc word [po_d]
        jmp .dm
.d2:    add word [po_d], 2
.dm:    and word [po_d], 7
        inc word [po_k]
        cmp word [po_k], 8
        jb .k
        jmp .try
.ok:    inc word [po_v]
        cmp word [po_v], 9
        jbe .v
        ret

rnd:    mov ax, [seed]
        mov dx, 25173
        mul dx
        add ax, 13849
        mov [seed], ax
        ret
rand_n: push dx                         ; BX = n -> AX en 0..n-1
        call rnd
        mul bx
        mov ax, dx
        pop dx
        ret

; =====================================================================
;  PARTIDA NOVA
; =====================================================================
new_game:
        mov di, tb
        mov cx, 160
        xor al, al
        rep stosb
        mov di, mb
        mov cx, 160
        rep stosb
        mov di, ee
        mov cx, 24                      ; ee (22) i enf (2)
        rep stosb
        mov word [gst], 0
        mov word [pv], 1
        mov word [phave], 0
        mov word [fin], 0
        mov byte [rev], 0
        mov word [p_q], 1
        call po_all
        mov ax, s_pm
        mov bx, [pv]
        mov byte [s_pm+36], '5'
        mov word [stat_ptr], s_pm
        jmp upd_atzar

; menu: 'Vaixells a l'atzar' nomes mentre es col.loquen els vaixells
upd_atzar:
        mov word [int_in], 19
        xor ax, ax
        cmp word [gst], 0
        jne .d
        inc ax
.d:     mov [int_in+2], ax
        mov word [addr_in], menu_tree
        mov [addr_in+2], ds
        AES 32,2,1,1,0                  ; menu_ienable
        ret

; =====================================================================
;  DIBUIX
; =====================================================================
redraw_all:
        call hide_m
        mov word [fr_col], BG
        mov ax, [ox]
        mov [fr_x1], ax
        mov ax, [oy]
        mov [fr_y1], ax
        mov ax, [ox]
        add ax, [ww]
        dec ax
        mov [fr_x2], ax
        mov ax, [oy]
        add ax, [wh]
        dec ax
        mov [fr_y2], ax
        call fill_rect
        call draw_titles
        call draw_labels
        mov word [dq], 0
        mov word [dix], 0
.c:     call draw_cell
        inc word [dix]
        cmp word [dix], 80
        jb .c
        mov word [dq], 1
        mov word [dix], 0
.d:     call draw_cell
        inc word [dix]
        cmp word [dix], 80
        jb .d
        call draw_status
        call show_m
        ret

; titols amb el compte d'enfonsats
draw_titles:
        mov word [t_q], 0
.q:     mov bx, [t_q]
        mov ax, GX0
        cmp bx, 0
        je .g
        mov ax, GX1
.g:     mov [t_x], ax
        push ax
        mov ax, [t_x]
        mov bx, 1
        mov cx, [t_x]
        add cx, 255
        mov dx, 11
        call bg_rect
        pop ax
        mov di, sbuf
        mov si, t_jug
        cmp word [t_q], 0
        je .s
        mov si, t_ene
.s:     call cat
        mov si, t_enf
        call cat
        mov bx, [t_q]
        mov al, [enf+bx]
        add al, '0'
        mov [di], al
        inc di
        mov si, t_de9
        call cat
        mov byte [di], 0
        mov ax, [t_x]
        mov bx, 3
        mov si, sbuf
        mov word [tx_c], TXTC           ; text blau fosc
        call txt_at
        mov word [tx_c], 1
        inc word [t_q]
        cmp word [t_q], 2
        jb .q
        ret

; lletres de columna i numeros de fila
draw_labels:
        mov word [t_q], 0
.q:     mov ax, GX0
        cmp word [t_q], 0
        je .g
        mov ax, GX1
.g:     mov [t_x], ax
        xor si, si
.c:     mov ax, si
        mov cx, CW
        mul cx
        add ax, [t_x]
        add ax, 13
        mov bx, GY0-10
        mov bx, si
        add bl, 'A'
        mov [lbuf], bl
        mov byte [lbuf+1], 0
        push si
        mov bx, GY0-11
        mov si, lbuf
        call txt_at
        pop si
        inc si
        cmp si, 8
        jb .c
        xor si, si
.r:     mov bx, si
        mov byte [lbuf], ' '
        mov al, bl
        add al, '1'
        mov [lbuf+1], al
        cmp si, 9
        jne .o
        mov byte [lbuf], '1'
        mov byte [lbuf+1], '0'
.o:     mov byte [lbuf+2], 0
        mov ax, si
        mov cx, CELH
        mul cx
        add ax, GY0+3
        mov bx, ax
        mov ax, [t_x]
        sub ax, 20
        push si
        mov si, lbuf
        call txt_at
        pop si
        inc si
        cmp si, 10
        jb .r
        inc word [t_q]
        cmp word [t_q], 2
        jb .q
        ret

; linia d'estat
set_stat:
        mov [stat_ptr], ax
        call hide_m
        call draw_status
        jmp show_m

draw_status:
        mov ax, 0
        mov bx, GSY-3
        mov cx, [ww]
        dec cx
        mov dx, GSY+10
        call bg_rect
        mov ax, 8
        mov bx, GSY
        mov si, [stat_ptr]
        or si, si
        jz .r
        mov word [tx_c], TXTC           ; text blau fosc
        call txt_at
        mov word [tx_c], 1
.r:     cmp word [ask_on], 0
        je .q
        call draw_btns
.q:     ret

; afegeix SI a l'estat actual (sbuf ja conte el missatge)
cat_stat:
        mov di, sbuf
.f:     cmp byte [di], 0
        je .e
        inc di
        jmp .f
.e:     call cat
        mov byte [di], 0
        mov ax, sbuf
        jmp set_stat

; msg_res: SI=prefix, six, shot_res -> estat "prefix C5: AIGUA!"
msg_res:
        mov di, sbuf
        call cat
        mov ax, [six]
        call fmt_cell
        mov byte [di], ':'
        inc di
        mov byte [di], ' '
        inc di
        mov si, w_aigua
        cmp byte [shot_res], 'A'
        je .w
        mov si, w_tocat
        cmp byte [shot_res], 'T'
        je .w
        mov si, w_enf
.w:     call cat
        mov byte [di], 0
        mov ax, sbuf
        jmp set_stat

; cat: copia SI a [DI] (sense el zero) i avanca DI
cat:    mov al, [si]
        or al, al
        jz .r
        mov [di], al
        inc si
        inc di
        jmp cat
.r:     ret

; fmt_cell: AX = index 0..79 -> lletra + numero a [DI]
fmt_cell:
        mov bx, ax
        and bx, 7
        add bl, 'A'
        mov [di], bl
        inc di
        mov cl, 3
        shr ax, cl
        inc al
        cmp al, 10
        jb .u
        mov byte [di], '1'
        mov byte [di+1], '0'
        add di, 2
        ret
.u:     add al, '0'
        mov [di], al
        inc di
        ret

; bg_rect: AX,BX,CX,DX relatius -> omple amb el color de fons
bg_rect:
        add ax, [ox]
        add bx, [oy]
        add cx, [ox]
        add dx, [oy]
        mov [fr_x1], ax
        mov [fr_y1], bx
        mov [fr_x2], cx
        mov [fr_y2], dx
        mov word [fr_col], BG
        jmp fill_rect

; draw1: dibuixa una casella (dq, dix) amb el ratoli amagat
draw1:  call hide_m
        call draw_cell
        jmp show_m

; draw_cell: dq (0 jugador, 1 enemic), dix (0..79)
draw_cell:
        call draw_cell0
        cmp word [dq], 0
        jne .r
        mov ax, [dix]
        cmp ax, [hl]
        jne .r
        cmp word [hl_on], 0
        je .r
        mov word [fr_col], 2            ; marc negre de la casella en vermell (1 pixel)
        mov ax, [dcx1]
        mov [fr_x1], ax
        mov ax, [dcx2]
        mov [fr_x2], ax
        mov ax, [dcy1]
        mov [fr_y1], ax
        mov [fr_y2], ax
        call fill_rect                  ; dalt
        mov ax, [dcy2]
        mov [fr_y1], ax
        mov [fr_y2], ax
        call fill_rect                  ; baix
        mov ax, [dcy1]
        mov [fr_y1], ax
        mov ax, [dcx1]
        mov [fr_x1], ax
        mov [fr_x2], ax
        call fill_rect                  ; esquerra
        mov ax, [dcx2]
        mov [fr_x1], ax
        mov [fr_x2], ax
        call fill_rect                  ; dreta
.r:     ret

draw_cell0:
        mov ax, [dix]
        and ax, 7
        mov bx, CW
        mul bx
        mov bx, GX0
        cmp word [dq], 0
        je .g
        mov bx, GX1
.g:     add ax, bx
        add ax, [ox]
        mov [dcx1], ax
        add ax, CW
        mov [dcx2], ax
        mov ax, [dix]
        mov cl, 3
        shr ax, cl
        mov bx, CELH
        mul bx
        add ax, GY0
        add ax, [oy]
        mov [dcy1], ax
        add ax, CELH
        mov [dcy2], ax
        mov word [fr_col], 1            ; marc negre
        mov ax, [dcx1]
        mov [fr_x1], ax
        mov ax, [dcy1]
        mov [fr_y1], ax
        mov ax, [dcx2]
        mov [fr_x2], ax
        mov ax, [dcy2]
        mov [fr_y2], ax
        call fill_rect
        ; color i marca
        mov ax, [dq]
        mov bx, 80
        mul bx
        add ax, [dix]
        mov di, ax
        mov al, [mb+di]                 ; m
        mov ah, [tb+di]                 ; t (numero de vaixell)
        mov word [d_col], 4             ; mar
        mov byte [d_in], 0FFh
        mov word [d_mk], 0
        xor bx, bx
        mov bl, ah
        or bl, bl
        jz .nsh
        cmp word [dq], 0
        je .vis
        cmp byte [rev], 0
        jne .vis
        cmp al, 3
        jne .nsh                        ; vaixell enemic no enfonsat: no es veu
.vis:   mov dl, [scol+bx]               ; cada vaixell, d'un color
        xor dh, dh
        mov [d_col], dx
        mov dl, [icol+bx]
        mov [d_in], dl
.nsh:   cmp al, 1
        je .dot
        cmp al, 2
        jb .pd                          ; casella intacta
        mov word [d_mk], 2              ; tocat o enfonsat: X
        mov ax, [d_col]
        cmp ax, 4
        jne .vc
        mov word [d_xc], 2              ; vaixell enemic tocat i sense enfonsar: X vermella sobre el mar
        jmp .pd
.vc:    mov word [d_xc], 1
        cmp ax, 1
        jne .pd
        mov word [d_xc], 0              ; vaixell negre: X blanca
        jmp .pd
.dot:   mov word [d_mk], 1              ; aigua: punt blanc
.pd:    cmp word [dq], 0
        jne .go
        cmp word [phave], 0
        je .go
        mov ax, [dix]
        cmp ax, [pend]
        jne .go
        mov word [d_col], 7             ; extrem triat
.go:    mov ax, [d_col]
        mov [fr_col], ax
        mov ax, [dcx1]
        inc ax
        mov [fr_x1], ax
        mov ax, [dcy1]
        inc ax
        mov [fr_y1], ax
        mov ax, [dcx2]
        dec ax
        mov [fr_x2], ax
        mov ax, [dcy2]
        dec ax
        mov [fr_y2], ax
        call fill_rect
        cmp byte [d_in], 0FFh
        je .ni
        xor ax, ax
        mov al, [d_in]
        mov [fr_col], ax                ; quadret interior (vaixells d'1)
        mov ax, [dcx1]
        add ax, 11
        mov [fr_x1], ax
        add ax, 9
        mov [fr_x2], ax
        mov ax, [dcy1]
        add ax, 4
        mov [fr_y1], ax
        add ax, 4
        mov [fr_y2], ax
        call fill_rect
.ni:    mov ax, [d_mk]
        or ax, ax
        jz .r
        mov word [bm_sy], 1
        cmp ax, 1
        jne .xx
        mov word [bm_w], 5
        mov word [bm_s], 2
        mov word [bm_c], 0
        mov ax, [dcx1]
        add ax, 11
        mov [bm_x], ax
        mov ax, [dcy1]
        add ax, 4
        mov [bm_y], ax
        mov si, bm_dot
        mov cx, 5
        jmp draw_bmp
.xx:    mov word [bm_w], 7
        mov word [bm_s], 3
        mov ax, [d_xc]
        mov [bm_c], ax
        mov ax, [dcx1]
        add ax, 6
        mov [bm_x], ax
        mov ax, [dcy1]
        add ax, 3
        mov [bm_y], ax
        mov si, bm_x7
        mov cx, 7
        jmp draw_bmp
.r:     ret

; draw_bmp: SI files (words), CX files; bm_w, bm_s, bm_sy, bm_x, bm_y, bm_c
draw_bmp:
        mov [bm_ptr], si
        mov [bm_n], cx
        mov word [bm_r], 0
.row:   mov ax, [bm_r]
        cmp ax, [bm_n]
        jae .done
        mov bx, ax
        shl bx, 1
        add bx, [bm_ptr]
        mov ax, [bx]
        mov [bm_row], ax
        mov word [bm_c0], 0
.col:   mov ax, [bm_c0]
        cmp ax, [bm_w]
        jae .nr
        mov cx, [bm_w]
        sub cx, ax
        dec cx
        mov bx, [bm_row]
        shr bx, cl
        test bl, 1
        jz .skip
        mov ax, [bm_c0]
        mov [bm_rs], ax
.ext:   inc word [bm_c0]
        mov ax, [bm_c0]
        cmp ax, [bm_w]
        jae .emit
        mov cx, [bm_w]
        sub cx, ax
        dec cx
        mov bx, [bm_row]
        shr bx, cl
        test bl, 1
        jnz .ext
.emit:  mov ax, [bm_rs]
        mul word [bm_s]
        add ax, [bm_x]
        mov [fr_x1], ax
        mov ax, [bm_c0]
        mul word [bm_s]
        add ax, [bm_x]
        dec ax
        mov [fr_x2], ax
        mov ax, [bm_r]
        mul word [bm_sy]
        add ax, [bm_y]
        mov [fr_y1], ax
        add ax, [bm_sy]
        dec ax
        mov [fr_y2], ax
        mov ax, [bm_c]
        mov [fr_col], ax
        call fill_rect
        jmp .col
.skip:  inc word [bm_c0]
        jmp .col
.nr:    inc word [bm_r]
        jmp .row
.done:  ret

bm_dot: dw 0b00100, 0b01110, 0b11111, 0b01110, 0b00100
bm_x7:  dw 0b1000001, 0b0100010, 0b0010100, 0b0001000, 0b0010100, 0b0100010, 0b1000001

fill_rect:
        mov word [intin], 1
        VDI 23,0,1
        mov ax, [fr_col]
        mov [intin], ax
        VDI 25,0,1
        mov ax, [fr_x1]
        mov bx, [fr_y1]
        mov cx, [fr_x2]
        mov dx, [fr_y2]
        jmp rect2

; txt_at: AX,BX = posicio relativa, SI = text zero-terminat (negre)
txt_at:
        add ax, [ox]
        add bx, [oy]
        mov [tx_x], ax
        mov [tx_y], bx
        mov [tx_s], si
        mov ax, [tx_c]
        mov [intin], ax
        VDI 22,0,1
        mov si, [tx_s]
        mov di, si
        xor cx, cx
.n:     cmp byte [di], 0
        je .e
        inc di
        inc cx
        jmp .n
.e:     mov ax, [tx_x]
        mov bx, [tx_y]
        jmp gtext

hide_m: mov word [int_in], 256
        AES 78,1,1,0,0
        ret
show_m: mov word [int_in], 257
        AES 78,1,1,0,0
        ret

clip_work:
        mov ax, [ox]
        mov [ptsin], ax
        mov ax, [oy]
        mov [ptsin+2], ax
        mov ax, [ox]
        add ax, [ww]
        dec ax
        mov [ptsin+4], ax
        mov ax, [oy]
        add ax, [wh]
        dec ax
        mov [ptsin+6], ax
        mov word [intin], 1
        VDI 129,2,1
        ret

redraw_rects:
        mov word [int_in], 1
        AES 107,1,1,0,0
        call hide_m
        mov ax, WF_FIRSTXYWH
.s:     mov [int_in+2], ax
        call posa_wh
        AES 104,2,5,0,0
        cmp word [int_out+6], 0
        je .fi
        cmp word [int_out+8], 0
        je .fi
        mov ax, [int_out+2]
        mov [ptsin], ax
        mov ax, [int_out+4]
        mov [ptsin+2], ax
        mov ax, [int_out+2]
        add ax, [int_out+6]
        dec ax
        mov [ptsin+4], ax
        mov ax, [int_out+4]
        add ax, [int_out+8]
        dec ax
        mov [ptsin+6], ax
        mov word [intin], 1
        VDI 129,2,1
        call redraw_all
        mov ax, WF_NEXTXYWH
        jmp .s
.fi:    call show_m
        call clip_work
        mov word [int_in], 0
        AES 107,1,1,0,0
        ret

; =====================================================================
;  SO (altaveu del PC)
; =====================================================================
espera: push es                         ; CX = ticks de 55 ms
        push ax
        push bx
        mov ax, 40h
        mov es, ax
        mov bx, [es:6Ch]
.w:     mov ax, [es:6Ch]
        sub ax, bx
        cmp ax, cx
        jb .w
        pop bx
        pop ax
        pop es
        ret
nota:   cmp word [o_so], 0              ; AX = divisor del PIT, CX = ticks
        je .r
        push ax
        mov al, 0B6h
        out 43h, al
        pop ax
        out 42h, al
        mov al, ah
        out 42h, al
        in al, 61h
        or al, 3
        out 61h, al
        call espera
        in al, 61h
        and al, 0FCh
        out 61h, al
.r:     ret
soroll: cmp word [o_so], 0              ; CX = mostres, BL = retard
        je .r
        push ax
        push cx
        push dx
        in al, 61h
        and al, 0FCh
        mov ah, al
.m:     mov dx, [nz]
        shr dx, 1
        jnc .z
        xor dx, 0B400h
.z:     mov [nz], dx
        mov al, ah
        test dl, 1
        jz .o
        or al, 2
.o:     out 61h, al
        push cx
        mov cl, bl
        xor ch, ch
.w:     loop .w
        pop cx
        loop .m
        mov al, ah
        out 61h, al
        pop dx
        pop cx
        pop ax
.r:     ret
snd_pose:
        mov ax, 1800
        mov cx, 1
        jmp nota
snd_err:
        mov ax, 7955
        mov cx, 2
        jmp nota
snd_res:                                ; AL = 'A','T','E'
        cmp al, 'A'
        je .a
        cmp al, 'T'
        je .t
        mov ax, 3000                    ; enfonsat: tres notes caient
        mov cx, 1
        call nota
        mov ax, 4000
        call nota
        mov ax, 6000
        mov cx, 2
        call nota
        mov cx, 1200
        mov bl, 14
        jmp soroll
.t:     mov cx, 1800                    ; tocat: explosio
        mov bl, 10
        call soroll
        mov ax, 5965
        mov cx, 1
        jmp nota
.a:     mov ax, 1356                    ; aigua: xiulet i xipolleig
        mov cx, 1
        call nota
        mov cx, 700
        mov bl, 40
        jmp soroll
snd_win:
        mov ax, 2281
        mov cx, 2
        call nota
        mov ax, 1810
        call nota
        mov ax, 1522
        call nota
        mov ax, 1139
        mov cx, 4
        jmp nota
snd_lose:
        mov ax, 3044
        mov cx, 3
        call nota
        mov ax, 3616
        call nota
        mov ax, 4554
        call nota
        mov ax, 6088
        mov cx, 6
        jmp nota

; =====================================================================
;  SORTIDA
; =====================================================================
sortir:
        in al, 61h
        and al, 0FCh
        out 61h, al
        mov word [int_in], 0
        mov word [addr_in], menu_tree
        mov [addr_in+2], ds
        AES 30,1,1,1,0
        call posa_wh
        AES 102,1,1,0,0
        call posa_wh
        AES 103,1,1,0,0
vdi_fi: VDI 101,0,0
aes_fi: AES 19,0,1,0,0
dos_fi: mov ax, 4C00h
        int 21h

alerta: mov word [int_in], 1
        mov [addr_in], ax
        mov [addr_in+2], ds
        AES 52,1,1,1,0
        ret

ask_quit:
        mov word [int_in], 2
        mov word [addr_in], msg_quit
        mov [addr_in+2], ds
        AES 52,1,1,1,0
        call sync_mouse
        cmp word [int_out], 1
        je sortir
        ret

; =====================================================================
;  MENU
; =====================================================================
menu_tree:
        OB -1,1,7,25,0,0,0,0,0,0,80,25                  ; 0
        OB 7,2,2,20,0,0,1100h,0,0,0,80,0201h            ; 1
        OB 1,3,6,25,0,0,0,0,2,0,35,0301h                ; 2
        OB 4,-1,-1,32,0,0,t_desk,0,0,0,10,0301h         ; 3
        OB 5,-1,-1,32,0,0,t_partida,0,10,0,9,0301h      ; 4
        OB 6,-1,-1,32,0,0,t_opcions,0,19,0,9,0301h      ; 5
        OB 2,-1,-1,32,0,0,t_ajuda,0,28,0,7,0301h        ; 6
        OB 0,8,32,25,0,0,0,0,0,0301h,80,19              ; 7
        OB 17,9,16,20,0,0,1100h,0FFh,2,0,22,8           ; 8  desk
        OB 10,-1,-1,28,0,0,t_quant,0,0,0,22,1           ; 9
        OB 11,-1,-1,28,0,8,m_sep22,0,0,1,22,1           ; 10
        OB 12,-1,-1,28,0,0,m_acc1,0,0,2,22,1            ; 11
        OB 13,-1,-1,28,0,0,m_acc2,0,0,3,22,1
        OB 14,-1,-1,28,0,0,m_acc3,0,0,4,22,1
        OB 15,-1,-1,28,0,0,m_acc4,0,0,5,22,1
        OB 16,-1,-1,28,0,0,m_acc5,0,0,6,22,1
        OB 8,-1,-1,28,0,0,m_acc6,0,0,7,22,1             ; 16
        OB 22,18,21,20,0,0,1100h,0FFh,12,0,28,4         ; 17 Partida
        OB 19,-1,-1,28,0,0,t_nova,0,0,0,28,1            ; 18
        OB 20,-1,-1,28,0,0,t_atzar,0,0,1,28,1           ; 19
        OB 21,-1,-1,28,0,8,m_sep28,0,0,2,28,1           ; 20
        OB 17,-1,-1,28,0,0,t_sortir,0,0,3,28,1          ; 21
        OB 32,23,31,20,0,0,1100h,0FFh,21,0,30,9         ; 22 Opcions
        OB 24,-1,-1,28,0,0,t_extra,0,0,0,30,1           ; 23
        OB 25,-1,-1,28,0,0,t_diag,0,0,1,30,1            ; 24
        OB 26,-1,-1,28,0,8,m_sep30,0,0,2,30,1           ; 25
        OB 27,-1,-1,28,0,0,t_facil,0,0,3,30,1           ; 26
        OB 28,-1,-1,28,0,0,t_normal,0,0,4,30,1          ; 27
        OB 29,-1,-1,28,0,0,t_dificil,0,0,5,30,1         ; 28
        OB 30,-1,-1,28,0,8,m_sep30,0,0,6,30,1           ; 29
        OB 31,-1,-1,28,0,0,t_auto,0,0,7,30,1            ; 30
        OB 22,-1,-1,28,0,0,t_so,0,0,8,30,1              ; 31
        OB 7,33,34,20,0,0,1100h,0FFh,30,0,28,2          ; 32 Ajuda
        OB 34,-1,-1,28,0,0,t_regles,0,0,0,28,1          ; 33
        OB 32,-1,-1,28,20h,0,t_quant2,0,0,1,28,1        ; 34

t_desk:    db " Flota ",0
           times 40 db 0
t_partida: db " Partida ",0
t_opcions: db " Opcions ",0
t_ajuda:   db " Ajuda ",0

%macro MI 2+
%1:     db %2
        times MW-($-%1) db ' '
        db 0
%endmacro

%define MW 22
MI t_quant, "  Quant a Flota..."
MI m_sep22, "----------------------"
MI m_acc1, "  Desk Accessory"
MI m_acc2, "  Desk Accessory"
MI m_acc3, "  Desk Accessory"
MI m_acc4, "  Desk Accessory"
MI m_acc5, "  Desk Accessory"
MI m_acc6, "  Desk Accessory"
%define MW 28
MI t_nova, "  Nova partida        N"
MI t_atzar, "  Vaixells a l'atzar  A"
MI m_sep28, "----------------------------"
MI t_sortir, "  Sortir              Q"
MI t_regles, "  Com es juga..."
MI t_quant2, "  Quant a Flota..."
%define MW 30
MI t_extra, "  Torn extra si es toca"
MI t_diag, "  Vaixells en diagonal"
MI m_sep30, "------------------------------"
MI t_facil, "  F",85h,"cil"
MI t_normal, "  Normal"
MI t_dificil, "  Dif",161,"cil"
MI t_auto, "  Respostes autom",160,"tiques"
MI t_so, "  So"

fes_menu:
        mov si, menu_tree
        xor bx, bx
.l:     mov al, [si+6]
        cmp al, 28
        je .seg
        cmp al, 32
        jne .fix
.seg:   mov [si+14], ds
.fix:   mov [int_in], bx
        mov word [addr_in], menu_tree
        mov [addr_in+2], ds
        push si
        push bx
        AES 114,1,1,1,0
        pop bx
        pop si
        test byte [si+8], 20h
        jnz .fi
        add si, 24
        inc bx
        jmp .l
.fi:    ret

; marques: obj, valor
marca:  mov [int_in], ax
        mov [int_in+2], bx
        mov word [addr_in], menu_tree
        mov [addr_in+2], ds
        AES 31,2,1,1,0                  ; menu_icheck
        ret

marques:
        mov ax, 23
        mov bx, [o_extra]
        call marca
        mov ax, 24
        mov bx, [o_diag]
        call marca
        mov ax, 26
        xor bx, bx
        cmp word [o_lev], 1
        jne .a
        inc bx
.a:     call marca
        mov ax, 27
        xor bx, bx
        cmp word [o_lev], 2
        jne .b
        inc bx
.b:     call marca
        mov ax, 28
        xor bx, bx
        cmp word [o_lev], 3
        jne .c
        inc bx
.c:     call marca
        mov ax, 30
        mov bx, [o_auto]
        call marca
        mov ax, 31
        mov bx, [o_so]
        jmp marca

menu_sel:
        mov bx, [msgbuf+6]
        mov [int_in], bx
        mov word [int_in+2], 1
        mov word [addr_in], menu_tree
        mov [addr_in+2], ds
        AES 33,2,1,1,0                  ; menu_tnormal
        mov ax, [msgbuf+8]
        cmp ax, 9
        je .quant
        cmp ax, 34
        je .quant
        cmp ax, 33
        je .regles
        cmp ax, 18
        je accio_nova
        cmp ax, 19
        je accio_atzar
        cmp ax, 21
        je ask_quit
        cmp ax, 23
        je .extra
        cmp ax, 24
        je .diag
        cmp ax, 26
        je .l1
        cmp ax, 27
        je .l2
        cmp ax, 28
        je .l3
        cmp ax, 30
        je .auto
        cmp ax, 31
        je .so
        ret
.quant: mov ax, al_quant
        jmp .al
.regles: mov ax, al_regles
.al:    mov word [int_in], 1
        mov [addr_in], ax
        mov [addr_in+2], ds
        AES 52,1,1,1,0
        jmp sync_mouse
.extra: xor word [o_extra], 1
        jmp marques
.diag:  mov ax, msg_diag
        call confirma
        jc .nd
        xor word [o_diag], 1
        call marques
        call new_game
        jmp redraw_all
.nd:    ret
.l1:    mov word [o_lev], 1
        jmp marques
.l2:    mov word [o_lev], 2
        jmp marques
.l3:    mov word [o_lev], 3
        jmp marques
.auto:  xor word [o_auto], 1
        jmp marques
.so:    xor word [o_so], 1
        jmp marques

posa_wh:
        mov ax, [whandle]
        mov [int_in], ax
        ret

init_punters:
        mov ax, ds
        mov bx, aespb+2
        mov cx, 11
.l:     mov [bx], ax
        add bx, 4
        loop .l
        ret

aes_t:  push bp
        mov bp, sp
        push si
        push ax
        mov si, [bp+2]
        add word [bp+2], 5
        mov bp, control
        mov cx, 5
.l:     lodsb
        xor ah, ah
        mov [ds:bp], ax
        inc bp
        inc bp
        loop .l
        pop ax
        pop si
        pop bp
        jmp crida_aes

vdi_t:  push bp
        mov bp, sp
        push si
        push ax
        mov si, [bp+2]
        add word [bp+2], 4
        xor ah, ah
        lodsb
        mov [contrl], ax
        lodsb
        mov [contrl+2], ax
        lodsb
        mov [contrl+6], ax
        lodsb
        mov [contrl+10], ax
        mov ax, [vhandle]
        mov [contrl+12], ax
        pop ax
        pop si
        pop bp
        cmp byte [contrl], 8
        je .r
        jmp crida_vdi
.r:     ret

crida_aes:
        push bx
        push si
        push di
        push bp
        push ds
        push es
        mov cx, 200
        push ds
        pop es
        mov bx, aespb
        int 0EFh
        pop es
        pop ds
        pop bp
        pop di
        pop si
        pop bx
        cld
        mov ax, [int_out]
        ret

crida_vdi:
        push bx
        push si
        push di
        push bp
        push ds
        push es
        mov cx, 473h
        mov dx, vdipb
        int 0EFh
        pop es
        pop ds
        pop bp
        pop di
        pop si
        pop bx
        cld
        ret

rect2:
        mov [ptsin], ax
        mov [ptsin+2], bx
        mov [ptsin+4], cx
        mov [ptsin+6], dx
        VDI 114,2,0,2
        ret

gtext:
        mov [ptsin], ax
        mov [ptsin+2], bx
        push cx
        mov di, intin
.c:     lodsb
        xor ah, ah
        stosw
        loop .c
        pop cx
        VDI 8,1,0,0
        mov [contrl+6], cx
        jmp crida_vdi

; =====================================================================
;  TAULES I TEXTOS
; =====================================================================
lv:     db 5,4,3,3,2,2,1,1,1
icol:   db 0FFh,0FFh,0FFh,0FFh,0FFh,0FFh,0FFh,0FFh,0FFh,0FFh   ; sense quadret interior
scol:   db 4, 0,5,3,6,7,2,9,11,15          ; color de cada vaixell (1..9); 7-9 = colors 9, 11, 15
dxt:    db 0,1,1,1,0,-1,-1,-1
dyt:    db -1,-1,0,1,1,1,0,-1
dirs:   db 2,4,3,1

titol:    db ' Enfonsar la flota ', 0
msg_vdi:  db "[1][No es pot obrir l'estacio de treball VDI.][Sortir]",0
msg_win:  db "[1][No es pot crear la finestra de GEM.][Sortir]",0
msg_quit: db "[2][Vols sortir del joc?][Sortir|Continuar]",0
msg_nova: db "[2][Si comences una partida nova|es perdr",133,"|la partida actual.| |N'est",133,"s segur?][Nova|Continuar]",0
msg_diag: db "[2][Si canvies els vaixells en|diagonal es perdr",133,"|la partida actual.| |N'est",133,"s segur?][Canviar|Continuar]",0
msg_ok:   db "[2][Estan tots els vaixells|ben situats?][Comen",135,"ar|Tornar a posar]",0
msg_guany: db "[1][HAS GUANYAT!| |Has enfonsat tota|la flota enemiga.][Una altra|Ara no]",0
msg_perd: db "[1][HAS PERDUT!| |L'ordinador ha enfonsat|tota la teva flota.][Una altra|Ara no]",0
al_quant: db "[1][FLOTA 0.2| |Enfonsar la flota|per a l'Amstrad PC1512][D'acord]",0
al_regles: db "[1][Posa els 9 vaixells: clic als|dos extrems de cadascun.|Despr",130,"s clica la flota enemiga|per disparar. Guanya qui|enfonsi primer tota la flota.][D'acord]",0

q_pre:    db "L'ordinador dispara a ",0
q_post:  db ". Qu",138," ha passat?",0
q_pre2:   db "No ",130,"s aix",149,"! Mira b",130," la casella ",0

s_pm:     db "Fes clic a un extrem del vaixell de 5 caselles",0
s_p1:     db "Fes clic a la casella del vaixell d'una casella",0
s_altre:  db "Ara fes clic a l'altre extrem del vaixell",0
s_long:   db "LONGITUD INCORRECTA! Torna-ho a provar",0
s_dup:    db "Posici",162," JA EXISTENT! Torna-ho a provar",0
s_torn:   db "El teu torn: fes clic a la flota enemiga (dreta)",0
s_torn2:  db "  Tens el torn.",0
s_extra:  db "  Torn extra!",0
s_ja:     db "Aquesta casella ja t",130," un tret.",0
s_fi:     db "Partida acabada: Partida > Nova partida per jugar-ne una altra",0
p_tu:     db "Tu: ",0
p_ord:    db "Ordinador: ",0
w_aigua:  db "AIGUA!",0
w_tocat:  db "TOCAT!",0
w_enf:    db "ENFONSAT!",0
t_jug:    db "LA TEVA FLOTA",0
t_ene:    db "FLOTA ENEMIGA",0
t_enf:    db "   Enfonsats: ",0
t_de9:    db " de 9",0

aespb:    dw control,0, aesglob,0, int_in,0, int_out,0, addr_in,0, addr_out,0
vdipb:    dw contrl,0, intin,0, ptsin,0, intout,0, ptsout,0

fi_imatge:

; =====================================================================
;  MEMORIA DE TREBALL (BSS, a zero en arrencar)
; =====================================================================
control:  resw 5
aesglob:  resw 15
int_in:   resw 16
int_out:  resw 8
addr_in:  resw 4
addr_out: resw 2
contrl:   resw 12
intin:    resw 64
ptsin:    resw 8
intout:   resw 64
ptsout:   resw 16
msgbuf:   resw 8
vhandle:  resw 1
whandle:  resw 1
ox:       resw 1
oy:       resw 1
ww:       resw 1
wh:       resw 1
escr:     resw 4
seed:     resw 1
nz:       resw 1
o_extra:  resw 1
o_diag:   resw 1
o_lev:    resw 1
o_auto:   resw 1
o_so:     resw 1
gst:      resw 1
pv:       resw 1
pl:       resw 1
phave:    resw 1
px:       resw 1
py:       resw 1
pend:     resw 1
ddx:      resw 1
ddy:      resw 1
c_x:      resw 1
c_y:      resw 1
cdelay:   resw 1
fin:      resw 1
sq:       resw 1
six:      resw 1
shot_res: resw 1
exp_res:  resw 1
dx_t:     resw 1
rev:      resb 2
mn_prevb: resw 1
mn_mx:    resw 1
mn_my:    resw 1
p_q:      resw 1
p_v:      resw 1
p_l:      resw 1
p_x:      resw 1
p_y:      resw 1
p_sx:     resw 1
p_sy:     resw 1
p_ex:     resw 1
p_ey:     resw 1
p_k:      resw 1
po_v:     resw 1
po_d:     resw 1
po_k:     resw 1
a_i:      resw 1
a_j:      resw 1
a_d:      resw 1
a_v:      resw 1
a_k:      resw 1
a_ll:     resw 1
a_dd:     resw 1
a_ddx:    resw 1
a_ddy:    resw 1
a_cx:     resw 1
a_cy:     resw 1
a_tc:     resw 1
a_w:      resw 1
a_ok:     resw 1
a_idx:    resw 1
a_best:   resw 1
a_eq:     resw 1
a_pick:   resw 1
dq:       resw 1
dix:      resw 1
d_col:    resw 1
d_mk:     resw 1
d_xc:     resw 1
d_in:     resb 1
dcx1:     resw 1
dcy1:     resw 1
dcx2:     resw 1
dcy2:     resw 1
fr_x1:    resw 1
fr_y1:    resw 1
fr_x2:    resw 1
fr_y2:    resw 1
fr_col:   resw 1
tx_x:     resw 1
tx_y:     resw 1
tx_s:     resw 1
t_q:      resw 1
t_x:      resw 1
stat_ptr: resw 1
bm_ptr:   resw 1
bm_n:     resw 1
bm_r:     resw 1
bm_row:   resw 1
bm_c0:    resw 1
bm_rs:    resw 1
bm_w:     resw 1
bm_s:     resw 1
bm_sy:    resw 1
bm_x:     resw 1
bm_y:     resw 1
bm_c:     resw 1
tb:       resb 160
mb:       resb 160
ee:       resb 22
enf:      resb 2
pes:      resw 80
sbuf:     resb 100
ibuf:     resb 160
lbuf:     resb 4

fi_bss:
