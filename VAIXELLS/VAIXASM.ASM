; VAIXASM.ASM - Hundir la flota per a PC/XT (8086), versio 0.4
; (versio en assemblador de VAIXELLS, independent del codi en Turbo Pascal)
; Es assembla amb NASM:  nasm -f bin VAIXASM.ASM -o VAIXASM.COM
; Text 80x25 amb escriptura directa a la memoria de video (B800h).
; Pagina de codis 437/850: nomes es fan servir caracters comuns a totes dues.

        cpu 8086
        org 100h

        BASE equ 1800h              ; les variables viuen fora del fitxer .COM

start:  cld
        mov ax,3                    ; mode text 80x25
        int 10h
        mov ah,2                    ; cursor fora de pantalla
        xor bx,bx
        mov dx,1900h
        int 10h
        mov ax,0B800h
        mov es,ax
        xor ah,ah                   ; llavor de l'atzar = rellotge
        int 1Ah
        mov [seed],dx

again:  call menu
        call prep
        call mtau
.t:     call tj                     ; torn del jugador
        cmp byte [FI],0
        jne .e
        cmp byte [oTE],0
        je .c
        cmp byte [TOC],0
        jne .t
.c:     call tor                    ; torn de l'ordinador
        cmp byte [FI],0
        jne .e
        cmp byte [oTE],0
        je .t
        cmp byte [TOC],0
        jne .c
        jmp .t
.e:     call fin
        cmp al,'N'
        jne again
        call cls
        mov ah,2
        xor bx,bx
        xor dx,dx
        int 10h
        int 20h

; ---------------------------------------------------------------- pantalla
; spos: DH=fila, DL=columna (0..) -> DI. Conserva DX, trepitja AX.
spos:   push dx
        mov al,80
        mul dh
        mov dh,0
        add ax,dx
        shl ax,1
        mov di,ax
        pop dx
        ret

gp:     mov [atr],bl                 ; posicio DX i color BL
        jmp spos

putc:   mov ah,[atr]
        stosw
        ret

ps:     lodsb                       ; escriu la cadena zero de SI
        test al,al
        jz .r
        call putc
        jmp ps
.r:     ret

pi:     pop si                      ; cadena en linia: call pi / db '...',0
        call ps
        push si
        ret

pn:     cmp al,10                   ; escriu AL (0..10) en decimal
        jb .d
        sub al,10
        push ax
        mov al,'1'
        call putc
        pop ax
.d:     add al,'0'
        jmp putc

cll:    xor dl,dl                   ; esborra la fila DH
        call spos
        mov cx,80
        mov ax,0720h
        rep stosw
        ret

cls:    xor di,di
        mov cx,2000
        mov ax,0720h
        rep stosw
        ret

; cp: casella (CL=x, CH=y), BH=tauler -> DI
cp:     mov al,cl
        shl al,1
        shl al,1
        add al,4
        test bh,bh
        jz .a
        add al,41
.a:     mov dl,al
        mov dh,ch
        shl dh,1
        inc dh
        jmp spos

; dc: escriu AL amb color BL a la casella CX del tauler BH
dc:     push ax
        call cp
        pop ax
        mov ah,bl
        stosw
        ret

; pm: pinta la marca AL (0..3) a la casella CX del tauler BH
pm:     mov bl,11
        test bh,bh
        jz .a
        mov bl,14
.a:     push bx
        mov bx,simt
        xlat
        pop bx
        jmp dc

; grid: dibuixa la graella a la columna DL amb color BL
grid:   mov [gc],dl
        mov [atr],bl
        xor bp,bp
.row:   mov ax,bp
        mov bx,gtab
        cmp byte [oGR],0
        jne .g
        add bx,16
.g:     mov cl,0
        or ax,ax
        jz .t
        mov cl,3
        cmp al,20
        je .t
        mov cl,1
        test al,1
        jnz .t
        mov cl,2
.t:     mov al,cl
        shl al,1
        shl al,1
        xor ah,ah
        add bx,ax
        mov si,bx
        mov dx,bp
        mov dh,dl
        mov dl,[gc]
        call spos
        xor cx,cx
.col:   mov al,[si+1]
        test cl,3
        jnz .w
        mov al,[si+2]
        test cl,cl
        jnz .m
        mov al,[si]
.m:     cmp cl,32
        jne .w
        mov al,[si+3]
