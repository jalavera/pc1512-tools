; =====================================================================
;  MINES  -  buscamines per a GEM desktop 2 (Amstrad PC1512)
;  Versio 0.23
;
;  Compilar:  python3 build.py MINES.ASM MINES.APP   (requereix nasm)
;
;  Nivells: 1 = principiant (9x9, 10 mines)
;           2 = intermedi   (16x16, 40 mines)
;           3 = expert      (16x30, 99 mines)
;  Ratolí:  clic esquerre = descobrir;  clic dret = marcar / desmarcar
;  Teclat:  N = partida nova;  1 / 2 / 3 = nivell;  Q o ESC = sortir
;  Crides GEM:  AES -> INT EFh, CX=200, ES:BX   VDI -> CX=473h, DS:DX
;  El ratoli es mira cada 50 ms (graf_mkstate), perque cal distingir
;  el boto esquerre del dret.
; =====================================================================

%include "exe.inc"

; ---------- geometria ----------
CELL    equ 16                  ; costat de cada casella (px)
PANH    equ 24                  ; alcada del panell superior (px)
BX0     equ 24                  ; origen del tauler dins la finestra
BY0     equ 30                  ; el tauler comença 3 px mes avall (hi ha la linia de separacio)
CELLH   equ 9                   ; alcada de la casella (vora compartida): 8 de interior
MAXC    equ 480                 ; caselles maximes (16 x 30)
WIN_W   equ 528                 ; area de treball fixa: prou per a l'Expert
WIN_H   equ 320                 ;   (BX0 + 30*16 + BX0 , BY0 + 16*16 + 16)
TICK_MS equ 50                  ; periode d'interrupcio del rellotge

TIPUS_FIN   equ 0003h
WF_WORKXYWH equ 4
WF_FIRSTXYWH equ 11
WF_NEXTXYWH equ 12
WF_TOP equ 10
WF_NAME     equ 2
WM_REDRAW   equ 20
WM_CLOSED   equ 22
MU_EVT      equ 51              ; MU_KEYBD (1) | MU_BUTTON (2) | MU_MESAG (16) | MU_TIMER (32)              ; MU_KEYBD (1) | MU_MESAG (16) | MU_TIMER (32)

%macro AES 5                    ; opcode, n_int_in, n_int_out, n_addr_in, n_addr_out
        call aes_t
        db %1, %2, %3, %4, %5
%endmacro

%macro VDI 3-4 0                ; opcode, n_ptsin, n_intin, subfuncio
        call vdi_t
        db %1, %2, %3, %4
%endmacro

; =====================================================================
inici:
        mov ax, cs
        mov ds, ax
        mov es, ax
        cld
        mov di, fi_imatge               ; BSS a zero
        mov cx, fi_bss - fi_imatge
        xor al, al
        rep stosb
        call init_punters

        AES 10,0,1,0,0                  ; appl_init
        cmp ax, -1
        jne .g1
        jmp dos_fi
.g1:    AES 77,0,5,0,0                  ; graf_handle
        mov [vhandle], ax               ; com VINTIU (wchar) abans d'obrir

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
        mov word [intin], 1             ; vsf_perimeter(on), com VINTIU
        VDI 104,0,1

        call fes_menu                   ; punters dels textos del menu
        mov word [int_in], 1
        mov word [addr_in], menu_tree
        mov [addr_in+2], ds
        AES 30,1,1,1,0                  ; menu_bar: primer la barra, aixi l'escriptori la descompta
        mov word [int_in], 0            ; area de l'escriptori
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

        call posa_wh                    ; titol
        mov word [int_in+2], WF_NAME
        mov word [int_in+4], titol
        mov [int_in+6], ds
        mov word [int_in+8], 0
        mov word [int_in+10], 0
        AES 105,6,1,0,0

        call posa_wh                    ; obrir
        mov si, escr
        mov di, int_in+2
        mov cx, 4
        rep movsw
        AES 101,5,1,0,0

        call posa_wh                    ; area de treball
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
        mov ah, 0                       ; llavor del generador: hora del DOS
        int 1Ah
        mov [seed], dx

        mov word [mn_lev], 0
        ; si el boto ja esta premut en arrencar (doble clic del llancador),
        ; no ha de comptar com a pulsacio nova
        AES 79,0,5,0,0
        mov ax, [int_out+6]
        mov [mn_prevb], ax
        call new_game
        call redraw_all

; ---------- bucle principal ----------
main_loop:
.lp:    call wait_ev
        mov ax, [int_out]
        test ax, 16                     ; missatge de finestra?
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
.m3:    cmp ax, 10                      ; MN_SELECTED
        jne .lp
        call menu_sel
        jmp .lp
.nm:    mov ax, [int_out]
        test ax, 1                      ; tecla?
        jz .nt
        mov al, [int_out+10]
        call do_key
        jmp .lp
.nt:    mov ax, [int_out]
        test ax, 2                      ; boto del ratoli: mira el clic
        jz .tk
        call mouse_poll
.tk:    mov ax, [int_out]
        test ax, 32                     ; rellotge?
        jz .lp
        call on_tick
        jmp .lp

; evnt_multi amb teclat, missatges i rellotge de 50 ms
wait_ev:
        mov di, int_in
        mov cx, 16
        xor ax, ax
        rep stosw
        mov word [int_in], MU_EVT
        mov word [int_in+2], 1
        mov word [int_in+4], 1          ; boto esquerre
        mov word [int_in+6], 1          ; premut
        mov word [int_in+28], TICK_MS
        mov word [int_in+30], 0
        mov word [addr_in], msgbuf
        mov [addr_in+2], ds
        AES 25,16,7,1,0
        ret

