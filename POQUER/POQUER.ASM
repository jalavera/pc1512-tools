; =====================================================================
;  POQUER  -  pïquer de 5 cartes amb canvi contra l'ordinador, per a GEM
;  Versio 1.1  (Amstrad PC1512, GEM Desktop 2.0)
;
;  Compilar:  python3 build.py POQUER.ASM POQUER.APP   (requereix nasm)
;
;  Pïquer de 5 cartes amb canvi: aposta base, una ronda d'apostes, canvi
;  de cartes (clic a les que vols retenir), segona ronda i recompte.
;  Banca de fitxes per a tu i per a l'ordinador, pot, puntuacio de mans i
;  räcord. Esquelet de finestra i menus com FLOTA/MINES; pals i figures de
;  les cartes de SOLITARI i VINTIU; sons pel altaveu del PC.
;  Crides GEM:  AES -> INT EFh, CX=200, ES:BX   VDI -> CX=473h, DS:DX
; =====================================================================

%include "exe.inc"

; ---------- geometria (px dins de la finestra) ----------
CW      equ 80                  ; carta
CHH     equ 48
CX0     equ 88                  ; x de la primera carta
CSTEP   equ 96
YL1     equ 1                   ; linia de l'ordinador
YC      equ 10                  ; cartes de l'ordinador
YPOT    equ 61                  ; linia del pot
YL2     equ 71                  ; linia del jugador
YP      equ 80                  ; cartes del jugador
YHOLD   equ 130                 ; marques RETE
YMSG    equ 146                 ; missatges
YBTN    equ 160                 ; botons i nom de la mÖ
BG      equ 3                   ; tapet verd
TXTC    equ 12                  ; color dels textos groc -> blau fosc
START   equ 200                 ; fitxes inicials
CAP     equ 3                   ; apujades maximes per ronda
CDELAY  equ 14                  ; retard de l'ordinador (x 50 ms)
TICK_MS equ 50

TIPUS_FIN   equ 0003h
WF_WORKXYWH equ 4
WF_FIRSTXYWH equ 11
WF_NEXTXYWH equ 12
WF_NAME     equ 2
WM_REDRAW   equ 20
WM_CLOSED   equ 22
MU_EVT      equ 51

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
        mov word [o_bet], 1
        mov word [o_lev], 2
        mov word [o_so], 1
        mov word [o_see], 0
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


; =====================================================================
;  TECLES, CLICS I RELLOTGE
; =====================================================================
do_key:
        cmp al, 27
        je ask_quit
        cmp al, 13
        je .ret
        cmp al, '1'
        jb .nd
        cmp al, '5'
        ja .nd
        sub al, '1'
        xor ah, ah
        mov bx, ax
        jmp key_digit
.nd:    and al, 0DFh
        cmp al, 'Q'
        je ask_quit
        cmp al, 'N'
        je accio_nova
        cmp al, 'R'
        je accio_repartir
        cmp al, 'C'
        jne .x
        cmp word [gst], 3
        jne .x
        jmp p_draw
.x:     ret
.ret:   cmp word [gst], 0
        je accio_repartir
        cmp word [gst], 3
        je p_draw
        cmp word [gst], 1
        jne .x
        xor bx, bx
        jmp press_btn

key_digit:                              ; BX = 0..4
        cmp word [gst], 3
        je tog_hold
        cmp word [gst], 1
        jne .r
        cmp bx, [nb]
        jae .r
        jmp press_btn
.r:     ret

; confirma: AX = text; CF=1 si es cancel.la (nomes pregunta si hi ha partida)
confirma:
        cmp word [played], 0
        jne .q
        cmp word [gst], 0
        je .ok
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
        cmp word [gst], 2
        je .r                           ; l'ordinador esta pensant
        mov ax, msg_nova
        call confirma
        jc .r
        call new_game
        jmp redraw_all
.r:     ret

accio_repartir:
        cmp word [gst], 0
        jne .r
        jmp new_hand
.r:     ret

on_tick:
        cmp word [gst], 2
        jne .ck
        cmp word [cdelay], 0
        je .ct
        dec word [cdelay]
        jmp .ck
.ct:    call comp_act
.ck:    jmp mouse_poll

press_btn:                              ; BX = boto 0..2
        mov al, [bcode+bx]
do_btn:
        or al, al
        jnz .n1
        xor bx, bx
        jmp do_act                      ; passar / igualar
.n1:    cmp al, 1
        jne .n2
        xor bx, bx
        jmp do_act                      ; apostar / apujar
.n2:    cmp al, 2
        jne .n3
        xor bx, bx
        jmp end_fold                    ; retirar-se
.n3:    cmp al, 3
        jne .n4
        jmp p_draw
.n4:    cmp al, 4
        jne .n10
        mov di, hold                    ; em quedo: retinc totes
        mov cx, 5
        mov al, 1
        rep stosb
        jmp p_draw
.n10:   cmp al, 10
        jne .n11
        jmp new_hand
.n11:   call new_game
        jmp redraw_all

click_at:
        mov ax, [mn_my]
        sub ax, [oy]
        mov [cy_], ax
        mov ax, [mn_mx]
        sub ax, [ox]
        mov [cx_], ax
        mov ax, [cy_]
        cmp ax, YBTN-2
        jl .cards
        cmp ax, YBTN+9
        jg .out
        xor bx, bx
.b:     cmp bx, [nb]
        jae .out
        mov si, bx
        shl si, 1
        mov ax, [cx_]
        cmp ax, [bx1+si]
        jl .nb
        cmp ax, [bx2+si]
        jg .nb
        jmp press_btn
.nb:    inc bx
        jmp .b
.cards: cmp word [gst], 3
        jne .out
        mov ax, [cy_]
        cmp ax, YP
        jl .out
        cmp ax, YP+CHH-1
        jg .out
        mov ax, [cx_]
        sub ax, CX0
        js .out
        xor dx, dx
        mov bx, CSTEP
        div bx
        cmp ax, 5
        jae .out
        cmp dx, CW
        jae .out
        mov bx, ax
        jmp tog_hold
.out:   ret

; =====================================================================
;  PARTIDA
; =====================================================================
set_unit:
        mov bx, [o_bet]
        shl bx, 1
        mov ax, [ubt+bx]
        mov [unit], ax
        ret

new_game:
        mov word [chips], START
        mov word [chips+2], START
        mov word [rec], START
        xor ax, ax
        mov [pot], ax
        mov [bets], ax
        mov [bets+2], ax
        mov [wins], ax
        mov [loss], ax
        mov [ties], ax
        mov [played], ax
        mov [gst], ax
        mov [hvis], ax
        mov [hn], ax
        mov [over], ax
        mov [cshow], al
        mov word [first], 1
        mov word [stat_ptr], s_ini
        call set_unit
        call set_btns
        jmp upd_menu

; menu: "Repartir" nomes quan no hi ha cap mÖ en joc
upd_menu:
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

shuffle_deck:
        xor al, al
        mov di, deck
        mov cx, 52
.f:     mov [di], al
        inc di
        inc al
        loop .f
        mov cx, 51
.l:     mov bx, cx
        inc bx
        call rand_n
        mov si, deck
        add si, ax
        mov di, deck
        add di, cx
        mov al, [si]
        xchg al, [di]
        mov [si], al
        loop .l
        ret