.w:     call putc
        inc cl
        cmp cl,33
        jb .col
        inc bp
        cmp bp,21
        jb .row
        mov byte [atr],14            ; lletres
        mov cl,1
.l:     mov al,cl
        shl al,1
        shl al,1
        add al,[gc]
        sub al,2
        mov dl,al
        mov dh,21
        call spos
        mov al,cl
        add al,'A'-1
        call putc
        inc cl
        cmp cl,9
        jb .l
        mov byte [atr],12            ; numeros
        mov cl,1
.n:     mov dh,cl
        shl dh,1
        dec dh
        mov dl,[gc]
        add dl,33
        call spos
        cmp cl,10
        jae .p
        mov al,' '
        call putc
.p:     mov al,cl
        call pn
        inc cl
        cmp cl,11
        jb .n
        ret

; ---------------------------------------------------------------- teclat
gk:     xor ah,ah
        int 16h
        ret

; tk: espera U,D,L,R (fletxes), 13 (ENTER) o S
tk:     call gk
        test al,al
        jz .x
        cmp al,0E0h
        je .x
        cmp al,13
        je .r
        and al,0DFh
        cmp al,'S'
        jne tk
.r:     ret
.x:     mov al,'U'
        cmp ah,48h
        je .r
        mov al,'D'
        cmp ah,50h
        je .r
        mov al,'L'
        cmp ah,4Bh
        je .r
        mov al,'R'
        cmp ah,4Dh
        je .r
        jmp tk

; mou: mou el cursor (x,y) apuntat per SI segons la tecla AL
mou:    cmp al,'R'
        jne .1
        cmp byte [si],7
        jae .r
        inc byte [si]
.1:     cmp al,'L'
        jne .2
        cmp byte [si],0
        je .r
        dec byte [si]
.2:     cmp al,'D'
        jne .3
        cmp byte [si+1],9
        jae .r
        inc byte [si+1]
.3:     cmp al,'U'
        jne .r
        cmp byte [si+1],0
        je .r
        dec byte [si+1]
.r:     ret

; rnd: DX = atzar en [0,CX)
rnd:    mov ax,[seed]
        mov dx,25173
        mul dx
        add ax,13849
        mov [seed],ax
        mov al,ah
        xor ah,ah
        xor dx,dx
        div cx
        ret

; dly: espera CX tics del rellotge (18,2 per segon)
dly:    push cx
        xor ah,ah
        int 1Ah
        mov bx,dx
        pop cx
.w:     push cx
        xor ah,ah
        int 1Ah
        pop cx
        sub dx,bx
        cmp dx,cx
        jb .w
        ret

beep:   mov ax,0E07h
        int 10h
        ret

; ---------------------------------------------------------------- taulers
; ix: SI = BH*80 + CH*8 + CL
ix:     mov al,ch
        shl al,1
        shl al,1
        shl al,1
        add al,cl
        xor ah,ah
        mov si,ax
        test bh,bh
        jz .r
        add si,80
.r:     ret

; ei: BX = BH*9 + AL - 1  (index dels encerts del vaixell AL del tauler BH)
ei:     dec al
        mov bl,al
        mov al,9
        mul bh
        add al,bl
        xor ah,ah
        mov bx,ax
        ret

; posa: posa el vaixell [pv] de llargada [pl] al tauler [pq] des de [px],[py]
;       en la direccio [psx],[psy]. CF=1 si no hi cap o esta ocupat.
posa:   mov cl,[pl]
        dec cl
        mov al,[psx]
        imul cl
        add al,[px]
        cmp al,8
        jae .f
        mov al,[psy]
        imul cl
        add al,[py]
        cmp al,10
        jae .f
        mov cl,[px]
        mov ch,[py]
        mov bh,[pq]
        call ix
        mov al,[psy]
        cbw
        shl ax,1
        shl ax,1
        shl ax,1
        mov dx,ax
        mov al,[psx]
        cbw
        add dx,ax
        mov bx,si
        mov cl,[pl]
        xor ch,ch
.c:     cmp byte [T+bx],0
        jne .f
        add bx,dx
        loop .c
        mov bx,si
        mov cl,[pl]
        mov al,[pv]
.s:     mov [T+bx],al
        add bx,dx
        loop .s
        clc
        ret
.f:     stc
        ret

; pco: l'ordinador col.loca els seus 9 vaixells a l'atzar
pco:    mov byte [pq],1
        mov byte [pv],1