; tecles: N nova, 1/2/3 nivell, Q o ESC sortir
do_key:
        cmp al, 'N'
        je .nw
        cmp al, 'n'
        je .nw
        cmp al, '1'
        je .l0
        cmp al, '2'
        je .l1
        cmp al, '3'
        je .l2
        cmp al, 'Q'
        je .q
        cmp al, 'q'
        je .q
        cmp al, 27
        je .q
        ret
.l0:    mov bx, 0
        jmp .lv
.l1:    mov bx, 1
        jmp .lv
.l2:    mov bx, 2
.lv:    push bx
        mov ax, msg_nivell
        call confirma
        pop bx
        jc .no
        mov [mn_lev], bx
        jmp .go
.nw:    mov ax, msg_nova
        call confirma
        jc .no
.go:    call new_game
        call redraw_all
.no:    ret
.q:     call ask_quit
        ret

; confirma: si hi ha una partida en marxa, AX = avis (form_alert); CF=1 si es cancel.la
confirma:
        cmp word [mn_gst], 1
        jne .ok
        mov word [int_in], 2
        mov [addr_in], ax
        mov [addr_in+2], ds
        AES 52,1,1,1,0                  ; form_alert
        cmp word [int_out], 1
        je .ok
        stc
        ret
.ok:    clc
        ret
msg_nivell: db "[2][Si canvies de nivell es perdr",85h,"|la partida actual.| |N'est",85h,"s segur?][Canviar|Continuar]",0
msg_nova:   db "[2][Si comences una partida nova|es perdr",85h," l'actual.| |N'est",85h,"s segur?][Nova|Continuar]",0

; rellotge: compta el temps mentre la partida va; mira el ratoli
on_tick:
        cmp word [mn_gst], 1
        jne .ck
        cmp word [mn_ticks], 19980
        jae .ck
        inc word [mn_ticks]
        mov ax, [mn_ticks]
        xor dx, dx
        mov bx, 20
        div bx
        or dx, dx
        jnz .ck
        mov word [mn_pend], 1           ; cada segon, repintar el temps
.ck:    call mouse_poll
        call check_win                  ; xarxa de seguretat: comprova la victoria cada tic
        call refresh
        call end_msg
        ret

; avis de final de partida (un cop dibuixat el tauler)
end_msg:
        mov al, [mn_endf]
        or al, al
        jz .r
        mov byte [mn_endf], 0
        cmp al, 2
        je .win
        mov ax, msg_lose
        jmp alerta
.win:   mov ax, [mn_ft]
        mov [mn_fv], ax
        mov si, msg_w1
        mov di, mn_am
        call fmt_label
        mov si, msg_w2
.c:     mov al, [si]
        mov [di], al
        inc si
        inc di
        or al, al
        jnz .c
        mov ax, mn_am
        jmp alerta
.r:     ret
msg_lose: db "[1][Has trobat una mina!| |Torna-ho a provar.][D'acord]",0
msg_w1:   db "[1][Has guanyat!| |Temps: ",0
msg_w2:   db " segons][D'acord]",0

; graf_mkstate: detecta la pulsacio (no mantinguda) de cada boto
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
        and ax, bx                      ; botons premuts ara i no abans
        mov [mn_new], ax
        test ax, 1
        jz .r
        mov word [mn_btn], 1
        call click_at
.r:     mov ax, [mn_new]
        test ax, 2
        jz .d
        mov word [mn_btn], 2
        call click_at
.d:     ret

; clic a (mn_mx, mn_my): panell o tauler
click_at:
        mov ax, [mn_my]
        sub ax, [oy]
        js .out
        mov [mn_ry], ax
        mov ax, [mn_mx]
        sub ax, [ox]
        js .out
        mov [mn_rx], ax
        cmp word [mn_ry], PANH
        jge .board
        cmp byte [mn_btn], 1            ; el panell nomes accepta el boto esquerre
        jne .out
        jmp .out
.board: mov ax, [mn_ry]
        sub ax, BY0
        js .out
        xor dx, dx
        mov bx, CELLH
        div bx
        cmp ax, [gh]
        jae .out
        mov [mn_cr], ax
        mov ax, [mn_rx]
        sub ax, BX0
        js .out
        xor dx, dx
        mov bx, CELL
        div bx
        cmp ax, [gw]
        jae .out
        mov [mn_cc], ax
        mov ax, [mn_cr]
        mul word [gw]
        add ax, [mn_cc]
        call cell_click
.out:   ret

; caixes del panell (coordenades relatives): x1, x2, y1, y2, accio
panel_tab:
        dw 8, 48, 2, 18, 1              ; [Nou]
        dw 56, 160, 2, 18, 2            ; [Principiant]
        dw 168, 256, 2, 18, 3           ; [Intermedi]
        dw 264, 336, 2, 18, 4           ; [Expert]
        dw 344, 408, 2, 18, 5           ; [Sortir]
        dw 200, 240, 22, 38, 6          ; cara: partida nova
        dw 0FFFFh

panel_click:
        mov si, panel_tab
.l:     cmp word [si], 0FFFFh
        je .no
        mov bx, [mn_rx]
        cmp bx, [si]
        jl .nx
        cmp bx, [si+2]
        jge .nx
        mov bx, [mn_ry]
        cmp bx, [si+4]
        jl .nx
        cmp bx, [si+6]
        jge .nx
        mov ax, [si+8]
        call do_action
        ret