new_hand:
        call set_unit
        mov ax, [unit]
        cmp [chips], ax
        jb .lose
        cmp [chips+2], ax
        jb .win
        sub [chips], ax
        sub [chips+2], ax
        shl ax, 1
        mov [pot], ax
        xor ax, ax
        mov [bets], ax
        mov [bets+2], ax
        call shuffle_deck
        mov si, deck
        mov di, hp
        mov cx, 5
        rep movsb
        mov di, hc
        mov cx, 5
        rep movsb
        mov word [dpos], 10
        mov di, hold
        mov cx, 5
        xor al, al
        rep stosb
        mov [cshow], al
        mov word [hvis], 1
        mov word [hn], 0
        mov word [street], 0
        xor word [first], 1
        mov word [gst], 4               ; repartint
        call upd_menu
        call hide_m
        xor ax, ax                      ; esborra la taula
        mov bx, YC
        mov cx, [ww]
        dec cx
        mov dx, YC+CHH
        call bg_rect
        xor ax, ax
        mov bx, YP
        mov cx, [ww]
        dec cx
        mov dx, YHOLD+10
        call bg_rect
        call shuf_anim
        call show_hand
        call set_btns
        call draw_btns
        call draw_info
        xor di, di                      ; DI no es fa servir: comptador a memoria
        mov word [li], 0
.d:     mov bx, [li]
        call draw_pc
        call snd_clac
        mov cx, 2
        call espera
        mov bx, [li]
        call draw_pl
        call snd_clac
        mov cx, 2
        call espera
        inc word [li]
        cmp word [li], 5
        jb .d
        call show_m
        mov word [hn], 1
        call show_hand
        mov di, sbuf
        mov si, s_rep
        call cat
        mov byte [di], 0
        mov ax, sbuf
        call set_stat
        jmp start_street
.lose:  mov ax, msg_perd
        jmp .al
.win:   mov ax, msg_guany
.al:    call alerta_btn
        cmp ax, 1
        jne .r
        call new_game
        jmp redraw_all
.r:     mov word [over], 1
        call set_btns
        jmp draw_btns

alerta_btn:                             ; AX = text -> AX = boto
        mov word [int_in], 1
        mov [addr_in], ax
        mov [addr_in+2], ds
        AES 52,1,1,1,0
        call sync_mouse
        mov ax, [int_out]
        ret

; =====================================================================
;  APOSTES
; =====================================================================
start_street:
        xor ax, ax
        mov [bets], ax
        mov [bets+2], ax
        mov [cur], ax
        mov [raises], ax
        mov [actd], ax
        mov [actd+2], ax
        mov ax, [first]
        mov [tomove], ax
next_turn:
        cmp word [tomove], 0
        jne .c
        mov word [gst], 1
        mov si, s_torn
        call cat_stat
        jmp .b
.c:     mov word [gst], 2
        mov word [cdelay], CDELAY
.b:     call upd_menu
        call set_btns
        call draw_btns
        jmp draw_info

; can_raise: BX = jugador 0/1 -> AX = 1 si pot apujar
can_raise:
        cmp word [raises], CAP
        jae .n
        mov si, bx
        shl si, 1
        mov di, si
        xor di, 2
        mov ax, [cur]
        sub ax, [bets+si]
        add ax, [unit]
        cmp [chips+si], ax
        jb .n
        mov ax, [cur]
        add ax, [unit]
        sub ax, [bets+di]
        cmp [chips+di], ax
        jb .n
        mov ax, 1
        ret
.n:     xor ax, ax
        ret


; do_act: AL = 0 passar/igualar, 1 apostar/apujar; BX = jugador 0/1
do_act:
        mov [acode], al
        mov [tomove], bx
        mov [actor], bx
        mov si, bx
        shl si, 1
        mov ax, [cur]
        sub ax, [bets+si]
        mov [tcall], ax
        cmp byte [acode], 1
        jne .c
        add ax, [unit]
.c:     mov [lastamt], ax
        sub [chips+si], ax
        add [pot], ax
        add [bets+si], ax
        mov word [actd+si], 1
        cmp byte [acode], 1
        jne .m
        mov ax, [bets+si]
        mov [cur], ax
        inc word [raises]
        mov di, si
        xor di, 2
        mov word [actd+di], 0
.m:     xor bx, bx                      ; tipus: 0 passa, 1 iguala, 2 aposta, 3 apuja
        cmp byte [acode], 1
        je .r
        cmp word [lastamt], 0
        je .t
        inc bx
        jmp short .t
.r:     mov bx, 2
        cmp word [tcall], 0
        je .t
        inc bx
.t:     mov [atype], bx
        call act_msg
        call draw_info
        call snd_act
        jmp after_action

act_msg:                                ; BX = tipus 0..4, [actor]
        mov ax, [actor]
        mov dx, 5
        mul dx
        add ax, bx
        shl ax, 1
        mov si, ax
        mov si, [amsgs+si]
        mov di, sbuf
        call cat
        cmp bx, 1
        jb .e
        cmp bx, 3
        ja .e
        mov byte [di], ' '
        inc di
        mov ax, [lastamt]
        call fmt_num
.e:     mov byte [di], 0
        mov ax, sbuf
        jmp set_stat

snd_act:                                ; BX = tipus
        or bx, bx
        jnz .c
        jmp snd_tap
.c:     cmp bx, 4
        je snd_fold
        jmp snd_chip

after_action:
        mov ax, [bets]
        cmp ax, [bets+2]
        jne .n
        cmp word [actd], 0
        je .n
        cmp word [actd+2], 0
        je .n
        jmp street_end
.n:     xor word [tomove], 1
        jmp next_turn

street_end:
        cmp word [street], 0
        jne showdown
        mov word [gst], 3
        mov si, s_ret
        call cat_stat
        call upd_menu
        call set_btns
        jmp draw_btns

; retirar-se: BX = qui es retira (0 jugador, 1 ordinador)
end_fold:
        mov [actor], bx
        mov ax, [pot]
        mov [potw], ax
        mov si, bx
        xor si, 1
        shl si, 1
        add [chips+si], ax
        inc word [played]
        mov di, sbuf
        or bx, bx
        jnz .oc
        inc word [loss]
        mov si, f_tu
        call cat
        mov ax, [potw]
        call fmt_num
        mov si, f_pt
        call cat
        mov byte [di], 0
        call snd_lose
        jmp short .m
.oc:    inc word [wins]
        mov si, f_oc
        call cat
        mov ax, [potw]
        call fmt_num
        mov si, f_pt
        call cat
        mov byte [di], 0
        call snd_win
.m:     mov word [hn], 0
        mov ax, sbuf
        call set_stat
        jmp finish_hand

; final de mÖ: gst=0, pot a zero, comprova si s'ha acabat la partida
finish_hand:
        mov word [gst], 0
        mov word [pot], 0
        mov word [bets], 0
        mov word [bets+2], 0
        mov ax, [chips]
        cmp ax, [rec]
        jbe .r
        mov [rec], ax
.r:     call upd_menu
        call draw_info
        call show_hand
        mov ax, [unit]
        cmp [chips], ax
        jb .fi
        cmp [chips+2], ax
        jb .fi
        call set_btns
        jmp draw_btns
.fi:    mov word [over], 1
        call set_btns
        call draw_btns
        mov ax, msg_guany
        mov bx, [chips]
        cmp bx, [chips+2]
        ja .g
        mov ax, msg_perd
        push ax
        call snd_lose
        pop ax
        jmp short .a
.g:     push ax
        call snd_win
        pop ax
.a:     call alerta_btn
        cmp ax, 1
        jne .z
        call new_game
        jmp redraw_all
.z:     ret

showdown:
        mov word [gst], 4
        mov byte [cshow], 1
        call hide_m
        mov word [li], 0