.s:     mov bl,[pv]
        xor bh,bh
        mov al,[LON+bx-1]
        mov [pl],al
.try:   mov cx,8
        call rnd
        mov [px],dl
        mov cx,10
        call rnd
        mov [py],dl
        mov cx,8
        call rnd
        mov bl,dl
        cmp byte [oDI],0
        jne .d
        and bl,6
.d:     mov bp,8
.a:     xor bh,bh
        mov al,[DXT+bx]
        mov [psx],al
        mov al,[DYT+bx]
        mov [psy],al
        push bx
        call posa
        pop bx
        jnc .ok
        inc bl
        cmp byte [oDI],0
        jne .i
        inc bl
.i:     and bl,7
        dec bp
        jnz .a
        jmp .try
.ok:    inc byte [pv]
        cmp byte [pv],10
        jb .s
        ret

; ---------------------------------------------------------------- menu
menu:   call cls
        mov dx,0316h
        mov bl,14
        call gp
        call pi
        db 'CONFIGURACIO DE LA PARTIDA',0
        mov si,lab
        mov dh,7
.l:     mov dl,11
        mov bl,15
        call gp
        call ps
        add dh,2
        cmp dh,17
        jb .l
        mov dx,1100h+11
        mov bl,7
        call gp
        call pi
        db 'Prem 1, 2, 3, 4 o 5 per canviar una opcio.',0
        mov dx,1300h+11
        call gp
        call pi
        db 'Prem ENTER per continuar.',0
.v:     call vals
        call gk
        cmp al,13
        je .r
        sub al,'1'
        cmp al,5
        jae .v
        xor ah,ah
        mov bx,ax
        cmp bl,2
        je .n
        xor byte [oTE+bx],1
        jmp .v
.n:     inc byte [oNV]
        cmp byte [oNV],4
        jb .v
        mov byte [oNV],1
        jmp .v
.r:     ret

vals:   xor bx,bx
.l:     mov dh,bl
        shl dh,1
        add dh,7
        mov dl,52
        push bx
        mov bl,15
        call gp
        mov cx,14
        mov ax,0F20h
        rep stosw
        call spos
        pop bx
        mov al,[vb+bx]
        add al,[oTE+bx]
        mov cl,al
        xor ch,ch
        mov si,vt
.k:     jcxz .p
.z:     lodsb
        test al,al
        jnz .z
        loop .k
.p:     call ps
        inc bx
        cmp bl,5
        jb .l
        ret

; ---------------------------------------------------------------- col.locacio
; bar: barra inferior en video invers: cadena SI, la llargada i les instruccions
bar:    push si
        mov dx,1800h
        mov bl,70h
        call gp
        mov cx,80
        mov ax,7020h
        rep stosw
        call spos
        pop si
        call ps
        mov al,[pl]
        call pn
        call pi
        db ' amb les TECLES del CURSOR i pitja ',17,0D9h,0
        ret

; tria: el jugador mou el cursor (x,y) apuntat per SI fins a ENTER
tria:   mov cx,[si]
        xor bh,bh
        mov bl,15
        mov al,'*'
        call dc
        call tk
        cmp al,13
        je .d
        push ax
        mov cx,[si]
        mov al,' '
        mov bl,7
        cmp cx,[mx]
        jne .x
        mov al,'*'
        mov bl,13
.x:     call dc
        pop ax
        call mou
        jmp tria
.d:     mov cx,[si]
        mov bl,13
        mov al,'*'
        jmp dc

erase:  xor bh,bh
        mov bl,7
        mov al,' '
        mov cx,[c1]
        call dc
        mov cx,[c2]
        jmp dc

; err: SI = missatge d'error en blinc
err:    push si
        mov dx,170Bh
        mov bl,84h
        call gp
        call pi
        db 'E R R O R: ',0
        pop si
        call ps
        call beep
        mov cx,55
        call dly
        mov dh,23
        jmp cll

; chk: CF=1 si AL (signat) no es 0 ni +/-BL
chk:    test al,al
        jz .ok
        jns .p
        neg al
.p:     cmp al,bl
        je .ok
        stc
        ret
.ok:    clc
        ret

sgn:    test al,al
        jz .r
        mov al,1
        jns .r
        mov al,-1
.r:     ret

ppl:    mov byte [pq],0
        mov byte [pv],1
.s:     mov bl,[pv]
        xor bh,bh
        mov al,[LON+bx-1]
        mov [pl],al
        mov word [c1],0400h
.r:     mov word [mx],0FFFFh
        mov si,m1
        call bar
        mov si,c1
        call tria
        mov ax,[c1]
        mov [c2],ax
        cmp byte [pl],1
        je .v
        inc byte [c2]
        cmp byte [c2],8
        jb .p
        sub byte [c2],2
.p:     mov [mx],ax
        mov si,m2
        call bar
        mov si,c2
        call tria
.v:     mov al,[c2]
        sub al,[c1]
        mov [ddx],al
        mov al,[c2+1]
        sub al,[c1+1]
        mov [ddy],al
        mov bl,[pl]
        dec bl
        mov al,[ddx]
        call chk
        jc .bad
        mov al,[ddy]
        call chk
        jc .bad
        cmp byte [ddx],0
        je .nd
        cmp byte [ddy],0
        je .nd
        cmp byte [oDI],0
        je .bad
.nd:    cmp byte [pl],1
        je .ok
        mov al,[ddx]
        or al,[ddy]
        jz .bad
.ok:    mov al,[ddx]
        call sgn
        mov [psx],al
        mov al,[ddy]
        call sgn
        mov [psy],al
        mov ax,[c1]
        mov [px],ax
        call posa
        jc .ex
        call erase
        mov cx,[px]
        mov dl,[pl]
.dr:    push dx
        mov bh,1
        mov bl,[pv]
        add bl,6
        mov al,'*'
        push cx
        call dc
        pop cx
        pop dx
        add cl,[psx]
        add ch,[psy]
        dec dl
        jnz .dr
        inc byte [pv]
        cmp byte [pv],10
        jb .s
        ret
.bad:   call erase
        mov si,e1
        call err
        jmp .r
.ex:    call erase
        mov si,e2
        call err
        jmp .r

prep:   mov bx,T                    ; posa a zero els taulers i els comptadors
        mov cx,zend-T
        xor al,al
.z:     mov [bx],al
        inc bx
        loop .z
.p:     mov bx,T
        mov cx,160
.y:     mov [bx],al
        inc bx
        loop .y
        call cls
        mov dl,2
        mov bl,6
        call grid
        mov dl,43
        mov bl,2
        call grid
        call ppl
        mov dh,24
        call cll
        mov dx,1804h
        mov bl,70h
        call gp
        call pi
        db 'Estan tots els vaixells correctament situats (S/n)?',0
        call gk
        and al,0DFh
        cmp al,'N'
        jne .o
        xor al,al
        jmp .p
.o:     call pco
        mov word [cur],0403h
        ret

; ---------------------------------------------------------------- joc
noms:   mov dx,1707h
        mov bl,14
        call gp
        call pi
        db 'LA TEVA FLOTA',0
        mov dx,1730h
        mov bl,11
        call gp
        call pi
        db 'FLOTA ENEMIGA',0
        ret

marc:   xor bx,bx
.l:     mov dx,1607h
        test bl,bl
        jz .a
        mov dl,48
.a:     push bx
        mov bl,7
        call gp
        call pi
        db 'Enfonsats: ',0
        pop bx
        mov al,[ENF+bx]
        push bx
        call pn
        call pi
        db ' de 9',0
        pop bx
        inc bx
        cmp bl,2
        jb .l
        ret

mtau:   xor si,si
        xor cx,cx
.c:     mov bh,1
        mov bl,7
        mov al,' '
        call dc
        mov al,[T+si]
        test al,al
        jz .n
        mov bl,al
        add bl,6
        mov al,'*'
        xor bh,bh
        call dc
.n:     inc si
        inc cl
        cmp cl,8
        jb .c
        xor cl,cl
        inc ch
        cmp ch,10
        jb .c
        mov dh,23
        call cll
        mov dh,24
        call cll
        call noms
        call marc
        mov dx,1804h
        mov bl,15
        call gp
        call pi
        db 'El teu torn: fletxes i ENTER per disparar, S per sortir.',0
        ret

; resu: resultat d'un tret a la casella CX del tauler BH:
;       AL = 0 aigua, 1 tocat, 2 enfonsat
resu:   call ix
        mov al,[T+si]
        test al,al
        jz .r
        mov dl,al
        call ei
        mov al,[E+bx]
        inc al
        mov bl,dl
        xor bh,bh
        cmp al,[LON+bx-1]
        mov al,1
        jb .r
        mov al,2
.r:     ret

; disp: aplica el tret a la casella CX del tauler BH
disp:   mov [qq],bh
        mov [dxy],cx
        call ix
        mov byte [TOC],0
        mov byte [M+si],1
        mov al,[T+si]
        test al,al
        jz .p
        mov byte [TOC],1
        mov byte [M+si],2
        mov [did],al
        mov bh,[qq]
        call ei
        inc byte [E+bx]
        mov al,[E+bx]
        mov bl,[did]
        xor bh,bh
        cmp al,[LON+bx-1]
        jb .p
        mov bl,[qq]
        xor bh,bh
        inc byte [ENF+bx]
        cmp byte [ENF+bx],9
        jne .s
        mov byte [FI],1
.s:     mov al,80
        mul byte [qq]
        mov si,ax
        xor cx,cx
.c:     mov al,[T+si]
        cmp al,[did]
        jne .n
        mov byte [M+si],3
        mov bh,[qq]
        mov al,3
        call pm
.n:     inc si
        inc cl
        cmp cl,8
        jb .c
        xor cl,cl
        inc ch
        cmp ch,10
        jb .c
        call marc
.p:     mov cx,[dxy]
        mov bh,[qq]
        call ix
        mov al,[M+si]
        jmp pm

; diu: escriu AIGUA!/TOCAT!/ENFONSAT! (AL=0..2) a la posicio actual
diu:    mov bl,al
        xor bh,bh
        mov dl,[dat+bx]
        mov [atr],dl
        mov si,dms
.s:     test bl,bl
        jz .p
.z:     lodsb
        test al,al
        jnz .z
        dec bl
        jmp .s
.p:     jmp ps

l25:    mov dh,24
        call cll
        mov dx,1804h
        mov bl,12
        jmp gp

cl25:   mov dh,24
        jmp cll

; tj: torn del jugador
tj:     mov byte [TOC],0
.l:     mov cx,[cur]
        mov bh,1
        mov bl,15
        mov al,'+'
        call dc
        call tk
        mov [key],al
        mov cx,[cur]
        mov bh,1
        call ix
        mov al,[M+si]
        call pm
        mov al,[key]
        mov si,cur
        call mou
        mov al,[key]
        cmp al,'S'
        jne .e
        call l25
        call pi
        db 'Vols abandonar la partida (S/N)?',0
        call gk
        and al,0DFh
        cmp al,'S'
        jne .x
        mov byte [SORT],1
        mov byte [FI],1
        ret
.x:     call cl25
        jmp .l
.e:     cmp al,13
        jne .l
        mov cx,[cur]
        mov bh,1
        call ix
        cmp byte [M+si],0
        je .ok
        call l25
        call pi
        db 'Aquesta casella ja te un tret.',0
        mov cx,16
        call dly
        call cl25
        jmp .l
.ok:    call l25
        mov cx,[cur]
        mov bh,1
        call resu
        call diu
        mov cx,[cur]
        mov bh,1
        call disp
        mov cx,16
        call dly
        jmp cl25

; ---------------------------------------------------------------- ordinador
; tc: ZF=1 si la casella CX (signada) del tauler 0 es un tocat
tc:     cmp cl,8
        jae .no
        cmp ch,10
        jae .no
        mov al,ch
        shl al,1
        shl al,1
        shl al,1
        add al,cl
        xor ah,ah
        mov di,ax
        cmp byte [M+di],2
        ret
.no:    or al,1
        ret

; pveins: nivell normal, pesa les caselles veines dels tocats
pveins: xor si,si
        xor bx,bx
.c:     cmp byte [M+si],0
        jne .nx
        mov ax,si
        mov cl,al
        and cl,7
        shr al,1
        shr al,1
        shr al,1
        mov ch,al
        mov [cxy],cx
        xor bp,bp
.d:     test bp,1
        jz .go
        cmp byte [oDI],0
        je .nd
.go:    mov cx,[cxy]
        add cl,[DXT+bp]
        add ch,[DYT+bp]
        call tc
        jnz .nd
        inc word [PES+bx]
        add cl,[DXT+bp]
        add ch,[DYT+bp]
        call tc
        jnz .nd
        add word [PES+bx],20
.nd:    inc bp
        cmp bp,8
        jb .d
.nx:    inc si
        inc bx
        inc bx
        cmp si,80
        jb .c
        ret

; ppos: nivell dificil, compta de quantes maneres hi pot haver cada vaixell
ppos:   mov byte [bv],0
.v:     mov bl,[bv]
        xor bh,bh
        mov al,[E+bx]
        cmp al,[LON+bx]
        jae .nv
        mov al,[LON+bx]
        mov [bl_],al
        xor si,si
.c:     mov ax,si
        mov cl,al
        and cl,7
        shr al,1
        shr al,1
        shr al,1
        mov ch,al
        mov [cxy],cx
        mov byte [bd],0
.d:     mov bl,[bd]
        xor bh,bh
        test bl,bl
        jz .o1
        cmp byte [bl_],1
        je .nd
.o1:    cmp bl,2
        jb .o2
        cmp byte [oDI],0
        je .nd
.o2:    mov bl,[DIRS+bx]
        mov al,[DXT+bx]
        mov [ddx],al
        mov al,[DYT+bx]
        mov [ddy],al
        mov cl,[bl_]
        dec cl
        mov al,[ddx]
        imul cl
        add al,[cxy]
        cmp al,8
        jae .nd
        mov al,[ddy]
        imul cl
        add al,[cxy+1]
        cmp al,10
        jae .nd
        mov al,[ddy]
        cbw
        shl ax,1
        shl ax,1
        shl ax,1
        mov dx,ax
        mov al,[ddx]
        cbw
        add dx,ax
        mov [stp],dx
        mov bx,si
        mov cl,[bl_]
        xor ch,ch
        xor di,di
.k:     mov al,[M+bx]
        cmp al,2
        jne .a
        inc di
.a:     and al,1
        jnz .nd
        add bx,dx
        loop .k
        mov ax,1
        test di,di
        jz .w
        mov ax,di
        mov cx,40
        mul cx
        sub ax,20
.w:     mov [wt],ax
        mov bx,si
        mov cl,[bl_]
        xor ch,ch
        mov dx,[stp]
.p:     cmp byte [M+bx],0
        jne .q
        mov di,bx
        shl di,1
        mov ax,[wt]
        add [PES+di],ax
.q:     add bx,dx
        loop .p
.nd:    inc byte [bd]
        cmp byte [bd],4
        jb .d
        inc si
        cmp si,80
        jb .c
.nv:    inc byte [bv]
        cmp byte [bv],9
        jb .v
        ret

; triat: l'ordinador tria casella -> CX
triat:  mov bx,PES
        mov cx,160
        xor al,al
.z:     mov [bx],al
        inc bx
        loop .z
        cmp byte [oNV],2
        jne .n2
        call pveins
.n2:    cmp byte [oNV],3
        jne .s
        call ppos
.s:     mov word [mil],-1
        mov word [igu],0
        xor si,si
        xor bx,bx
.l:     cmp byte [M+si],0
        jne .nx
        mov ax,[PES+bx]
        cmp ax,[mil]
        jl .nx
        je .eq
        mov [mil],ax
        mov word [igu],0
.eq:    inc word [igu]
        push si
        push bx
        mov cx,[igu]
        call rnd
        pop bx
        pop si
        test dx,dx
        jnz .nx
        mov [tsel],si
.nx:    inc si
        inc bx
        inc bx
        cmp si,80
        jb .l
        mov ax,[tsel]
        mov cl,al
        and cl,7
        shr al,1
        shr al,1
        shr al,1
        mov ch,al
        ret

; tor: torn de l'ordinador
tor:    mov byte [TOC],0
        call triat
        mov [txy],cx
        xor bh,bh
        call resu
        mov [cor],al
        call l25
        mov byte [atr],15
        call pi
        db "L'ordinador dispara a ",0
        call coord
        cmp byte [oAU],0
        je .m
        call pi
        db ': ',0
        mov al,[cor]
        call diu
        mov cx,27
        call dly
        jmp .f
.m:     call pi
        db '  (A)igua, (T)ocat o (E)nfonsat? ',0
.k:     call gk
        and al,0DFh
        mov dl,0
        cmp al,'A'
        je .g
        mov dl,1
        cmp al,'T'
        je .g
        mov dl,2
        cmp al,'E'
        jne .k
.g:     cmp dl,[cor]
        je .ok
        mov dx,1704h
        mov bl,12
        call gp
        call pi
        db 'Segur? Mira be la casella ',0
        call coord
        call beep
        jmp .k
.ok:    mov dh,23
        call cll
        call noms
.f:     mov cx,[txy]
        xor bh,bh
        call disp
        jmp cl25

coord:  mov cx,[txy]                ; escriu la casella [txy] (p. ex. B7)
        mov al,cl
        add al,'A'
        call putc
        mov al,ch
        inc al
        jmp pn

; ---------------------------------------------------------------- final
fin:    xor si,si
        xor cx,cx
.c:     mov al,[T+80+si]
        test al,al
        jz .n
        cmp byte [M+80+si],0
        jne .n
        mov bh,1
        mov bl,13
        mov al,'*'
        call dc
.n:     inc si
        inc cl
        cmp cl,8
        jb .c
        xor cl,cl
        inc ch
        cmp ch,10
        jb .c
        mov dh,23
        call cll
        mov dh,24
        call cll
        mov dx,1704h
        mov bl,14
        call gp
        cmp byte [SORT],0
        je .a
        call pi
        db 'Has abandonat la partida.',0
        jmp .q
.a:     cmp byte [ENF+1],9
        jne .l
        call pi
        db 'HAS GUANYAT! Has enfonsat tota la flota enemiga.',0
        jmp .q
.l:     call pi
        db "HAS PERDUT! L'ordinador ha enfonsat tota la teva flota.",0
.q:     mov dx,1804h
        mov bl,7
        call gp
        call pi
        db 'Vols jugar una altra partida (S/N)?',0
.k:     call gk
        and al,0DFh
        cmp al,'N'
        je .r
        cmp al,'S'
        jne .k
.r:     ret

; ---------------------------------------------------------------- dades
oTE     db 0                        ; torn extra
oDI     db 1                        ; diagonals
oNV     db 2                        ; nivell 1..3
oAU     db 0                        ; respostes automatiques
oGR     db 1                        ; graella de linies

LON     db 5,4,3,3,2,2,1,1,1
DXT     db 0,1,1,1,0,-1,-1,-1
DYT     db -1,-1,0,1,1,1,0,-1
DIRS    db 2,4,3,1
simt    db ' .X#'
dat     db 11,14,12
dms     db 'AIGUA!',0,'TOCAT!',0,'ENFONSAT!',0
vb      db 0,2,3,7,9
lab     db '1 - Torn extra quan es toca un vaixell:',0
        db '2 - Permetre vaixells en diagonal:',0
        db "3 - Nivell de l'ordinador:",0
        db "4 - Respostes als trets de l'ordinador:",0
        db '5 - Tipus de graella:',0
vt      db 'NO',0,'SI',0,'NO',0,'SI',0
        db 'FACIL',0,'NORMAL',0,'DIFICIL',0
        db 'LES DONO JO',0,'AUTOMATIQUES',0
        db 'ASCII (+ - |)',0,'LINIES',0
gtab    db 0DAh,0C4h,0C2h,0BFh
        db 0B3h,' ',0B3h,0B3h
        db 0C3h,0C4h,0C5h,0B4h
        db 0C0h,0C4h,0C1h,0D9h
        db '+-++'
        db '| ||'
        db '+-++'
        db '+-++'
m1      db '   Col.loca un EXTREM del vaixell de ',0
m2      db "  Marca l'ALTRE EXTREM del vaixell de ",0
e1      db 'LONGITUD INCORRECTA!',0
e2      db 'Posici',0A2h,' JA EXISTENT!',0

%if ($-$$) > (BASE-100h)
%error "El codi es massa llarg"
%endif

; variables sense inicialitzar (no ocupen lloc al fitxer)
        absolute BASE
T       resb 160
M       resb 160
E       resb 18
ENF     resb 2
FI      resb 1
SORT    resb 1
TOC     resb 1
zend:
PES     resw 80
seed    resw 1
atr     resb 1
gc      resb 1
pq      resb 1
pv      resb 1
pl      resb 1
px      resb 1
py      resb 1
psx     resb 1
psy     resb 1
c1      resw 1
c2      resw 1
mx      resw 1
ddx     resb 1
ddy     resb 1
cur     resw 1
key     resb 1
qq      resb 1
dxy     resw 1
did     resb 1
txy     resw 1
cor     resb 1
mil     resw 1
igu     resw 1
tsel    resw 1
cxy     resw 1
bv      resb 1
bl_     resb 1
bd      resb 1
stp     resw 1
wt      resw 1