.nx:    add si, 10
        jmp .l
.no:    ret

; AX = accio del panell
do_action:
        cmp ax, 5
        je .sort
        cmp ax, 2
        jb .ng
        cmp ax, 4
        ja .ng
        sub ax, 2
        mov [mn_lev], ax
.ng:    call new_game
        call redraw_all
        ret
.sort:  jmp sortir

; =====================================================================
;  PARTIDA
; =====================================================================
lv_w:   dw 9, 16, 30
lv_h:   dw 9, 16, 16
lv_m:   dw 10, 40, 99

new_game:                               ; prepara el tauler segons mn_lev
        mov word [mn_boom], 0FFFFh
        mov byte [mn_endf], 0
        mov bx, [mn_lev]
        shl bx, 1
        mov ax, [lv_w+bx]
        mov [gw], ax
        mov ax, [lv_h+bx]
        mov [gh], ax
        mov ax, [lv_m+bx]
        mov [gm], ax
        mov ax, [gw]
        mul word [gh]
        mov [gn], ax
        mov di, mn_mine                 ; mines, cnt, st i dirty a zero
        mov cx, MAXC*4
        xor al, al
        rep stosb
        mov di, mn_dirty                ; tot per repintar
        mov cx, [gn]
        mov al, 1
        rep stosb
        mov word [mn_nflag], 0
        mov word [mn_nrev], 0
        mov word [mn_gst], 0            ; 0 = esperant 1r clic, 1 = jugant, 2 = guanyat, 3 = perdut
        mov word [mn_ticks], 0
        mov word [mn_pend], 1
        ret

; primer clic: col.loca les mines lluny de la casella triada
place_mines:                            ; AX = casella segura
        xor dx, dx
        mov bx, [gw]
        div bx
        mov [mn_sr], ax
        mov [mn_sc], dx
        mov word [mn_pl], 0
.lp:    mov ax, [mn_pl]
        cmp ax, [gm]
        jae .fin
        call rnd
        xor dx, dx
        div word [gn]                   ; DX = casella a l'atzar
        mov bx, dx
        cmp byte [mn_mine+bx], 1
        je .lp
        mov ax, bx
        xor dx, dx
        div word [gw]                   ; AX = fila, DX = columna
        mov [mn_tr], ax
        mov [mn_tc], dx
        mov ax, [mn_tr]
        sub ax, [mn_sr]
        cmp ax, -1
        jl .ok
        cmp ax, 1
        jg .ok
        mov ax, [mn_tc]
        sub ax, [mn_sc]
        cmp ax, -1
        jl .ok
        cmp ax, 1
        jg .ok
        jmp .lp                         ; massa a prop de la segura
.ok:    mov ax, [mn_tr]
        mul word [gw]
        add ax, [mn_tc]
        mov bx, ax
        mov byte [mn_mine+bx], 1
        inc word [mn_pl]
        jmp .lp
.fin:   call count_all
        ret

rnd:                                    ; generador lineal; AX = nou valor
        mov ax, [seed]
        mov dx, 25173
        mul dx
        add ax, 13849
        mov [seed], ax
        ret

count_all:                              ; calcula el nombre de mines veines de cada casella
        mov word [mn_i], 0
.l:     mov bx, [mn_i]
        cmp bx, [gn]
        jae .d
        mov ax, bx
        call neighbours
        mov word [mn_c], 0
        mov word [mn_k], 0
.k:     mov bx, [mn_k]
        cmp bx, [nb_n]
        jae .st
        shl bx, 1
        mov bx, [nbuf+bx]
        cmp byte [mn_mine+bx], 1
        jne .kn
        inc word [mn_c]
.kn:    inc word [mn_k]
        jmp .k
.st:    mov bx, [mn_i]
        mov al, [mn_c]
        mov [mn_cnt+bx], al
        inc word [mn_i]
        jmp .l
.d:     ret

; neighbours: AX = casella -> nbuf[0..nb_n-1] = veines valides
neighbours:
        xor dx, dx
        mov bx, [gw]
        div bx
        mov [nb_r], ax
        mov [nb_c], dx
        mov word [nb_n], 0
        mov word [nb_dr], -1
.r:     mov word [nb_dc], -1
.c:     mov ax, [nb_dr]
        or ax, [nb_dc]
        jz .skip
        mov ax, [nb_r]
        add ax, [nb_dr]
        mov [nb_rr], ax
        cmp ax, 0
        jl .skip
        cmp ax, [gh]
        jge .skip
        mov ax, [nb_c]
        add ax, [nb_dc]
        mov [nb_cc], ax
        cmp ax, 0
        jl .skip
        cmp ax, [gw]
        jge .skip
        mov ax, [nb_rr]
        mul word [gw]
        add ax, [nb_cc]
        mov bx, [nb_n]
        shl bx, 1
        mov [nbuf+bx], ax
        inc word [nb_n]
.skip:  inc word [nb_dc]
        cmp word [nb_dc], 1
        jle .c
        inc word [nb_dr]
        cmp word [nb_dr], 1
        jle .r
        ret

; clic en una casella: AX = index, mn_btn = 1 (esquerre) o 2 (dret)
cell_click:
        mov [mn_ci], ax
        mov bx, ax
        mov cl, [mn_st+bx]
        cmp word [mn_gst], 2
        jae .ret
        cmp byte [mn_btn], 2
        je .dret
        cmp cl, 0                       ; nomes les caselles tapades
        jne .ret
        cmp word [mn_gst], 0
        jne .go
        mov ax, [mn_ci]
        call place_mines
        mov word [mn_gst], 1