.f:     mov bx, [li]
        call draw_pc
        call snd_clac
        mov cx, 1
        call espera
        inc word [li]
        cmp word [li], 5
        jb .f
        call show_m
        mov si, hp
        call eval5
        mov [sc0], ax
        mov [sc0+2], dx
        mov al, [ecat]
        mov [pcat], al
        mov si, hc
        call eval5
        mov [sc1], ax
        mov [sc1+2], dx
        mov al, [ecat]
        mov [ccat], al
        mov ax, [pot]
        mov [potw], ax
        inc word [played]
        mov word [hn], 2
        mov ax, [sc0+2]
        cmp ax, [sc1+2]
        ja .pw
        jb .cw
        mov ax, [sc0]
        cmp ax, [sc1]
        ja .pw
        jb .cw
        mov ax, [potw]                  ; empat
        shr ax, 1
        add [chips], ax
        add [chips+2], ax
        inc word [ties]
        mov di, sbuf
        mov si, s_emp
        call cat
        mov byte [di], 0
        jmp short .m
.pw:    mov ax, [potw]
        add [chips], ax
        inc word [wins]
        mov al, [pcat]
        cmp al, [bestc]
        jbe .b
        mov [bestc], al
.b:     mov di, sbuf
        mov si, f_gu
        call cat
        mov ax, [potw]
        call fmt_num
        mov si, f_fx
        call cat
        mov byte [di], 0
        call snd_win
        jmp short .m
.cw:    mov ax, [potw]
        add [chips+2], ax
        inc word [loss]
        mov di, sbuf
        mov si, f_ord
        call cat
        mov ax, [potw]
        call fmt_num
        mov si, f_pt
        call cat
        mov byte [di], 0
        call snd_lose
.m:     mov ax, sbuf
        call set_stat
        jmp finish_hand

; =====================================================================
;  L'ORDINADOR
; =====================================================================
comp_act:
        mov word [tomove], 1
        mov ax, [cur]
        sub ax, [bets+2]
        mov [tcall], ax
        mov si, hc
        call strength
        mov [stre], al
        mov bx, 1
        call can_raise
        mov [canr], ax
        mov bx, 100
        call rand_n
        mov [rr], ax
        mov bx, [o_lev]
        dec bx                          ; nivell 0..2
        mov [lvl], bx
        xor ah, ah
        mov al, [stre]
        mov si, ax
        cmp word [tcall], 0
        jne .call
        or si, si                       ; ---- ningu ha apostat
        jnz .b
        mov al, [bluff+bx]
        jmp short .cmp
.b:     mov al, [betp+si]
.cmp:   xor ah, ah
        cmp word [canr], 0
        je .chk
        cmp [rr], ax
        jb .raise
.chk:   xor al, al                      ; passa
        mov bx, 1
        jmp do_act
.raise: mov al, 1
        mov bx, 1
        jmp do_act
.call:  or si, si                       ; ---- hi ha una aposta a igualar
        jnz .s1
        mov al, [rbluff+bx]
        xor ah, ah
        cmp word [canr], 0
        je .nr
        cmp [rr], ax
        jb .raise
.nr:    add al, [cp0+bx]
        xor ah, ah
        cmp [rr], ax
        jb .ig
        jmp short .fold
.s1:    cmp si, 1
        jne .s2
        mov al, [cp1+bx]
        xor ah, ah
        cmp [rr], ax
        jb .ig
.fold:  mov bx, 1
        jmp end_fold
.s2:    mov al, [raisep+si]
        xor ah, ah
        cmp word [canr], 0
        je .ig
        cmp [rr], ax
        jb .raise
.ig:    xor al, al
        mov bx, 1
        jmp do_act

; strength: SI = mÖ -> AL 0..4
strength:
        call eval5
        mov al, [ecat]
        or al, al
        jnz .p
        ret
.p:     cmp al, 1
        jne .q
        cmp byte [kk], 9                ; parella de J o mes
        jae .p2
        mov al, 1
        ret
.p2:    mov al, 2
        ret
.q:     cmp al, 4
        jae .f
        mov al, 3
        ret
.f:     mov al, 4
        ret

; canvi de cartes de l'ordinador: mantÇ parelles/trios/pïquer, o les altes
comp_draw:
        mov si, hc
        call eval5
        mov di, keep
        mov cx, 5
        xor al, al
        rep stosb
        mov al, [ecat]
        cmp al, 7
        je .pair
        cmp al, 4
        jb .pair
        mov di, keep                    ; escala, color, full...: es queda
        mov cx, 5
        mov al, 1
        rep stosb
        jmp .rep
.pair:  cmp al, 0
        je .hi
        mov word [li], 0                ; parelles, dobles, trio, pïquer
.pl:    mov bx, [li]
        mov al, [hc+bx]
        xor ah, ah
        mov dl, 13
        div dl
        mov bl, ah
        xor bh, bh
        cmp byte [cnt+bx], 2
        jb .pn
        mov bx, [li]
        mov byte [keep+bx], 1
.pn:    inc word [li]
        cmp word [li], 5
        jb .pl
        jmp .rep
.hi:    mov di, sc4                     ; sense res: cartes per pal
        mov cx, 4
        xor al, al
        rep stosb
        mov word [li], 0
.sl:    mov bx, [li]
        mov al, [hc+bx]
        xor ah, ah
        mov dl, 13
        div dl
        mov bl, al
        xor bh, bh
        inc byte [sc4+bx]
        inc word [li]
        cmp word [li], 5
        jb .sl
        mov word [li], 0
        mov word [fsu], 0FFh
.fs:    mov bx, [li]
        cmp byte [sc4+bx], 4
        jne .fn
        mov [fsu], bx
.fn:    inc word [li]
        cmp word [li], 4
        jb .fs
        mov word [li], 0
.kl:    mov bx, [li]
        mov al, [hc+bx]
        xor ah, ah
        mov dl, 13
        div dl                          ; AL pal, AH valor
        cmp word [fsu], 0FFh
        je .hr
        xor ah, ah
        cmp ax, [fsu]
        jne .kn
        jmp short .ky
.hr:    cmp ah, 11                      ; K o A
        jb .kn
.ky:    mov bx, [li]
        mov byte [keep+bx], 1
.kn:    inc word [li]
        cmp word [li], 5
        jb .kl
.rep:   mov word [li], 0
        mov word [mcan], 0
.rl:    mov bx, [li]
        cmp byte [keep+bx], 0
        jne .rn
        mov si, [dpos]
        mov al, [deck+si]
        inc word [dpos]
        mov [hc+bx], al
        inc word [mcan]
.rn:    inc word [li]
        cmp word [li], 5
        jb .rl
        ret

; =====================================================================
;  CANVI DE CARTES DEL JUGADOR
; =====================================================================
tog_hold:                               ; BX = carta 0..4
        xor byte [hold+bx], 1
        mov [li], bx
        call hide_m
        mov bx, [li]
        call draw_hold
        call set_btns
        call draw_btns
        call snd_tap
        jmp show_m

draw_hold:                              ; BX = carta
        mov ax, CSTEP
        mul bx
        add ax, CX0
        mov [hx], ax
        cmp byte [hold+bx], 0
        jne .on
        mov bx, YHOLD
        mov cx, [hx]
        add cx, CW-1
        mov dx, YHOLD+9
        jmp bg_rect
.on:    mov ax, [hx]
        add ax, 24
        mov bx, YHOLD
        mov si, t_rete
        mov word [tx_c], TXTC
        call txt_at
        mov word [tx_c], 1
        ret

p_draw:
        cmp word [gst], 3
        jne .r
        mov word [gst], 4
        call hide_m
        mov word [mpl], 0
        mov word [li], 0
.l:     mov bx, [li]
        cmp byte [hold+bx], 0
        jne .n
        mov si, [dpos]
        mov al, [deck+si]
        inc word [dpos]
        mov [hp+bx], al
        inc word [mpl]
        call draw_pl
        call snd_clac
        mov cx, 2
        call espera
