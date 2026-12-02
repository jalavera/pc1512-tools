org 100h

jmp inicio

datos       dw 0, 0
fecha       dw 0
hora        dw 0
any         dw 0
mes         db 0
dia         db 0
hores       db 0
minuts      db 0
segons      db 0
nombre      db '@', 0

msg_ok      db 'Fecha y hora restauradas. Archivo @ eliminado.', 13, 10, '$'
msg_open    db 'Error: no se puede abrir @.', 13, 10, '$'
msg_read    db 'Error: @ no contiene los 4 bytes esperados.', 13, 10, '$'
msg_close   db 'Error: no se ha podido cerrar @.', 13, 10, '$'
msg_format  db 'Error: los datos de @ no son validos.', 13, 10, '$'
msg_date    db 'Error: DOS no acepta la fecha guardada.', 13, 10, '$'
msg_time    db 'Error: DOS no acepta la hora guardada.', 13, 10, '$'
msg_delete  db 'Error: fecha y hora restauradas, pero no se pudo borrar @.', 13, 10, '$'

inicio:
    push cs
    pop ds

    ; Abrir @ aunque tenga el atributo oculto.
    mov ax, 3D00h
    mov dx, nombre
    int 21h
    jc error_abrir
    mov bx, ax

    ; Leer exactamente cuatro bytes.
    mov ah, 3Fh
    mov cx, 4
    mov dx, datos
    int 21h
    jc error_lectura
    cmp ax, 4
    jne error_lectura

    ; Cerrar siempre antes de validar/restaurar o borrar.
    mov ah, 3Eh
    int 21h
    jc error_cerrar

    mov ax, [datos]
    mov [fecha], ax
    mov ax, [datos+2]
    mov [hora], ax

    ; Desempaquetar y validar fecha: bits YYYYYYY MMMMM DDDDD.
    mov bx, [fecha]
    mov ax, bx
    and ax, 001Fh
    cmp ax, 1
    jb error_formato
    cmp ax, 31
    ja error_formato
    mov [dia], al

    mov ax, bx
    shr ax, 5
    and ax, 000Fh
    cmp ax, 1
    jb error_formato
    cmp ax, 12
    ja error_formato
    mov [mes], al

    mov ax, bx
    shr ax, 9
    add ax, 1980
    cmp ax, 2107
    ja error_formato
    mov [any], ax

    ; Desempaquetar y validar hora: HHHHH MMMMMM SSSSS (segundos/2).
    mov bx, [hora]
    mov ax, bx
    and ax, 001Fh
    cmp ax, 29
    ja error_formato
    shl ax, 1
    mov [segons], al

    mov ax, bx
    shr ax, 5
    and ax, 003Fh
    cmp ax, 59
    ja error_formato
    mov [minuts], al

    mov ax, bx
    shr ax, 11
    cmp ax, 23
    ja error_formato
    mov [hores], al

    ; Establecer fecha.
    mov cx, [any]
    mov dh, [mes]
    mov dl, [dia]
    mov ah, 2Bh
    int 21h
    cmp al, 0FFh
    je error_fecha

    ; Establecer hora; las centesimas se ponen a cero.
    mov ch, [hores]
    mov cl, [minuts]
    mov dh, [segons]
    xor dl, dl
    mov ah, 2Dh
    int 21h
    cmp al, 0FFh
    je error_hora

    ; Borrar @ solo despues de restaurar correctamente fecha y hora.
    mov ah, 41h
    mov dx, nombre
    int 21h
    jc error_borrar

    mov dx, msg_ok
    jmp salir

error_lectura:
    ; Cerrar el descriptor aunque la lectura falle o sea incompleta.
    mov ah, 3Eh
    int 21h
    mov dx, msg_read
    jmp salir

error_abrir:
    mov dx, msg_open
    jmp salir

error_cerrar:
    mov dx, msg_close
    jmp salir

error_formato:
    mov dx, msg_format
    jmp salir

error_fecha:
    mov dx, msg_date
    jmp salir

error_hora:
    mov dx, msg_time
    jmp salir

error_borrar:
    mov dx, msg_delete

salir:
    mov ah, 09h
    int 21h
    mov ax, 4C00h
    int 21h