.go:    mov bx, [mn_ci]
        cmp byte [mn_mine+bx], 1
        je .boom
        call reveal_flood
        call check_win
        jmp .fin
.boom:  mov word [mn_gst], 3
        mov ax, [mn_ci]
        mov [mn_boom], ax
        mov byte [mn_endf], 3
        call show_mines
        jmp .fin
.dret:  cmp cl, 1
        je .ret
        cmp cl, 2
        je .unf
        mov bx, [mn_ci]
        mov byte [mn_st+bx], 2
        mov byte [mn_dirty+bx], 1
        inc word [mn_nflag]
        jmp .fin
.unf:   mov bx, [mn_ci]
        mov byte [mn_st+bx], 0
        mov byte [mn_dirty+bx], 1
        dec word [mn_nflag]
.fin:   mov word [mn_pend], 1
.ret:   ret

; descobreix la casella mn_ci i, si es 0, tot el seu voltant (en amplada)
reveal_flood:
        mov word [mn_qh], 0
        mov word [mn_qt], 0
        mov bx, [mn_ci]
        mov byte [mn_st+bx], 1
        mov byte [mn_dirty+bx], 1
        inc word [mn_nrev]
        mov bx, [mn_qt]
        shl bx, 1
        mov ax, [mn_ci]
        mov [mn_q+bx], ax
        inc word [mn_qt]
.lp:    mov bx, [mn_qh]
        cmp bx, [mn_qt]
        jae .d
        inc word [mn_qh]
        shl bx, 1
        mov ax, [mn_q+bx]
        mov bx, ax
        cmp byte [mn_cnt+bx], 0
        jne .lp
        call neighbours                 ; AX = casella (ja es a AX)
        mov word [mn_k], 0
.k:     mov bx, [mn_k]
        cmp bx, [nb_n]
        jae .lp
        shl bx, 1
        mov bx, [nbuf+bx]
        cmp byte [mn_st+bx], 0
        jne .kn
        cmp byte [mn_mine+bx], 1
        je .kn
        mov byte [mn_st+bx], 1
        mov byte [mn_dirty+bx], 1
        inc word [mn_nrev]
        mov si, [mn_qt]
        shl si, 1
        mov [mn_q+si], bx
        inc word [mn_qt]
.kn:    inc word [mn_k]
        jmp .k
.d:     ret

check_win:                              ; totes les caselles lliures descobertes? (es comprova directament)
        cmp word [mn_gst], 1
        jne .r
        xor bx, bx
.l:     cmp bx, [gn]
        jae .w
        cmp byte [mn_mine+bx], 1
        je .n
        cmp byte [mn_st+bx], 1
        jne .r
.n:     inc bx
        jmp .l
.w:     mov word [mn_gst], 2
        mov byte [mn_endf], 2
        call show_mines
.r:     ret

; al final de la partida: mines a la vista (perdut) o marcades (guanyat)
show_mines:
        mov word [mn_i], 0
.l:     mov bx, [mn_i]
        cmp bx, [gn]
        jae .d
        cmp byte [mn_mine+bx], 1
        jne .n
        cmp word [mn_gst], 2
        je .w
        cmp byte [mn_st+bx], 2          ; mina marcada: es queda marcada
        je .set
        mov byte [mn_st+bx], 1
        jmp .set
.w:     cmp byte [mn_st+bx], 2
        je .set
        mov byte [mn_st+bx], 2
        inc word [mn_nflag]
.set:   mov byte [mn_dirty+bx], 1
.n:     inc word [mn_i]
        jmp .l
.d:     ret

; =====================================================================
;  DIBUIX
; =====================================================================
; refresca nomes el que ha canviat (si cal)
refresh:
        cmp byte [mn_pend], 0
        je .r
        mov byte [mn_pend], 0
        call hide_m
        call paint_dirty
        call paint_info
        call show_m
.r:     ret

redraw_all:                             ; repinta tota la finestra
        call hide_m
        mov word [fr_col], 0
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
        call fondo_verd                 ; fons de la finestra: trama verda
        mov word [fr_col], 0
        mov ax, [ox]
        mov [fr_x1], ax
        mov ax, [oy]
        mov [fr_y1], ax
        mov ax, [ox]
        add ax, [ww]
        dec ax
        mov [fr_x2], ax
        mov ax, [oy]
        add ax, PANH
        dec ax
        mov [fr_y2], ax
        call fill_rect                  ; banda del panell: blanca
        mov ax, [oy]                    ; linia negra de separacio, 2 px
        add ax, PANH
        mov [fr_y1], ax
        inc ax
        mov [fr_y2], ax
        mov word [fr_col], 1
        call fill_rect
        mov di, mn_dirty
        mov cx, [gn]
        mov al, 1
        rep stosb
        mov word [mn_fm], 0FFFFh        ; força el repintat del panell d'estat
        mov word [mn_ft], 0FFFFh
        mov word [mn_ff], 0FFFFh
        call paint_dirty
        call paint_info
        call show_m
        ret

; fons de color sòlid (verd) a tota la finestra
fondo_verd:
        mov word [intin], 1             ; fons sòlid
        VDI 23,0,1
        mov word [intin], 3             ; verd
        VDI 25,0,1
        call omple_finestra
        ret

; omple tota l'area de treball de la finestra (ox, oy, ww, wh)
omple_finestra:
        mov ax, [ox]
        mov bx, [oy]
        mov cx, [ox]
        add cx, [ww]
        dec cx
        mov dx, [oy]
        add dx, [wh]
        dec dx
        call rect2
        ret