.n:     inc word [li]
        cmp word [li], 5
        jb .l
        xor ax, ax                      ; fora els "RETê"
        mov bx, YHOLD
        mov cx, [ww]
        dec cx
        mov dx, YHOLD+9
        call bg_rect
        call comp_draw
        cmp word [o_see], 0
        je .nv
        mov word [li], 0                ; (cartes visibles: es repinten)
.v:     mov bx, [li]
        call draw_pc
        inc word [li]
        cmp word [li], 5
        jb .v
.nv:    call show_m
        mov di, sbuf
        mov si, d_has
        call cat
        mov ax, [mpl]
        call fmt_num
        mov si, d_ord
        call cat
        mov ax, [mcan]
        call fmt_num
        mov si, d_fi
        call cat
        mov byte [di], 0
        mov ax, sbuf
        call set_stat
        call show_hand
        mov word [street], 1
        jmp start_street
.r:     ret

; =====================================================================
;  AVALUACIO DE MANS
; =====================================================================
; eval5: SI = 5 cartes -> DX:AX = puntuacio (categoria, desempats); [ecat]
;   cat: 0 carta alta, 1 parella, 2 doble parella, 3 trio, 4 escala,
;        5 color, 6 full, 7 poquer, 8 escala de color
eval5:
        mov di, cnt
        mov cx, 13
        xor al, al
        rep stosb
        mov byte [isfl], 1
        mov cx, 5
.l:     lodsb
        xor ah, ah
        mov dl, 13
        div dl                          ; AL pal, AH valor
        cmp cx, 5
        jne .c
        mov [s0], al
.c:     cmp al, [s0]
        je .k
        mov byte [isfl], 0
.k:     mov bl, ah
        xor bh, bh
        inc byte [cnt+bx]
        loop .l
        mov di, kk                      ; valors per (nombre desc, valor desc)
        mov dl, 4
.n:     mov bl, 12
.r:     xor bh, bh
        cmp [cnt+bx], dl
        jne .nx
        mov cl, dl
.ap:    mov [di], bl
        inc di
        dec cl
        jnz .ap
.nx:    dec bl
        jns .r
        dec dl
        jnz .n
        xor bh, bh
        mov bl, [kk]
        mov al, [cnt+bx]
        cmp al, 4
        jne .a3
        mov byte [ecat], 7
        jmp .out
.a3:    cmp al, 3
        jne .a2
        mov bl, [kk+3]
        cmp byte [cnt+bx], 2
        jne .t3
        mov byte [ecat], 6
        jmp .out
.t3:    mov byte [ecat], 3
        jmp .out
.a2:    cmp al, 2
        jne .a1
        mov bl, [kk+2]
        cmp byte [cnt+bx], 2
        jne .p1
        mov byte [ecat], 2
        jmp .out
.p1:    mov byte [ecat], 1
        jmp .out
.a1:    xor ah, ah                      ; cinc valors diferents
        mov al, [kk]
        sub al, [kk+4]
        cmp al, 4
        je .st
        cmp byte [kk], 12               ; escala A-2-3-4-5
        jne .ns
        cmp byte [kk+1], 3
        jne .ns
        cmp byte [kk+4], 0
        jne .ns
        mov byte [kk], 3
        mov byte [kk+1], 2
        mov byte [kk+2], 1
        mov byte [kk+3], 0
.st:    mov byte [ecat], 4
        cmp byte [isfl], 0
        je .out
        mov byte [ecat], 8
        jmp .out
.ns:    mov byte [ecat], 0
        cmp byte [isfl], 0
        je .out
        mov byte [ecat], 5
.out:   mov cl, 4
        mov ch, [kk+1]
        shl ch, cl
        or ch, [kk+2]
        mov al, [kk+3]
        shl al, cl
        or al, [kk+4]
        mov ah, ch
        mov dl, [ecat]
        shl dl, cl
        or dl, [kk]
        xor dh, dh
        ret


; ---- animacio de remenat: dos munts que s'entrellacen ----
shuf_anim:
        mov ax, [ww]
        shr ax, 1
        sub ax, 40
        mov [sfc], ax
        mov word [sf], 0
.f:     mov ax, [sfc]                   ; esborra la franja
        sub ax, 50
        mov bx, 30
        mov cx, [sfc]
        add cx, 135
        mov dx, 100
        call bg_rect
        mov bx, [sf]
        mov al, [sft+bx]
        xor ah, ah
        mov [sfd], ax
        mov word [sfi], 0
.p:     mov ax, [sfi]                   ; munt esquerre
        shl ax, 1
        mov cx, ax
        mov ax, [sfc]
        sub ax, [sfd]
        add ax, cx
        mov [cardx], ax
        mov ax, [sf]
        and ax, 1
        shl ax, 1
        shl ax, 1
        add ax, 36
        add ax, cx
        mov [cardy], ax
        mov al, 0FFh
        call draw_card
        call shuf_snd
        mov ax, [sfi]                   ; munt dret
        shl ax, 1
        mov cx, ax
        mov ax, [sfc]
        add ax, [sfd]
        add ax, cx
        mov [cardx], ax
        mov ax, [sf]
        inc ax
        and ax, 1
        shl ax, 1
        shl ax, 1
        add ax, 36
        add ax, cx
        mov [cardy], ax
        mov al, 0FFh
        call draw_card
        inc word [sfi]
        cmp word [sfi], 2
        jb .p
        inc word [sf]
        cmp word [sf], 8
        jb .f
        mov ax, [sfc]                   ; deixa la franja neta
        sub ax, 50
        mov bx, 30
        mov cx, [sfc]
        add cx, 135
        mov dx, 100
        jmp bg_rect

sft:    db 0,24,44,32,12,40,20,0

shuf_snd:                               ; "brrrt" de cartes: clics curts de to variable
        cmp word [o_so], 0
        je .r
        mov byte [shn], 14
.l:     mov dx, [nz]                    ; LFSR
        shr dx, 1
        jnc .z
        xor dx, 0B400h
.z:     mov [nz], dx
        mov ax, dx
        and ax, 0FFh
        add ax, 300                     ; ~ 2 a 4 kHz
        mov cx, 2900                    ; ~1,2 ms
        call nota2
        mov cx, 4200                    ; ~1,8 ms de silenci
        call pausa
        dec byte [shn]
        jnz .l
.r:     ret

; nota2: AX = divisor PIT, CX = durada en compts (2386 = 1 ms)
nota2:  cmp word [o_so], 0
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
        call pausa
        in al, 61h
        and al, 0FCh
        out 61h, al
.r:     ret

pausa:                                  ; CX = compts del canal 0 (2386 = 1 ms)
        push ax
        push bx
        push dx
        push si
        mov si, 20000                   ; seguretat si el comptador no es mou
        call lat
        mov bx, ax
.w:     dec si
        jz .x
        call lat
        mov dx, bx
        sub dx, ax
        cmp dx, cx
        jb .w
.x:     pop si
        pop dx
        pop bx
        pop ax
        ret
lat:    xor al, al
        out 43h, al
        in al, 40h
        mov ah, al
        in al, 40h
        xchg al, ah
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
        cmp word [hvis], 0
        je .nc
        mov word [li], 0
.c:     mov bx, [li]
        call draw_pc
        mov bx, [li]
        call draw_pl
        cmp word [gst], 3
        jne .nh
        mov bx, [li]
        call draw_hold
.nh:    inc word [li]
        cmp word [li], 5
        jb .c
.nc:    call draw_info
        call draw_status
        call show_hand
        call draw_btns
        call show_m
        ret

; ---- linia de text: [sbuf] acabat en 0, AX = x, BX = y, [tx_c]
put_line:
        mov si, tbuf
        jmp txt_at

