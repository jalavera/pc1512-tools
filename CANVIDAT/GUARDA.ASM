org 100h

jmp inicio

fecha       dw 0
hora        dw 0
datos       dw 0, 0
nombre      db '@', 0

msg_ok      db 'Fecha y hora guardadas en @ (oculto).', 13, 10, '$'
msg_create  db 'Error: no se puede crear @.', 13, 10, '$'
msg_write   db 'Error: no se han podido escribir los 4 bytes.', 13, 10, '$'
msg_close   db 'Error: no se ha podido cerrar @.', 13, 10, '$'

inicio:
    push cs
    pop ds

    ; Obtener y empaquetar la fecha DOS.
    mov ah, 2Ah
    int 21h
    sub cx, 1980
    shl cx, 9
    xor ax, ax
    mov al, dh
    shl ax, 5
    or cx, ax
    xor ax, ax
    mov al, dl
    or cx, ax
    mov [fecha], cx

    ; Obtener y empaquetar la hora DOS.
    mov ah, 2Ch
    int 21h
    xor ax, ax
    mov al, ch
    shl ax, 11
    mov bx, ax
    xor ax, ax
    mov al, cl
    shl ax, 5
    or bx, ax
    xor ax, ax
    mov al, dh
    shr al, 1
    or bx, ax
    mov [hora], bx

    ; Crear (o reemplazar) @ con atributo oculto.
    mov ah, 3Ch
    mov cx, 2
    mov dx, nombre
    int 21h
    jc error_crear
    mov bx, ax

    ; Escribir exactamente cuatro bytes.
    mov ah, 40h
    mov cx, 4
    mov dx, fecha
    int 21h
    jc error_escribir
    cmp ax, 4
    jne error_escribir

    mov ah, 3Eh
    int 21h
    jc error_cerrar

    mov dx, msg_ok
    jmp salir

error_escribir:
    ; Cerrar el descriptor incluso si la escritura ha fallado.
    mov ah, 3Eh
    int 21h
    ; Eliminar el archivo incompleto.
    mov ah, 41h
    mov dx, nombre
    int 21h
    mov dx, msg_write
    jmp salir

error_cerrar:
    ; No dejar un archivo que no se ha podido cerrar correctamente.
    mov ah, 41h
    mov dx, nombre
    int 21h
    mov dx, msg_close
    jmp salir

error_crear:
    mov dx, msg_create

salir:
    mov ah, 09h
    int 21h
    mov ax, 4C00h
    int 21h