; repintat GEM: per a cada rectangle que cal redibuixar, retalla i repinta
redraw_rects:
        mov word [int_in], 1
        AES 107,1,1,0,0                 ; wind_update(BEG)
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
        AES 107,1,1,0,0                 ; wind_update(END)
        ret

; retall: l'area de treball de la finestra (ox, oy, ww, wh)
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

paint_panel:
        mov ax, 8
        mov bx, 4
        mov si, s_b_nou
        call txt_at
        mov ax, 56
        mov bx, 4
        mov si, s_b_pri
        call txt_at
        mov ax, 168
        mov bx, 4
        mov si, s_b_int
        call txt_at
        mov ax, 264
        mov bx, 4
        mov si, s_b_exp
        call txt_at
        mov ax, 344
        mov bx, 4
        mov si, s_b_sor
        call txt_at
        ret

; estat: mines que falten, cara i temps (nomes es repinta el que canvia)
paint_info:
        mov ax, [gm]
        sub ax, [mn_nflag]
        jns .a
        xor ax, ax
.a:     cmp ax, [mn_fm]
        je .b
        mov [mn_fm], ax
        call draw_mines
.b:     mov ax, [mn_ticks]
        xor dx, dx
        mov bx, 20
        div bx
        cmp ax, 999
        jbe .c
        mov ax, 999
.c:     cmp ax, [mn_ft]
        je .d
        mov [mn_ft], ax
        call draw_time
.d:     mov ax, [mn_gst]
        cmp ax, 2
        jb .f
        jmp .e
.f:     xor ax, ax                      ; 0 i 1 -> cara normal
.e:     cmp ax, [mn_ff]
        je .g
        mov [mn_ff], ax
        call draw_face
.g:     ret

draw_mines:
        mov ax, 8
        mov bx, 6
        mov cx, 96
        mov dx, 18
        call clear_rect
        mov ax, [mn_fm]
        mov [mn_fv], ax
        mov si, s_mines
        mov di, mn_tm
        call fmt_label
        mov ax, 8
        mov bx, 8
        mov si, mn_tm
        call txt_at
        ret

draw_time:
        mov ax, 544
        mov bx, 6
        mov cx, 632
        mov dx, 18
        call clear_rect
        mov ax, [mn_ft]
        mov [mn_fv], ax
        mov si, s_temps
        mov di, mn_tt
        call fmt_label
        mov ax, 544
        mov bx, 8
        mov si, mn_tt
        call txt_at
        ret

; ---- dibuix de mapes de bits (files de words, bit alt = esquerra)
; SI = files, CX = nombre de files; bm_w amplada, bm_s escala, bm_x/bm_y origen, bm_c color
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

; dibuixa la cara (mn_ff: 0 normal, 2 guanyat, 3 mort)
draw_face:
        mov ax, 196
        mov bx, 4
        mov cx, 236
        mov dx, 20
        call clear_rect
        mov word [bm_s], 2
        mov word [bm_sy], 1
        mov ax, [ox]
        add ax, 204
        mov [bm_x], ax
        mov ax, [oy]
        add ax, 6
        mov [bm_y], ax
        mov word [bm_w], 12
        mov word [bm_c], 1
        mov si, bm_disc
        mov cx, 12
        call draw_bmp
        mov ax, [ox]
        add ax, 206
        mov [bm_x], ax
        mov ax, [oy]
        add ax, 7
        mov [bm_y], ax
        mov word [bm_w], 10
        mov word [bm_c], 6              ; groc
        mov si, bm_inner
        mov cx, 10
        call draw_bmp
        mov ax, [ox]
        add ax, 204
        mov [bm_x], ax
        mov ax, [oy]
        add ax, 6
        mov [bm_y], ax
        mov word [bm_w], 12
        mov word [bm_c], 1
        mov si, bm_fn
        mov ax, [mn_ff]
        cmp ax, 2
        jne .n2
        mov si, bm_fs
        jmp .go
.n2:    cmp ax, 3
        jne .go
        mov si, bm_fd
.go:    mov cx, 12
        call draw_bmp
        ret


bm_bomb:
        dw 0b0001000
        dw 0b0101010
        dw 0b0011100
        dw 0b1111111
        dw 0b0011100
        dw 0b0101010
        dw 0b0001000
bm_flag:
        dw 0b0011100
        dw 0b0011110
        dw 0b0011100
        dw 0b0010000
        dw 0b0010000
        dw 0b0111000
        dw 0b1111100
bm_disc:
        dw 0b001111111100
        dw 0b011111111110
        dw 0b111111111111
        dw 0b111111111111
        dw 0b111111111111
        dw 0b111111111111
        dw 0b111111111111
        dw 0b111111111111
        dw 0b111111111111
        dw 0b111111111111
        dw 0b011111111110
        dw 0b001111111100
bm_inner:
        dw 0b0011111100
        dw 0b0111111110
        dw 0b1111111111
        dw 0b1111111111
        dw 0b1111111111
        dw 0b1111111111
        dw 0b1111111111
        dw 0b1111111111
        dw 0b0111111110
        dw 0b0011111100
bm_fn:
        dw 0b000000000000
        dw 0b000000000000
        dw 0b000000000000
        dw 0b000100001000
        dw 0b000100001000
        dw 0b000000000000
        dw 0b000000000000
        dw 0b010000000010
        dw 0b001111111100
        dw 0b000000000000
        dw 0b000000000000
        dw 0b000000000000