; draw_info: fitxes, apostes, pot i puntuacio
draw_info:
        call hide_m
        mov word [tx_c], 1
        xor ax, ax                      ; ordinador
        mov bx, YL1-1
        mov cx, [ww]
        dec cx
        mov dx, YL1+8
        call bg_rect
        mov di, tbuf
        mov si, t_ord
        call cat
        mov ax, [chips+2]
        call fmt_num
        mov si, t_ap
        call cat
        mov ax, [bets+2]
        call fmt_num
        mov byte [di], 0
        mov ax, 8
        mov bx, YL1
        call put_line
        xor ax, ax                      ; jugador
        mov bx, YL2-1
        mov cx, [ww]
        dec cx
        mov dx, YL2+8
        call bg_rect
        mov di, tbuf
        mov si, t_tu
        call cat
        mov ax, [chips]
        call fmt_num
        mov si, t_ap
        call cat
        mov ax, [bets]
        call fmt_num
        mov byte [di], 0
        mov ax, 8
        mov bx, YL2
        call put_line
        xor ax, ax                      ; pot i puntuacio
        mov bx, YPOT-1
        mov cx, [ww]
        dec cx
        mov dx, YPOT+8
        call bg_rect
        mov di, tbuf
        mov si, t_pot
        call cat
        mov ax, [pot]
        call fmt_num
        mov byte [di], 0
        mov ax, di
        sub ax, tbuf
        shl ax, 1
        shl ax, 1
        shl ax, 1
        mov bx, [ww]
        sub bx, ax
        shr bx, 1
        mov ax, bx
        mov bx, YPOT
        call put_line
        mov di, tbuf
        mov si, t_base
        call cat
        mov ax, [unit]
        call fmt_num
        mov byte [di], 0
        mov ax, 8
        mov bx, YPOT
        call put_line
        mov di, tbuf
        mov si, t_mans
        call cat
        mov ax, [wins]
        call fmt_num
        mov byte [di], '-'
        inc di
        mov ax, [loss]
        call fmt_num
        mov si, t_rec
        call cat
        mov ax, [rec]
        call fmt_num
        mov byte [di], 0
        mov ax, di
        sub ax, tbuf
        shl ax, 1
        shl ax, 1
        shl ax, 1
        mov bx, [ww]
        sub bx, ax
        sub bx, 8
        mov ax, bx
        mov bx, YPOT
        call put_line
        jmp show_m

set_stat:
        mov [stat_ptr], ax
        call hide_m
        call draw_status
        jmp show_m

draw_status:
        xor ax, ax
        mov bx, YMSG-1
        mov cx, [ww]
        dec cx
        mov dx, YMSG+8
        call bg_rect
        mov si, [stat_ptr]
        or si, si
        jz .r
        mov ax, 8
        mov bx, YMSG
        mov word [tx_c], TXTC
        call txt_at
        mov word [tx_c], 1
.r:     ret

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

; fmt_num: AX -> xifres decimals a [DI] (BX destruit)
fmt_num:
        push cx
        push dx
        mov bx, 10
        xor cx, cx
.d:     xor dx, dx
        div bx
        push dx
        inc cx
        or ax, ax
        jnz .d
.o:     pop dx
        add dl, '0'
        mov [di], dl
        inc di
        loop .o
        pop dx
        pop cx
        ret

; show_hand: nom de les mans a la linia de baix (esquerra)
show_hand:
        call hide_m
        xor ax, ax
        mov bx, YBTN-2
        mov cx, 367
        mov dx, YBTN+11
        call bg_rect
        cmp word [hn], 0
        je .fi
        mov si, hp
        call eval5
        mov al, [ecat]
        mov [pcat], al
        mov di, tbuf
        cmp word [hn], 2
        je .two
        mov si, t_mama
        call cat
        mov bl, [pcat]
        call .nm
        jmp short .pr
.two:   mov si, t_tu2
        call cat
        mov bl, [pcat]
        call .nm
        mov si, t_ord2
        call cat
        mov bl, [ccat]
        call .nm
.pr:    mov byte [di], 0
        mov word [tx_c], TXTC
        mov ax, 8
        mov bx, YBTN
        call put_line
        mov word [tx_c], 1
.fi:    jmp show_m
.nm:    xor bh, bh
        shl bx, 1
        mov si, [hnames+bx]
        jmp cat

; ---- botons ----
; set_btns: omple bcode/lab/nb segons l'estat
set_btns:
        mov word [nb], 0
        mov ax, [gst]
        cmp ax, 1
        je .bet
        cmp ax, 3
        je .drw
        or ax, ax
        jnz .r
        mov al, 10
        mov si, b_rep
        cmp word [over], 0
        je .a
        mov al, 11
        mov si, b_nova
.a:     jmp add_btn
.r:     ret
.bet:   mov ax, [cur]
        sub ax, [bets]
        mov [tcall], ax
        or ax, ax
        jnz .ig
        xor al, al
        mov si, b_passa
        call add_btn
        jmp short .rs
.ig:    mov di, tbuf
        mov si, b_igual
        call cat
        mov ax, [tcall]
        call fmt_num
        mov byte [di], 0
        xor al, al
        mov si, tbuf
        call add_btn
.rs:    xor bx, bx
        call can_raise
        or ax, ax
        jz .nr
        mov di, tbuf
        mov si, b_aposta
        cmp word [tcall], 0
        je .ap
        mov si, b_apuja
.ap:    call cat
        mov ax, [unit]
        call fmt_num
        mov byte [di], 0
        mov al, 1
        mov si, tbuf
        call add_btn
.nr:    cmp word [tcall], 0
        je .r
        mov al, 2
        mov si, b_retira
        jmp add_btn
.drw:   xor cx, cx                      ; cartes sense retenir
        xor bx, bx
.cn:    cmp byte [hold+bx], 0
        jne .h
        inc cx
.h:     inc bx
        cmp bx, 5
        jb .cn
        or cx, cx
        jnz .cv
        mov al, 3
        mov si, b_quedo
        jmp add_btn
.cv:    mov di, tbuf
        mov si, b_canvia
        call cat
        mov ax, cx
        call fmt_num
        mov byte [di], 0
        mov al, 3
        mov si, tbuf
        call add_btn
        mov al, 4
        mov si, b_quedo
        jmp add_btn

add_btn:                                ; AL = codi, SI = text
        mov bx, [nb]
        mov [bcode+bx], al
        mov ax, bx
        mov cl, 4
        shl ax, cl
        mov di, lab
        add di, ax
.c:     lodsb
        stosb
        or al, al
        jnz .c
        inc word [nb]
        ret

draw_btns:
        call hide_m
        mov ax, 368
        mov bx, YBTN-2
        mov cx, [ww]
        dec cx
        mov dx, YBTN+11
        call bg_rect
        mov word [bxr], 632
        mov ax, [nb]
        mov [bi], ax
.l:     cmp word [bi], 0
        je .fi
        dec word [bi]
        mov ax, [bi]
        mov cl, 4
        shl ax, cl
        add ax, lab
        mov [bsi], ax
        mov si, ax                      ; llargada del text
        xor cx, cx
.n:     cmp byte [si], 0
        je .e
        inc si
        inc cx
        jmp .n
.e:     mov ax, cx
        shl ax, 1
        shl ax, 1
        shl ax, 1
        add ax, 12                      ; amplada del boto
        mov bx, [bxr]
        mov dx, bx
        sub dx, ax
        inc dx                          ; x1
        mov si, [bi]
        shl si, 1
        mov [bx1+si], dx
        mov [bx2+si], bx
        mov ax, dx
        add ax, [ox]
        mov [fr_x1], ax
        mov ax, bx
        add ax, [ox]
        mov [fr_x2], ax
        mov ax, YBTN-2
        add ax, [oy]
        mov [fr_y1], ax
        mov ax, YBTN+9
        add ax, [oy]
        mov [fr_y2], ax
        mov word [fr_col], 1
        push dx
        call fill_rect
        pop dx
        mov [bxr], dx
        sub word [bxr], 9
        mov ax, dx
        add ax, 6
        mov bx, YBTN
        mov si, [bsi]
        mov word [tx_c], 0
        call txt_at
        jmp .l
.fi:    mov word [tx_c], 1
        jmp show_m

; ---- cartes ----
draw_pl:                                ; BX = 0..4: carta del jugador
        mov al, [hp+bx]
        mov dx, YP
        jmp dcard
draw_pc:                                ; BX = 0..4: carta de l'ordinador
        mov al, [hc+bx]
        cmp byte [cshow], 0
        jne .s
        cmp word [o_see], 0
        jne .s
        mov al, 0FFh
.s:     mov dx, YC
dcard:  mov [cardy], dx
        push ax
        mov ax, CSTEP
        mul bx
        add ax, CX0
        mov [cardx], ax
        pop ax
        jmp draw_card

box:                                    ; AX,BX,CX,DX absoluts, [fr_col]
        mov [fr_x1], ax
        mov [fr_y1], bx
        mov [fr_x2], cx
        mov [fr_y2], dx
        jmp fill_rect

save_clip:
        mov ax, [ptsin]
        mov [clx1], ax
        mov ax, [ptsin+2]
        mov [cly1], ax
        mov ax, [ptsin+4]
        mov [clx2], ax
        mov ax, [ptsin+6]
        mov [cly2], ax
        ret

draw_card:                              ; AL = carta o 0FFh (dors)
        mov [cv], al
        mov ax, [cardx]
        add ax, [ox]
        mov [cax], ax
        mov ax, [cardy]
        add ax, [oy]
        mov [cay], ax
        mov ax, [cax]                   ; fora de la zona a repintar?
        cmp ax, [clx2]
        jg .rt
        add ax, CW-1
        cmp ax, [clx1]
        jl .rt
        mov ax, [cay]
        cmp ax, [cly2]
        jg .rt
        add ax, CHH-1
        cmp ax, [cly1]
        jge .vis
.rt:    ret
.vis:   call hide_m
        mov word [fr_col], 1            ; vora negra
        mov ax, [cax]
        mov bx, [cay]
        mov cx, ax
        add cx, CW-1
        mov dx, bx
        add dx, CHH-1
        call box
        mov word [fr_col], 0            ; cara blanca
        mov ax, [cax]
        inc ax
        mov bx, [cay]
        inc bx
        mov cx, [cax]
        add cx, CW-2
        mov dx, [cay]
        add dx, CHH-2
        call box
        cmp byte [cv], 0FFh
        jne .cara
        mov word [fr_col], 4            ; dors: blau amb marc blanc
        mov ax, [cax]
        add ax, 3
        mov bx, [cay]
        add bx, 3
        mov cx, [cax]
        add cx, CW-4
        mov dx, [cay]
        add dx, CHH-4
        call box
        mov word [fr_col], 0
        mov ax, [cax]
        add ax, 6
        mov bx, [cay]
        add bx, 6
        mov cx, [cax]
        add cx, CW-7
        mov dx, [cay]
        add dx, CHH-7
        call box
        mov word [fr_col], 4
        mov ax, [cax]
        add ax, 8
        mov bx, [cay]
        add bx, 8
        mov cx, [cax]
        add cx, CW-9
        mov dx, [cay]
        add dx, CHH-9
        call box
        mov word [fr_col], 7            ; rombe magenta al centre
        mov ax, [cax]
        add ax, 34
        mov bx, [cay]
        add bx, 16
        mov cx, ax
        add cx, 11
        mov dx, bx
        add dx, 15
        call box
        jmp .fi
.cara:  mov al, [cv]
        xor ah, ah
        mov dl, 13
        div dl
        mov [csuit], al
        mov [crank], ah
        mov bx, 1                       ; pics i trevols negres, cors i diamants vermells
        test al, 1
        jz .k
        mov bx, 2
.k:     mov [ccol], bx
        mov [tx_c], bx
        call rank_si
        mov [rlen], cx
        mov ax, [cardx]
        add ax, 4
        mov bx, [cardy]
        add bx, 3
        call txt_at
        call rank_si
        mov ax, [rlen]
        shl ax, 1
        shl ax, 1
        shl ax, 1
        neg ax
        add ax, [cardx]
        add ax, CW-4
        mov bx, [cardy]
        add bx, CHH-11
        call txt_at
        mov word [tx_c], 1
        mov ax, [cax]                   ; pal petit sota l'index
        add ax, 3
        mov bx, [cay]
        add bx, 13
        mov cl, 1
        call pip
        mov al, [crank]
        cmp al, 12
        je .as
        cmp al, 9
        jae .fig
        xor ah, ah                      ; pips de 2 a 10
        mov bx, ax
        shl bx, 1
        mov si, [pipptr+bx]
        lodsb
        mov [pcnt], al
.pp:    lodsb
        mov [pbyte], al
        mov [psi], si
        and al, 15
        mov bl, 9
        mul bl
        shr ax, 1
        add ax, [cay]
        add ax, 4
        mov [py_], ax
        mov al, [pbyte]
        mov cl, 4
        shr al, cl
        mov bl, 18
        mul bl
        add ax, [cax]
        add ax, 16
        mov bx, [py_]
        mov cl, 1
        call pip
        mov si, [psi]
        dec byte [pcnt]
        jnz .pp
        jmp .fi
.as:    mov ax, [cax]
        add ax, 27
        mov bx, [cay]
        add bx, 18
        mov cl, 2
        call pip
        jmp .fi
.fig:   sub al, 9                       ; J Q K: figura = (valor-9)*4 + pal
        shl al, 1
        shl al, 1
        add al, [csuit]
        xor ah, ah
        mov bx, ax
        shl bx, 1
        mov si, [figtab+bx]
        mov ax, [cax]
        add ax, 18
        mov bx, [cay]
        add bx, 8
        call draw_fig
.fi:    jmp show_m

rank_si:                                ; -> SI = text del valor, CX = llargada
        mov al, [crank]
        xor ah, ah
        mov bx, ax
        shl ax, 1
        add bx, ax
        lea si, [rkt+bx]
        mov cx, 1
        cmp byte [si+1], 0
        je .r
        inc cx
.r:     ret

pip:                                    ; AX,BX = x,y absoluts; CL = escala (1 o 2)
        mov [bm_x], ax
        mov [bm_y], bx
        xor ch, ch
        mov [bm_s], cx
        mov [bm_sy], cx
        mov word [bm_w], 13
        mov ax, [ccol]
        mov [bm_c], ax
        mov al, [csuit]
        mov bl, 12
        mul bl
        mov si, ax
        add si, pipS
        mov cx, 6
        jmp draw_bmp

draw_fig:                               ; AX,BX = origen absolut, SI = figura
        mov [fgx], ax
        mov [fgy], bx
        mov [fgsi], si
        mov word [intin], 1
        VDI 23,0,1
        mov si, [fgsi]
.g:     lodsb
        or al, al
        jz .e
        xor ah, ah
        mov [intin], ax
        mov [fgsi], si
        VDI 25,0,1
        mov si, [fgsi]
        lodsb
        mov [fgcnt], al
.r:     lodsb
        xor ah, ah
        add ax, [fgy]
        mov bx, ax
        lodsb
        xor ah, ah
        add ax, [fgx]
        mov [fgxx], ax
        lodsb
        xor ah, ah
        add ax, [fgxx]
        dec ax
        mov cx, ax
        mov ax, [fgxx]
        mov dx, bx
        mov [fgsi], si
        call rect2
        mov si, [fgsi]
        dec byte [fgcnt]
        jnz .r
        jmp .g
.e:     ret

; =====================================================================
;  SO (efectes del poquer)
; =====================================================================
snd_clac:                               ; "tac" de carta: barrit descendent
        mov ax, 400
        mov cx, 3600
        call nota2
        mov ax, 900
        mov cx, 4800
        call nota2
        mov ax, 1800
        mov cx, 7000
        jmp nota2
snd_tap:
        mov ax, 600
        mov cx, 3600
        call nota2
        mov ax, 1400
        mov cx, 4800
        jmp nota2
snd_chip:
        mov ax, 700
        mov cx, 1
        call nota
        mov ax, 560
        mov cx, 1
        jmp nota
snd_fold:
        mov ax, 4000
        mov cx, 2
        jmp nota
snd_shuf:
        mov bx, 30
.l:     push bx
        mov cx, 150
        call soroll
        pop bx
        add bx, 6
        cmp bx, 120
        jb .l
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


cat:    mov al, [si]
        or al, al
        jz .r
        mov [di], al
        inc si
        inc di
        jmp cat
.r:     ret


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

hide_m: inc word [hcnt]
        cmp word [hcnt], 1
        jne .r
        mov word [int_in], 256
        AES 78,1,1,0,0
.r:     ret
show_m: cmp word [hcnt], 0
        je .r
        dec word [hcnt]
        jne .r
        mov word [int_in], 257
        AES 78,1,1,0,0
.r:     ret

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
        call save_clip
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
        call save_clip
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
;  SO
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
        OB 0,8,33,25,0,0,0,0,0,0301h,80,19              ; 7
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
        OB 20,-1,-1,28,0,0,t_repartir,0,0,1,28,1        ; 19
        OB 21,-1,-1,28,0,8,m_sep28,0,0,2,28,1           ; 20
        OB 17,-1,-1,28,0,0,t_sortir,0,0,3,28,1          ; 21
        OB 33,23,32,20,0,0,1100h,0FFh,21,0,30,10        ; 22 Opcions
        OB 24,-1,-1,28,0,0,t_b5,0,0,0,30,1              ; 23
        OB 25,-1,-1,28,0,0,t_b10,0,0,1,30,1             ; 24
        OB 26,-1,-1,28,0,0,t_b20,0,0,2,30,1             ; 25
        OB 27,-1,-1,28,0,8,m_sep30b,0,0,3,30,1          ; 26 separador
        OB 28,-1,-1,28,0,0,t_facil,0,0,4,30,1           ; 27
        OB 29,-1,-1,28,0,0,t_normal,0,0,5,30,1          ; 28
        OB 30,-1,-1,28,0,0,t_dificil,0,0,6,30,1         ; 29
        OB 31,-1,-1,28,0,8,m_sep30,0,0,7,30,1           ; 30
        OB 32,-1,-1,28,0,0,t_so,0,0,8,30,1              ; 31
        OB 22,-1,-1,28,0,0,t_see,0,0,9,30,1             ; 32
        OB 7,34,35,20,0,0,1100h,0FFh,30,0,28,2          ; 33 Ajuda
        OB 35,-1,-1,28,0,0,t_regles,0,0,0,28,1          ; 34
        OB 33,-1,-1,28,20h,0,t_quant2,0,0,1,28,1        ; 35

t_desk:    db " Pïquer ",0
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
MI t_quant, "  Quant a Pïquer..."
MI m_sep22, "----------------------"
MI m_acc1, "  Desk Accessory"
MI m_acc2, "  Desk Accessory"
MI m_acc3, "  Desk Accessory"
MI m_acc4, "  Desk Accessory"
MI m_acc5, "  Desk Accessory"
MI m_acc6, "  Desk Accessory"
%define MW 28
MI t_nova, "  Nova partida        N"
MI t_repartir, "  Repartir mÖ         R"
MI m_sep28, "----------------------------"
MI t_sortir, "  Sortir              Q"
MI t_regles, "  Com es juga..."
MI t_quant2, "  Quant a Pïquer..."
%define MW 30
MI t_b5, "  Aposta de 5 fitxes"
MI t_b10, "  Aposta de 10 fitxes"
MI t_b20, "  Aposta de 20 fitxes"
MI t_facil, "  Ordinador fÖcil"
MI t_normal, "  Ordinador normal"
MI t_dificil, "  Ordinador dif°cil"
MI m_sep30b, "------------------------------"
MI m_sep30, "------------------------------"
MI t_so, "  So"
MI t_see, "  Veure cartes de l'ordinador"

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
        call .b
        mov ax, 24
        call .b
        mov ax, 25
        call .b
        mov ax, 27
        call .l
        mov ax, 28
        call .l
        mov ax, 29
        call .l
        mov ax, 31
        mov bx, [o_so]
        call marca
        mov ax, 32
        mov bx, [o_see]
        jmp marca
.b:     push ax                         ; aposta: obj 23..25 = 0..2
        sub ax, 23
        xor bx, bx
        cmp ax, [o_bet]
        jne .b1
        inc bx
.b1:    pop ax
        jmp marca
.l:     push ax                         ; nivell: obj 27..29 = 1..3
        sub ax, 26
        xor bx, bx
        cmp ax, [o_lev]
        jne .l1
        inc bx
.l1:    pop ax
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
        cmp ax, 35
        je .quant
        cmp ax, 34
        je .regles
        cmp ax, 18
        je accio_nova
        cmp ax, 19
        je accio_repartir
        cmp ax, 21
        je ask_quit
        cmp ax, 23
        jb .r
        cmp ax, 25
        ja .n1
        sub ax, 23
        mov [o_bet], ax
        call set_unit
        call marques
        jmp draw_info
.n1:    cmp ax, 27
        jb .r
        cmp ax, 29
        ja .n2
        sub ax, 26
        mov [o_lev], ax
        jmp marques
.n2:    cmp ax, 31
        jne .n3
        xor word [o_so], 1
        jmp marques
.n3:    cmp ax, 32
        jne .r
        xor word [o_see], 1
        call marques
        cmp word [hvis], 0
        je .r
        call hide_m
        mov word [li], 0
.v:     mov bx, [li]
        call draw_pc
        inc word [li]
        cmp word [li], 5
        jb .v
        jmp show_m
.r:     ret
.quant: mov ax, al_quant
        call alerta
        jmp sync_mouse
.regles: mov ax, al_regles1
        call alerta
        call sync_mouse
        mov ax, al_regles2
        call alerta
        jmp sync_mouse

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
ubt:    dw 5, 10, 20
bluff:  db 0, 8, 15                     ; aposta sense res (per nivell)
betp:   db 0, 25, 60, 80, 90            ; aposta sense res (per foráa)
rbluff: db 0, 4, 8                      ; apujada de farol davant una aposta
cp0:    db 35, 18, 8                    ; iguala amb res
cp1:    db 80, 62, 50                   ; iguala amb parella baixa
raisep: db 0, 0, 25, 50, 70             ; apujada amb mÖ bona
amsgs:  dw m00, m01, m02, m03, m04, m10, m11, m12, m13, m14
m00:    db "Passes.",0
m01:    db "Iguales",0
m02:    db "Apostes",0
m03:    db "Apujes",0
m04:    db "Et retires.",0
m10:    db "L'ordinador passa.",0
m11:    db "L'ordinador iguala",0
m12:    db "L'ordinador aposta",0
m13:    db "L'ordinador apuja",0
m14:    db "L'ordinador es retira.",0
rkt:    db "2",0,0, "3",0,0, "4",0,0, "5",0,0, "6",0,0, "7",0,0, "8",0,0, "9",0,0
        db "10",0, "J",0,0, "Q",0,0, "K",0,0, "A",0,0
hnames: dw h0, h1, h2, h3, h4, h5, h6, h7, h8
h0:     db "Carta alta",0
h1:     db "Parella",0
h2:     db "Doble parella",0
h3:     db "Trio",0
h4:     db "Escala",0
h5:     db "Color",0
h6:     db "Full",0
h7:     db "Pïquer",0
h8:     db "Escala de color",0
pipptr: dw p2, p3, p4, p5, p6, p7, p8, p9, p10
p2:     db 2, 16, 24
p3:     db 3, 16, 20, 24
p4:     db 4, 0, 32, 8, 40
p5:     db 5, 0, 32, 8, 40, 20
p6:     db 6, 0, 32, 4, 36, 8, 40
p7:     db 7, 0, 32, 4, 36, 8, 40, 18
p8:     db 8, 0, 32, 4, 36, 8, 40, 18, 22
p9:     db 9, 0, 32, 3, 35, 5, 37, 8, 40, 20
p10:    db 10, 0, 32, 3, 35, 5, 37, 8, 40, 18, 22

titol:    db ' Pïquer contra l',39,'ordinador ', 0
msg_vdi:  db "[1][No es pot obrir l'estacio de treball VDI.][Sortir]",0
msg_win:  db "[1][No es pot crear la finestra de GEM.][Sortir]",0
msg_quit: db "[2][Vols sortir del joc?][Sortir|Continuar]",0
msg_nova: db "[2][Si comences una partida nova|perdrÖs les fitxes actuals.| |N'estÖs segur?][Nova|Continuar]",0
msg_guany: db "[1][HAS GUANYAT LA PARTIDA!| |L'ordinador s'ha quedat|sense fitxes.][Una altra|Ara no]",0
msg_perd: db "[1][HAS PERDUT LA PARTIDA!| |T'has quedat sense fitxes.][Una altra|Ara no]",0
al_quant: db "[1][POQUER 0.1| |Pïquer de 5 cartes amb canvi|per a l'Amstrad PC1512][D'acord]",0
al_regles1: db "[1][Aposta base i 5 cartes cadasc£.|Aposta, canvia les cartes que|no vulguis (clic a les que|vols retenir) i torna a apostar.|Guanya la millor mÖ.][D'acord]",0
al_regles2: db "[1][De mÇs a menys valor:|Escala de color, Pïquer, Full,|Color, Escala, Trio,|Doble parella, Parella|i Carta alta.][D'acord]",0

s_ini:    db "Prem Repartir (tecla R) per comenáar. Tens 200 fitxes.",0
s_rep:    db "Cartes repartides.",0
s_torn:   db "  Tens el torn.",0
s_ret:    db "  Clica les cartes que vols retenir i prem Canviar.",0
f_tu:     db "Et retires. L'ordinador guanya ",0
f_oc:     db "L'ordinador es retira. Guanyes ",0
f_ord:    db "L'ordinador guanya ",0
f_gu:     db "GUANYES ",0
f_pt:     db " fitxes.",0
f_fx:     db " fitxes!",0
s_emp:    db "EMPAT: es reparteix el pot.",0
d_has:    db "Has canviat ",0
d_ord:    db " cartes. L'ordinador en canvia ",0
d_fi:     db ".",0
t_ord:    db "ORDINADOR   Fitxes: ",0
t_tu:     db "TU   Fitxes: ",0
t_ap:     db "    Aposta: ",0
t_pot:    db "POT: ",0
t_base:   db "Aposta base: ",0
t_mans:   db "Mans ",0
t_rec:    db "  Räcord ",0
t_mama:   db "La teva mÖ: ",0
t_tu2:    db "Tu: ",0
t_ord2:   db "  Ordinador: ",0
t_rete:   db "RETê",0
b_rep:    db "Repartir",0
b_nova:   db "Nova partida",0
b_passa:  db "Passar",0
b_igual:  db "Igualar ",0
b_aposta: db "Apostar ",0
b_apuja:  db "Apujar ",0
b_retira: db "Retirar",0
b_canvia: db "Canviar ",0
b_quedo:  db "Em quedo",0
tx_c:     dw 1

aespb:    dw control,0, aesglob,0, int_in,0, int_out,0, addr_in,0, addr_out,0
vdipb:    dw contrl,0, intin,0, ptsin,0, intout,0, ptsout,0


%include "POQUER.INC"

; =====================================================================
;  MEMORIA DE TREBALL (BSS, a zero en arrencar)
; =====================================================================
fi_imatge:
control:  resw 5
aesglob:  resw 15
int_in:   resw 16
int_out:  resw 8
addr_in:  resw 4
addr_out: resw 2
contrl:   resw 12
intin:    resw 128
sf: resw 1
shn: resb 1
sfc: resw 1
sfd: resw 1
sfi: resw 1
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
hcnt: resw 1
chips: resw 2
bets: resw 2
actd: resw 2
pot: resw 1
unit: resw 1
cur: resw 1
raises: resw 1
tomove: resw 1
gst: resw 1
street: resw 1
first: resw 1
cdelay: resw 1
over: resw 1
hvis: resw 1
hn: resw 1
played: resw 1
wins: resw 1
loss: resw 1
ties: resw 1
rec: resw 1
dpos: resw 1
li: resw 1
mpl: resw 1
mcan: resw 1
nb: resw 1
bxr: resw 1
bi: resw 1
bsi: resw 1
cy_: resw 1
cx_: resw 1
actor: resw 1
tcall: resw 1
lastamt: resw 1
atype: resw 1
potw: resw 1
canr: resw 1
rr: resw 1
lvl: resw 1
hx: resw 1
fsu: resw 1
cardx: resw 1
cardy: resw 1
cax: resw 1
cay: resw 1
rlen: resw 1
pcnt: resw 1
py_: resw 1
fgx: resw 1
fgy: resw 1
fgsi: resw 1
fgcnt: resw 1
fgxx: resw 1
clx1: resw 1
cly1: resw 1
clx2: resw 1
cly2: resw 1
o_bet: resw 1
o_lev: resw 1
o_so: resw 1
o_see: resw 1
mn_prevb: resw 1
mn_mx: resw 1
mn_my: resw 1
fr_x1: resw 1
fr_y1: resw 1
fr_x2: resw 1
fr_y2: resw 1
fr_col: resw 1
tx_x: resw 1
tx_y: resw 1
tx_s: resw 1
stat_ptr: resw 1
bm_ptr: resw 1
bm_n: resw 1
bm_r: resw 1
bm_row: resw 1
bm_c0: resw 1
bm_rs: resw 1
bm_w: resw 1
bm_s: resw 1
bm_sy: resw 1
bm_x: resw 1
bm_y: resw 1
bm_c: resw 1
sc0: resw 2
sc1: resw 2
psi: resw 1
ccol: resw 1
bestc: resb 1
cshow: resb 1
cv: resb 1
csuit: resb 1
crank: resb 1
acode: resb 1
pcat: resb 1
ccat: resb 1
stre: resb 1
ecat: resb 1
isfl: resb 1
s0: resb 1
pcnt_: resb 1
pbyte: resb 1
deck: resb 52
hp: resb 5
hc: resb 5
hold: resb 5
keep: resb 5
cnt: resb 13
kk: resb 5
sc4: resb 4
bcode: resb 4
lab: resb 64
bx1: resw 4
bx2: resw 4
sbuf: resb 100
tbuf: resb 100

fi_bss:
