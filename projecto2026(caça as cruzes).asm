; **********************************************************************
; Teclas:  1 = cima    9 = baixo    4 = esquerda    6 = direita
; Ecra: 32 x 32 pixeis (linhas 0..31 de cima para baixo)
; **********************************************************************
PIN         EQU 0E000H      ; periferico de entrada (colunas do teclado)
POUT        EQU 0C000H      ; periferico de saida (linhas do teclado)

; display de 2 algarismos (mesmo endereco do pacman.asm)
; teclas: A = decimal, B = hexadecimal, C = mostra os X, D = mostra as cruzes
DISPLAYS    EQU 0A000H
ECRA        EQU 8000H       ; inicio do PixelScreen

N_OBJ       EQU 10          ; numero de objectos (5 X + 5 cruzes)
TAM_OBJ     EQU 6           ; bytes por objecto: linha, coluna, dl, dc, tipo, 0
MIN_POS     EQU 1           ; primeira linha/coluna dentro das barreiras
MIN_LIN     EQU 1           ; primeira linha do campo
MAX_OBJ     EQU 28          ; 31 - 3 (objectos 3x3)
MAX_JOG     EQU 26          ; 31 - 5 (boneco 5x5)
T_ATRASO    EQU 100H        ; aumentar = jogo mais lento

; ----------------------------------------------------------------------
; Dados
; ----------------------------------------------------------------------
PLACE 2000H
pilha:      TABLE 100H
fundo_pilha:
; mascara de cada pixel dentro do byte (coluna 0..7)
mascaras:   STRING 80H,40H,20H,10H,08H,04H,02H,01H

; canto superior esquerdo do boneco: linha, coluna
jogador:    STRING 14, 13

; linha, coluna, dl, dc, tipo, (byte livre para ficar com tamanho par)
; dl e dc: 0 = -1,  1 = parado,  2 = +1          tipo: 0 = X, 1 = cruz
objectos:   STRING  8,  9, 2, 2, 0, 0
            STRING 10, 13, 2, 0, 0, 0
            STRING  7, 17, 2, 2, 0, 0
            STRING 11, 21, 2, 0, 0, 0
            STRING  9, 24, 0, 0, 0, 0
            STRING 22,  4, 0, 2, 1, 0
            STRING 26,  7, 0, 0, 1, 0
            STRING 28, 11, 0, 2, 1, 0
            STRING 27, 15, 0, 0, 1, 0
            STRING 25, 18, 2, 0, 1, 0

; contadores (0..99): vezes que apanhou um X e uma cruz
pontos:     STRING 0, 0
vista:      STRING 0, 0     ; 1o byte: 0 = X, 1 = cruzes   2o: 0 = decimal, 1 = hex

; as 8 direccoes possiveis (dl, dc)
direccoes:  STRING 0,0, 0,1, 0,2, 1,0
            STRING 1,2, 2,0, 2,1, 2,2

; desenhos: numero de pixeis, seguido dos pares (linha, coluna)
spr_x:      STRING 5,  0,0, 0,2, 1,1, 2,0, 2,2
spr_cruz:   STRING 5,  0,1, 1,0, 1,1, 1,2, 2,1
spr_jog:    STRING 11, 0,2, 1,0, 1,1, 1,2, 1,3, 1,4, 2,2, 3,1, 3,3, 4,0, 4,4

; ----------------------------------------------------------------------
; Programa principal
; R11 = semente aleatoria, R10 = objecto a mover
; ----------------------------------------------------------------------
PLACE 0
main:
    MOV SP, fundo_pilha
    MOV R11, 1234H
    MOV R10, 0
    CALL limpa_ecra
    CALL desenha_paredes
    CALL desenha_todos
    CALL actualiza_displays ; comeca em 0000

ciclo_jogo:
    ADD R11, 1              ; a semente muda enquanto o jogo corre
    CALL teclado            ; R4 = tecla premida (0FFH se nenhuma)
    CALL move_jogador
    CALL escolhe_display
    CALL move_objecto       ; um objecto de cada vez
    CALL verifica_capturas
    ADD R10, 1
    MOV R1, N_OBJ
    CMP R10, R1
    JLT redesenha
    MOV R10, 0
redesenha:
    MOV R0, 1
    CALL desenha_jogador    ; repoe o boneco se um objecto passou por cima
    CALL atraso
    JMP ciclo_jogo

; ----------------------------------------------------------------------
; Teclado: percorre as 4 linhas UMA vez e regressa (nao bloqueia)
; saida: R4 = 0..F, ou 0FFH se nao houver tecla
; ----------------------------------------------------------------------
teclado:
    PUSH R1
    PUSH R2
    PUSH R3
    PUSH R5
    PUSH R6
    MOV R2, POUT
    MOV R3, PIN
    MOV R6, 0FH
    MOV R1, 1               ; linha a testar: 1, 2, 4, 8
    MOV R4, 0               ; codigo da primeira tecla da linha
tec_linha:
    MOVB [R2], R1
    MOVB R5, [R3]
    AND R5, R6              ; so interessam os 4 bits das colunas
    JNZ tec_coluna
    ADD R4, 4
    SHL R1, 1
    MOV R5, 8
    CMP R1, R5
    JLE tec_linha
    MOV R4, 0FFH
    JMP tec_fim
tec_coluna:
    SHR R5, 1
    JZ tec_fim
    ADD R4, 1
    JMP tec_coluna
tec_fim:
    POP R6
    POP R5
    POP R3
    POP R2
    POP R1
    RET

; ----------------------------------------------------------------------
; Move o boneco de acordo com a tecla em R4
; ----------------------------------------------------------------------
move_jogador:
    PUSH R0
    PUSH R1
    PUSH R2
    PUSH R3
    PUSH R5
    MOV R3, jogador
    MOVB R1, [R3]           ; R1 = linha
    ADD R3, 1
    MOVB R2, [R3]           ; R2 = coluna
    MOV R5, MAX_JOG
    CMP R4, 1
    JZ jog_cima
    MOV R0, 9
    CMP R4, R0
    JZ jog_baixo
    CMP R4, 4
    JZ jog_esquerda
    CMP R4, 6
    JZ jog_direita
    JMP jog_fim
jog_cima:
    CMP R1, MIN_LIN
    JLE jog_fim             ; ja esta na parede
    MOV R0, 0
    CALL desenha_jogador    ; apaga na posicao antiga
    SUB R1, 1
    JMP jog_guarda
jog_baixo:
    CMP R1, R5
    JGE jog_fim
    MOV R0, 0
    CALL desenha_jogador
    ADD R1, 1
    JMP jog_guarda
jog_esquerda:
    CMP R2, MIN_POS
    JLE jog_fim
    MOV R0, 0
    CALL desenha_jogador
    SUB R2, 1
    JMP jog_guarda
jog_direita:
    CMP R2, R5
    JGE jog_fim
    MOV R0, 0
    CALL desenha_jogador
    ADD R2, 1
jog_guarda:
    MOV R3, jogador
    MOVB [R3], R1
    ADD R3, 1
    MOVB [R3], R2
    MOV R0, 1
    CALL desenha_jogador    ; desenha na posicao nova
jog_fim:
    POP R5
    POP R3
    POP R2
    POP R1
    POP R0
    RET

; ----------------------------------------------------------------------
; Move o objecto numero R10
; ----------------------------------------------------------------------
move_objecto:
    PUSH R0
    PUSH R1
    PUSH R2
    PUSH R3
    PUSH R4
    PUSH R5
    PUSH R6
    PUSH R7
    PUSH R8
    CALL endereco_obj       ; R7 = endereco do objecto R10
    MOV R0, 0
    CALL desenha_objecto    ; apaga

    MOV R8, R7
    MOVB R1, [R8]           ; linha
    ADD R8, 1
    MOVB R2, [R8]           ; coluna
    ADD R8, 1
    MOVB R3, [R8]           ; dl (0,1,2)
    ADD R8, 1
    MOVB R4, [R8]           ; dc (0,1,2)

    ; de vez em quando (1 em 8) escolhe uma direccao ao acaso
    CALL aleatorio          ; R5 = 0..7
    CMP R5, 0
    JNZ obj_vertical
    CALL aleatorio
    SHL R5, 1               ; 2 bytes por direccao
    MOV R6, direccoes
    ADD R6, R5
    MOVB R3, [R6]
    ADD R6, 1
    MOVB R4, [R6]

obj_vertical:
    MOV R6, MAX_OBJ
    MOV R5, R1
    ADD R5, R3
    SUB R5, 1               ; R5 = linha nova
    CMP R5, MIN_LIN
    JLT obj_ricochete_v
    CMP R5, R6
    JLE obj_horizontal
obj_ricochete_v:
    MOV R5, 2
    SUB R5, R3
    MOV R3, R5              ; inverte dl (0 <-> 2)
    MOV R5, R1
    ADD R5, R3
    SUB R5, 1
obj_horizontal:
    MOV R1, R5
    MOV R5, R2
    ADD R5, R4
    SUB R5, 1               ; R5 = coluna nova
    CMP R5, MIN_POS
    JLT obj_ricochete_h
    CMP R5, R6
    JLE obj_guarda
obj_ricochete_h:
    MOV R5, 2
    SUB R5, R4
    MOV R4, R5              ; inverte dc
    MOV R5, R2
    ADD R5, R4
    SUB R5, 1
obj_guarda:
    MOV R2, R5
    MOV R8, R7
    MOVB [R8], R1
    ADD R8, 1
    MOVB [R8], R2
    ADD R8, 1
    MOVB [R8], R3
    ADD R8, 1
    MOVB [R8], R4
    MOV R0, 1
    CALL desenha_objecto    ; desenha na posicao nova

    POP R8
    POP R7
    POP R6
    POP R5
    POP R4
    POP R3
    POP R2
    POP R1
    POP R0
    RET

; R7 = objectos + R10 * TAM_OBJ
endereco_obj:
    PUSH R1
    MOV R7, R10
    MOV R1, TAM_OBJ
    MUL R7, R1
    MOV R1, objectos
    ADD R7, R1
    POP R1
    RET

; R5 = numero "aleatorio" entre 0 e 7   (semente = semente * 5 + 1)
aleatorio:
    MOV R5, R11
    SHL R11, 2
    ADD R11, R5
    ADD R11, 1
    MOV R5, R11
    SHR R5, 13              ; os bits altos sao os mais aleatorios
    RET

; ----------------------------------------------------------------------
; Desenho.  R0 = 1 desenha, R0 = 0 apaga
; ----------------------------------------------------------------------
desenha_todos:
    PUSH R0
    PUSH R1
    PUSH R7
    PUSH R10
    MOV R0, 1
    MOV R10, 0
todos_ciclo:
    CALL endereco_obj
    CALL desenha_objecto
    ADD R10, 1
    MOV R1, N_OBJ
    CMP R10, R1
    JLT todos_ciclo
    CALL desenha_jogador
    POP R10
    POP R7
    POP R1
    POP R0
    RET

; R7 = endereco do objecto
desenha_objecto:
    PUSH R1
    PUSH R2
    PUSH R3
    PUSH R7
    MOVB R1, [R7]
    ADD R7, 1
    MOVB R2, [R7]
    ADD R7, 3
    MOVB R3, [R7]           ; tipo
    MOV R7, spr_x
    CMP R3, 0
    JZ obj_desenha
    MOV R7, spr_cruz
obj_desenha:
    CALL desenha_sprite
    POP R7
    POP R3
    POP R2
    POP R1
    RET

desenha_jogador:
    PUSH R1
    PUSH R2
    PUSH R7
    MOV R7, jogador
    MOVB R1, [R7]
    ADD R7, 1
    MOVB R2, [R7]
    MOV R7, spr_jog
    CALL desenha_sprite
    POP R7
    POP R2
    POP R1
    RET

; R1 = linha, R2 = coluna, R7 = tabela do desenho
desenha_sprite:
    PUSH R1
    PUSH R2
    PUSH R3
    PUSH R4
    PUSH R5
    PUSH R6
    PUSH R7
    MOVB R3, [R7]           ; numero de pixeis
    ADD R7, 1
    MOV R5, R1              ; guarda a origem
    MOV R6, R2
spr_ciclo:
    MOVB R4, [R7]
    ADD R7, 1
    MOV R1, R5
    ADD R1, R4
    MOVB R4, [R7]
    ADD R7, 1
    MOV R2, R6
    ADD R2, R4
    CALL pixel_xy
    SUB R3, 1
    JNZ spr_ciclo
    POP R7
    POP R6
    POP R5
    POP R4
    POP R3
    POP R2
    POP R1
    RET

; R1 = linha, R2 = coluna, R0 = 1 liga / 0 desliga
pixel_xy:
    PUSH R2
    PUSH R3
    PUSH R4
    PUSH R5
    MOV R4, R1
    SHL R4, 2               ; linha * 4 bytes
    MOV R3, R2
    SHR R3, 3               ; coluna / 8
    ADD R4, R3
    MOV R3, ECRA
    ADD R4, R3              ; R4 = byte do ecra
    MOV R3, 7
    AND R2, R3              ; coluna dentro do byte
    MOV R3, mascaras
    ADD R3, R2
    MOVB R5, [R3]
    MOVB R3, [R4]
    CMP R0, 0
    JZ pixel_apaga
    OR R3, R5
    JMP pixel_escreve
pixel_apaga:
    NOT R5
    AND R3, R5
pixel_escreve:
    MOVB [R4], R3
    POP R5
    POP R4
    POP R3
    POP R2
    RET

; barreiras: linhas 0 e 31, colunas 0 e 31
desenha_paredes:
    PUSH R0
    PUSH R1
    PUSH R2
    PUSH R3
    PUSH R4
    MOV R0, 1
    MOV R3, 0               ; posicao ao longo da parede (0..31)
    MOV R4, 31
paredes_ciclo:
    MOV R1, 0               ; cima
    MOV R2, R3
    CALL pixel_xy
    MOV R1, R4              ; baixo
    CALL pixel_xy
    MOV R1, R3              ; esquerda
    MOV R2, 0
    CALL pixel_xy
    MOV R2, R4              ; direita
    CALL pixel_xy
    ADD R3, 1
    CMP R3, R4
    JLE paredes_ciclo
    POP R4
    POP R3
    POP R2
    POP R1
    POP R0
    RET

; ----------------------------------------------------------------------
; Capturas: se o boneco toca num objecto, conta e muda o objecto de sitio
; ----------------------------------------------------------------------
verifica_capturas:
    PUSH R0
    PUSH R1
    PUSH R2
    PUSH R3
    PUSH R4
    PUSH R5
    PUSH R6
    PUSH R7
    PUSH R8
    PUSH R10
    MOV R10, 0
capt_ciclo:
    CALL endereco_obj       ; R7 = objecto
    MOV R8, jogador
    MOVB R3, [R8]           ; R3 = linha do boneco
    ADD R8, 1
    MOVB R4, [R8]           ; R4 = coluna do boneco
    MOVB R1, [R7]           ; R1 = linha do objecto
    MOV R8, R7
    ADD R8, 1
    MOVB R2, [R8]           ; R2 = coluna do objecto

    ; tocam-se se  -2 <= (objecto - boneco) <= 4  nas linhas e nas colunas
    MOV R5, R1
    SUB R5, R3
    CMP R5, -2
    JLT capt_seguinte
    CMP R5, 4
    JGT capt_seguinte
    MOV R5, R2
    SUB R5, R4
    CMP R5, -2
    JLT capt_seguinte
    CMP R5, 4
    JGT capt_seguinte

    MOV R0, 0
    CALL desenha_objecto    ; apaga o objecto apanhado

    MOV R8, R7
    ADD R8, 4
    MOVB R6, [R8]           ; tipo: 0 = X, 1 = cruz
    MOV R8, pontos
    ADD R8, R6
    MOVB R6, [R8]
    MOV R5, 99
    CMP R6, R5
    JGE capt_novo_sitio
    ADD R6, 1
    MOVB [R8], R6

capt_novo_sitio:
    ; reaparece do lado contrario ao boneco, numa linha ao acaso
    CALL aleatorio          ; R5 = 0..7
    MOV R6, 3
    MUL R5, R6
    ADD R5, 4               ; linha 4, 7, ... 25
    MOVB [R7], R5
    MOV R5, 26
    MOV R6, 14
    CMP R4, R6
    JLT capt_coluna
    MOV R5, 2
capt_coluna:
    MOV R8, R7
    ADD R8, 1
    MOVB [R8], R5
    MOV R0, 1
    CALL desenha_objecto
    CALL desenha_jogador
    CALL actualiza_displays

capt_seguinte:
    ADD R10, 1
    MOV R1, N_OBJ
    CMP R10, R1
    JLT capt_ciclo
    POP R10
    POP R8
    POP R7
    POP R6
    POP R5
    POP R4
    POP R3
    POP R2
    POP R1
    POP R0
    RET

; ----------------------------------------------------------------------
; Teclas A a D (em R4) escolhem o que o display mostra
; ----------------------------------------------------------------------
escolhe_display:
    PUSH R1
    PUSH R2
    PUSH R3
    MOV R1, vista
    MOV R2, 0
    MOV R3, 0CH             ; C = X
    CMP R4, R3
    JZ escolhe_grava
    MOV R2, 1
    MOV R3, 0DH             ; D = cruzes
    CMP R4, R3
    JZ escolhe_grava
    ADD R1, 1               ; a partir daqui muda a base
    MOV R3, 0BH             ; B = hexadecimal
    CMP R4, R3
    JZ escolhe_grava
    MOV R2, 0
    MOV R3, 0AH             ; A = decimal
    CMP R4, R3
    JNZ escolhe_fim
escolhe_grava:
    MOVB [R1], R2
    CALL actualiza_displays
escolhe_fim:
    POP R3
    POP R2
    POP R1
    RET

; ----------------------------------------------------------------------
; Escreve no display o contador escolhido, na base escolhida
; ----------------------------------------------------------------------
actualiza_displays:
    PUSH R1
    PUSH R2
    PUSH R5
    PUSH R6
    MOV R1, vista
    MOVB R2, [R1]           ; R2 = 0 (X) ou 1 (cruzes)
    MOV R5, pontos
    ADD R5, R2
    MOVB R6, [R5]           ; R6 = contador (binario = hexadecimal)
    ADD R1, 1
    MOVB R2, [R1]           ; R2 = base
    CMP R2, 0
    JNZ display_escreve
    MOV R5, R6
    CALL para_decimal       ; R6 = o mesmo valor em decimal
display_escreve:
    MOV R5, DISPLAYS
    MOVB [R5], R6
    POP R6
    POP R5
    POP R2
    POP R1
    RET

; R5 = numero 0..99  ->  R6 = dezenas e unidades, um algarismo por 4 bits
para_decimal:
    PUSH R1
    PUSH R5
    MOV R1, 10
    MOV R6, R5
    DIV R6, R1              ; dezenas
    SHL R6, 4
    MOD R5, R1              ; unidades
    OR R6, R5
    POP R5
    POP R1
    RET

limpa_ecra:
    PUSH R0
    PUSH R1
    PUSH R2
    MOV R0, 0
    MOV R1, ECRA
    MOV R2, 807FH
limpa_ciclo:
    MOVB [R1], R0
    ADD R1, 1
    CMP R1, R2
    JLE limpa_ciclo
    POP R2
    POP R1
    POP R0
    RET

atraso:
    PUSH R1
    MOV R1, T_ATRASO
atraso_ciclo:
    SUB R1, 1
    JNZ atraso_ciclo
    POP R1
    RET