bm_fw:
        dw 0b000000000000
        dw 0b000000000000
        dw 0b000000000000
        dw 0b000100001000
        dw 0b000100001000
        dw 0b000000000000
        dw 0b000000000000
        dw 0b000011110000
        dw 0b000100001000
        dw 0b000011110000
        dw 0b000000000000
        dw 0b000000000000
bm_fd:
        dw 0b000000000000
        dw 0b000000000000
        dw 0b001010010100
        dw 0b000100001000
        dw 0b001010010100
        dw 0b000000000000
        dw 0b000000000000
        dw 0b000000000000
        dw 0b000111111000
        dw 0b001000000100
        dw 0b000000000000
        dw 0b000000000000
bm_fs:
        dw 0b000000000000
        dw 0b000000000000
        dw 0b000000000000
        dw 0b011111111110
        dw 0b011011110110
        dw 0b000000000000
        dw 0b000000000000
        dw 0b010000000010
        dw 0b001111111100
        dw 0b000000000000
        dw 0b000000000000
        dw 0b000000000000

; fmt_label: SI = etiqueta, DI = destí, mn_fv = valor (3 xifres) -> DI al final
fmt_label:
.c:     mov al, [si]
        or al, al
        jz .e
        mov [di], al
        inc si
        inc di
        jmp .c
.e:     call put3
        mov byte [di], 0
        ret

; put3: escriu mn_fv (0..999) com 3 xifres a [DI] i avança DI 3 posicions
put3:   mov ax, [mn_fv]
        mov bx, 10
        mov cx, 3
        add di, 2
.l:     xor dx, dx
        div bx
        add dl, '0'
        mov [di], dl
        dec di
        loop .l
        add di, 4
        ret

; clear_rect: AX,BX,CX,DX = rectangle relatiu, omple de blanc
clear_rect:
        add ax, [ox]
        add bx, [oy]
        add cx, [ox]
        add dx, [oy]
        mov [fr_x1], ax
        mov [fr_y1], bx
        mov [fr_x2], cx
        mov [fr_y2], dx
        mov word [fr_col], 0
        call fill_rect
        ret

; fill_rect: fr_x1..fr_y2 (absolut), fr_col (0 blanc, 1 negre), farciment solid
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
        call rect2
        ret

; txt_at: AX,BX = posicio relativa, SI = text zero-terminat (negre)
txt_at:
        add ax, [ox]
        add bx, [oy]
        mov [tx_x], ax
        mov [tx_y], bx
        mov [tx_s], si
        mov word [intin], 1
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
        call gtext
        ret

; draw_cell: AX = casella -> dibuixa-la segons mn_st, mn_mine i mn_cnt
draw_cell:
        mov [mn_ci], ax
        xor dx, dx
        mov bx, [gw]
        div bx                          ; AX = fila, DX = columna
        mov [mn_cr], ax
        mov [mn_cc], dx
        mov ax, [mn_cc]
        mov bx, CELL
        mul bx
        add ax, BX0
        add ax, [ox]
        mov [dcx1], ax
        add ax, CELL-1
        mov [dcx2], ax
        mov ax, [mn_cr]
        mov bx, CELLH
        mul bx
        add ax, BY0
        add ax, [oy]
        mov [dcy1], ax
        add ax, CELLH
        mov [dcy2], ax
        ; marc negre de la casella
        mov word [fr_col], 1
        mov ax, [dcx1]
        mov [fr_x1], ax
        mov ax, [dcy1]
        mov [fr_y1], ax
        mov ax, [dcx2]
        mov [fr_x2], ax
        mov ax, [dcy2]
        mov [fr_y2], ax
        call fill_rect
        ; interior
        mov bx, [mn_ci]
        mov al, [mn_st+bx]
        cmp al, 1
        je .rev
        mov word [intin], 1             ; tapada: interior cian (les descobertes son blanques)
        VDI 23,0,1
        mov word [intin], 5
        VDI 25,0,1
        mov ax, [dcx1]
        inc ax
        mov bx, [dcy1]
        inc bx
        mov cx, [dcx2]
        dec cx
        mov dx, [dcy2]
        dec dx
        call rect2
        jmp .txt
.rev:   mov word [fr_col], 0            ; descoberta: blanc
        mov bx, [mn_ci]
        cmp bx, [mn_boom]
        jne .nb
        mov word [fr_col], 2            ; la mina que ha explotat: vermella
.nb:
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
.txt:   mov word [intin], 1
        VDI 22,0,1
        mov byte [mn_ch], 0
        mov bx, [mn_ci]
        mov al, [mn_st+bx]
        cmp al, 2
        jne .r1
        jmp .flag
.r1:    cmp al, 1
        jne .nt
        cmp byte [mn_mine+bx], 1
        jne .num
        jmp .bomb
.bomb:  mov si, bm_bomb
        mov word [bm_c], 1
        jmp .pic
.flag:  mov si, bm_flag
        mov word [bm_c], 2
.pic:   mov word [bm_w], 7
        mov word [bm_s], 2
        mov ax, [dcx1]
        inc ax
        mov [bm_x], ax
        mov ax, [dcy1]
        inc ax
        mov [bm_y], ax
        mov word [bm_sy], 1
        mov cx, 7
        call draw_bmp
        ret
.num:   mov al, [mn_cnt+bx]
        or al, al
        jz .nt
        add al, '0'
        mov [mn_ch], al
.emit:  mov al, [mn_ch]
        call pick_col
        mov ax, [dcx1]
        add ax, 4
        mov bx, [dcy1]
        inc bx
        mov cx, 1
        mov si, mn_ch
        call gtext
.nt:    ret

; repinta les caselles marcades com a canviades
paint_dirty:
        mov word [mn_i], 0
.l:     mov bx, [mn_i]
        cmp bx, [gn]
        jae .d
        cmp byte [mn_dirty+bx], 0
        je .n
        mov ax, bx
        call draw_cell
        mov bx, [mn_i]
        mov byte [mn_dirty+bx], 0
.n:     inc word [mn_i]
        jmp .l
.d:     ret

hide_m:                                 ; graf_mouse(M_OFF): GEM guarda i restaura el fons del punter
        mov word [int_in], 256
        AES 78,1,1,0,0
        ret
show_m:                                 ; graf_mouse(M_ON)
        mov word [int_in], 257
        AES 78,1,1,0,0
        ret

; =====================================================================
;  SORTIDA
; =====================================================================
sortir:
        mov word [int_in], 0
        mov word [addr_in], menu_tree
        mov [addr_in+2], ds
        AES 30,1,1,1,0                  ; menu_bar(off)
        call posa_wh
        AES 102,1,1,0,0                 ; wind_close
        call posa_wh
        AES 103,1,1,0,0                 ; wind_delete
vdi_fi: VDI 101,0,0                     ; v_clsvwk
aes_fi: AES 19,0,1,0,0                  ; appl_exit
dos_fi: mov ax, 4C00h
        int 21h

; missatge d'error d'arrencada (AX = adreca del text, ASCIIZ "[tipus][text][boto]")
alerta: mov word [int_in], 1
        mov [addr_in], ax
        mov [addr_in+2], ds
        AES 52,1,1,1,0                  ; form_alert
        ret
msg_vdi: db "[1][No es pot obrir l'estacio de treball VDI.][Sortir]",0
msg_win: db "[1][No es pot crear la finestra de GEM.][Sortir]",0
msg_quit: db "[2][Vols sortir del Buscamines?][Sortir|Continuar]",0

; confirmacio de sortida: Sortir (1) o Continuar (2)
ask_quit:
        mov word [int_in], 2
        mov word [addr_in], msg_quit
        mov [addr_in+2], ds
        AES 52,1,1,1,0                  ; form_alert
        cmp word [int_out], 1
        je sortir
        ret

; coordenades en caracters (com el SOLITARI); fes_menu les passa a pixels
; ob_type: G_BOX 20, G_IBOX 25, G_STRING 28, G_TITLE 32; LASTOB 20h
menu_tree:
        dw -1, 1, 7, 25, 0, 0, 0, 0, 0, 0, 80, 25
        dw 7, 2, 2, 20, 0, 0, 1100h, 0, 0, 0, 80, 0201h
        dw 1, 3, 6, 25, 0, 0, 0, 0, 2, 0, 34, 0301h
        dw 4, -1, -1, 32, 0, 0, t_desk, 0, 0, 0, 10, 0301h
        dw 5, -1, -1, 32, 0, 0, t_partida, 0, 10, 0, 9, 0301h
        dw 6, -1, -1, 32, 0, 0, t_nivell, 0, 19, 0, 8, 0301h
        dw 2, -1, -1, 32, 0, 0, t_ajuda, 0, 27, 0, 7, 0301h
        dw 0, 8, 24, 25, 0, 0, 0, 0, 0, 0301h, 80, 19
        dw 17, 9, 16, 20, 0, 0, 1100h, 0FFh, 2, 0, 22, 8
        dw 10, -1, -1, 28, 0, 0, t_quant, 0, 0, 0, 22, 1
        dw 11, -1, -1, 28, 0, 8, m_sep22, 0, 0, 1, 22, 1
        dw 12, -1, -1, 28, 0, 0, m_acc1, 0, 0, 2, 22, 1
        dw 13, -1, -1, 28, 0, 0, m_acc2, 0, 0, 3, 22, 1
        dw 14, -1, -1, 28, 0, 0, m_acc3, 0, 0, 4, 22, 1
        dw 15, -1, -1, 28, 0, 0, m_acc4, 0, 0, 5, 22, 1
        dw 16, -1, -1, 28, 0, 0, m_acc5, 0, 0, 6, 22, 1
        dw 8, -1, -1, 28, 0, 0, m_acc6, 0, 0, 7, 22, 1
        dw 20, 18, 19, 20, 0, 0, 1100h, 0FFh, 12, 0, 16, 2
        dw 19, -1, -1, 28, 0, 0, t_nova, 0, 0, 0, 16, 1
        dw 17, -1, -1, 28, 0, 0, t_sortir, 0, 0, 1, 16, 1
        dw 24, 21, 23, 20, 0, 0, 1100h, 0FFh, 21, 0, 16, 3
        dw 22, -1, -1, 28, 0, 0, t_princ, 0, 0, 0, 16, 1
        dw 23, -1, -1, 28, 0, 0, t_inter, 0, 0, 1, 16, 1
        dw 20, -1, -1, 28, 0, 0, t_exp, 0, 0, 2, 16, 1
        dw 7, 25, 25, 20, 0, 0, 1100h, 0FFh, 29, 0, 22, 1
        dw 24, -1, -1, 28, 32, 0, t_quant, 0, 0, 0, 22, 1

t_desk:    db " Mines ",0
           times 40 db 0          ; marge: GEM hi pot escriure el nom del programa
t_quant:   db "  Quant a Mines...    ",0
m_sep22:   db "----------------------",0
m_acc1:    db "  Desk Accessory      ",0
m_acc2:    db "  Desk Accessory      ",0
m_acc3:    db "  Desk Accessory      ",0
m_acc4:    db "  Desk Accessory      ",0
m_acc5:    db "  Desk Accessory      ",0
m_acc6:    db "  Desk Accessory      ",0
al_quant:  db "[1][MINES per a GEM| |Buscamines per a|l'Amstrad PC1512][D'acord]",0

; segments dels textos i conversio a pixels de cada objecte (rsrc_obfix)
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
        AES 114,1,1,1,0                 ; rsrc_obfix
        pop bx
        pop si
        add si, 24
        inc bx
        cmp bx, 26
        jb .l
        ret

t_partida: db " Partida ",0
t_ajuda:   db " Ajuda ",0
t_nivell:  db " Nivell ",0
t_nova:    db "  Nova        N ",0
t_sortir:  db "  Sortir      Q ",0
t_princ:   db "  Principiant 1 ",0
t_inter:   db "  Intermedi   2 ",0
t_exp:     db "  Expert      3 ",0

; element triat al menu: msgbuf[3] = titol, msgbuf[4] = element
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
        cmp ax, 25
        je .quant
        cmp ax, 18
        je .nova
        cmp ax, 19
        je .sort
        cmp ax, 21
        je .p1
        cmp ax, 22
        je .p2
        cmp ax, 23
        je .p3
        ret
.quant: mov ax, al_quant
        jmp alerta
.nova:  mov al, 'N'
        jmp do_key
.sort:  jmp ask_quit
.p1:    mov al, '1'
        jmp do_key
.p2:    mov al, '2'
        jmp do_key
.p3:    mov al, '3'
        jmp do_key

; color dels digits 1..8 (indexs de GEM)
numcol:  db 4,3,2,7,5,1,2,1

; vst_color segons AL: F vermell, * negre, 1..8 segons numcol
pick_col:
        mov bl, 1
        cmp al, 'F'
        jne .c1
        mov bl, 2
        jmp .set
.c1:    cmp al, '*'
        je .set
        sub al, '1'
        cmp al, 7
        ja .set
        xor ah, ah
        mov si, ax
        mov bl, [numcol+si]
.set:   xor bh, bh
        mov [intin], bx
        VDI 22,0,1
        ret

posa_wh:
        mov ax, [whandle]
        mov [int_in], ax
        ret

; =====================================================================
;  CRIDES GEM (com a LLAMADAS)
; =====================================================================
init_punters:                           ; segments dels punters de GEM = DS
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
        cmp byte [contrl], 8            ; v_gtext: el text el posa qui crida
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
        mov cx, 200                     ; AES: ES:BX -> bloc de parametres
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
        mov cx, 473h                    ; VDI: DS:DX -> bloc de parametres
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

; rect2: rectangle AX,BX (inici) CX,DX (final) -> vr_recfl
rect2:
        mov [ptsin], ax
        mov [ptsin+2], bx
        mov [ptsin+4], cx
        mov [ptsin+6], dx
        VDI 114,2,0,2
        ret

; gtext: AX = x, BX = y, CX = n, SI = text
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
        call crida_vdi
        ret

; =====================================================================
;  TEXTOS (catala)
; =====================================================================
titol:    db ' Buscamines ', 0
s_b_nou:  db '[Nou]', 0
s_b_pri:  db '[Principiant]', 0
s_b_int:  db '[Intermedi]', 0
s_b_exp:  db '[Expert]', 0
s_b_sor:  db '[Sortir]', 0
s_mines:  db 'Mines: ', 0
s_temps:  db 'Temps: ', 0
s_face0:  db '(:)', 0
s_face2:  db '(B)', 0
s_face3:  db '(X)', 0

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
mn_lev:   resw 1
gw:       resw 1
gh:       resw 1
gm:       resw 1
gn:       resw 1

mn_mine:  resb MAXC                     ; 1 = mina
mn_cnt:   resb MAXC                     ; mines veines
mn_st:    resb MAXC                     ; 0 tapada, 1 descoberta, 2 marcada
mn_dirty: resb MAXC                     ; 1 = cal repintar
mn_q:     resw MAXC                     ; cua per a la descoberta en amplada
nbuf:     resw 8
nb_n:     resw 1
nb_r:     resw 1
nb_c:     resw 1
nb_dr:    resw 1
nb_dc:    resw 1
nb_rr:    resw 1
nb_cc:    resw 1
mn_i:     resw 1
mn_k:     resw 1
mn_c:     resw 1
mn_ci:    resw 1
mn_cr:    resw 1
mn_cc:    resw 1
mn_sr:    resw 1
mn_sc:    resw 1
mn_pl:    resw 1
mn_tr:    resw 1
mn_tc:    resw 1
mn_qh:    resw 1
mn_qt:    resw 1
mn_nflag: resw 1
mn_nrev:  resw 1
mn_gst:   resw 1
mn_boom:  resw 1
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
mn_endf:  resb 1
mn_am:    resb 64
mn_ticks: resw 1
mn_pend:  resw 1
mn_prevb: resw 1
mn_btn:   resw 1
mn_mx:    resw 1
mn_my:    resw 1
mn_rx:    resw 1
mn_ry:    resw 1
mn_new:   resw 1
mn_fm:    resw 1
mn_ft:    resw 1
mn_ff:    resw 1
mn_fv:    resw 1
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
mn_ch:    resb 2
mn_tm:    resb 16
mn_tt:    resb 16

fi_bss:
