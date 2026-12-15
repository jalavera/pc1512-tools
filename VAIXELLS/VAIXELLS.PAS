PROGRAM Vaixells;
    { Hundir la flota. Turbo Pascal 3.0. Versio 0.3 (optimitzada en mida) }
    {$X-,I-,C-}
    TYPE
      LINIA = STRING[40];

    CONST
      DX: ARRAY [0..7] OF INTEGER = (0,1,1,1,0,-1,-1,-1);
      DY: ARRAY [0..7] OF INTEGER = (-1,-1,0,1,1,1,0,-1);
      DIRS: ARRAY [0..3] OF INTEGER = (2,4,3,1);
      LONGVAIX: ARRAY [1..9] OF BYTE = (5,4,3,3,2,2,1,1,1);
      SIM: ARRAY [0..3] OF CHAR = (' ','.','X','#');
      NIVNOM: ARRAY [1..3] OF STRING[7] = ('FACIL','NORMAL','DIFICIL');

    VAR
      { T: vaixells (0 = el teu tauler, 1 = l'enemic). M: trets rebuts. }
      T,M: ARRAY [0..1,1..8,1..10] OF BYTE;
      E: ARRAY [0..1,1..9] OF BYTE;
      ENF: ARRAY [0..1] OF BYTE;
      PES: ARRAY [1..8,1..10] OF INTEGER;
      DIAGONALS,TORN_EXTRA,AUTOMATIC,GRAFIC,TOCAT,FI,SORTIR: BOOLEAN;
      NIVELL,CURX,CURY: BYTE;
      RESPOSTA: CHAR;

    FUNCTION Fila (L,F,M,R: CHAR): LINIA;
     VAR S: LINIA; K: BYTE;
      BEGIN
         S:=L;
         FOR K:=1 TO 8 DO
          BEGIN
             S:=S+F+F+F;
             IF K<8 THEN S:=S+M ELSE S:=S+R;
          END;
         Fila:=S;
      END;

    PROCEDURE FaQuadricula (POS, COL: BYTE);
     VAR
        A,B,C,D: LINIA;
        REP: BYTE;
      BEGIN
         IF GRAFIC THEN
          BEGIN
             A:=Fila(#218,#196,#194,#191);
             B:=Fila(#179,' ',#179,#179);
             C:=Fila(#195,#196,#197,#180);
             D:=Fila(#192,#196,#193,#217);
          END
         ELSE
          BEGIN
             A:=Fila('+','-','+','+');
             B:=Fila('|',' ','|','|');
             C:=A; D:=A;
          END;
         TEXTCOLOR(COL);
         GOTOXY(POS,1); WRITE(A);
         FOR REP:=1 TO 9 DO
          BEGIN
             GOTOXY(POS,REP*2); WRITE(B);
             GOTOXY(POS,REP*2+1); WRITE(C);
          END;
         GOTOXY(POS,20); WRITE(B);
         GOTOXY(POS,21); WRITE(D);
         TEXTCOLOR(14);
         FOR REP:=1 TO 8 DO
          BEGIN
             GOTOXY(REP*4+POS-2,22); WRITE(CHAR(64+REP));
          END;
         TEXTCOLOR(12);
         FOR REP:=1 TO 10 DO
          BEGIN
             GOTOXY(POS+33,REP*2); WRITE(REP:2);
          END;
      END;

    PROCEDURE SiNo (B: BOOLEAN);
      BEGIN
         IF B THEN WRITE('SI') ELSE WRITE('NO');
         CLREOL;
      END;

    PROCEDURE MostraOpcions;
      BEGIN
         { Nomes es reescriuen els valors, no tota la pantalla }
         TEXTCOLOR(15);
         GOTOXY(53,8);  SiNo(TORN_EXTRA);
         GOTOXY(53,10); SiNo(DIAGONALS);
         GOTOXY(53,12); WRITE(NIVNOM[NIVELL]); CLREOL;
         GOTOXY(53,14);
         IF AUTOMATIC THEN WRITE('AUTOMATIQUES') ELSE WRITE('LES DONO JO');
         CLREOL;
         GOTOXY(53,16);
         IF GRAFIC THEN WRITE('LINIES') ELSE WRITE('ASCII (+ - |)');
         CLREOL;
      END;

    PROCEDURE OpcionsPartida;
     VAR
        TECLA: CHAR;
        FET: BOOLEAN;
      BEGIN
         FET:=FALSE;
         TEXTBACKGROUND(0);
         CLRSCR;
         TEXTCOLOR(14);
         GOTOXY(23,4); WRITE('CONFIGURACIO DE LA PARTIDA');
         TEXTCOLOR(15);
         GOTOXY(12,8);  WRITE('1 - Torn extra quan es toca un vaixell:');
         GOTOXY(12,10); WRITE('2 - Permetre vaixells en diagonal:');
         GOTOXY(12,12); WRITE('3 - Nivell de l''ordinador:');
         GOTOXY(12,14); WRITE('4 - Respostes als trets de l''ordinador:');
         GOTOXY(12,16); WRITE('5 - Tipus de graella:');
         TEXTCOLOR(7);
         GOTOXY(12,18); WRITE('Prem 1, 2, 3, 4 o 5 per canviar una opcio.');
         GOTOXY(12,20); WRITE('Prem ENTER per continuar.');
         REPEAT
            MostraOpcions;
            READ(KBD,TECLA);
            CASE TECLA OF
              '1': TORN_EXTRA:=NOT TORN_EXTRA;
              '2': DIAGONALS:=NOT DIAGONALS;
              '3': IF NIVELL=3 THEN NIVELL:=1 ELSE NIVELL:=NIVELL+1;
              '4': AUTOMATIC:=NOT AUTOMATIC;
              '5': GRAFIC:=NOT GRAFIC;
              #13: FET:=TRUE;
            END;
         UNTIL FET;
      END;

    { Tecla premuda: 'U','D','L','R' (fletxes), #13 (ENTER) o 'S' }
    FUNCTION Tecla: CHAR;
     VAR C,R: CHAR;
      BEGIN
         R:=#0;
         REPEAT
            READ(KBD,C);
            IF (C=#27) AND KEYPRESSED THEN
             BEGIN
                READ(KBD,C);
                IF C=#72 THEN R:='U';
                IF C=#80 THEN R:='D';
                IF C=#75 THEN R:='L';
                IF C=#77 THEN R:='R';
             END
            ELSE
             IF (C=#13) OR (UPCASE(C)='S') THEN R:=UPCASE(C);
         UNTIL R<>#0;
         Tecla:=R;
      END;

    PROCEDURE Mou (K: CHAR; VAR CX,CY: BYTE);
      BEGIN
         IF (K='R') AND (CX<8) THEN CX:=CX+1;
         IF (K='L') AND (CX>1) THEN CX:=CX-1;
         IF (K='D') AND (CY<10) THEN CY:=CY+1;
         IF (K='U') AND (CY>1) THEN CY:=CY-1;
      END;

    FUNCTION Sg (N: INTEGER): INTEGER;
      BEGIN
         IF N>0 THEN Sg:=1 ELSE IF N<0 THEN Sg:=-1 ELSE Sg:=0;
      END;

    { Posa el vaixell V de longitud L al tauler Q si hi cap i es lliure }
    FUNCTION Posa (Q,V,L,X0,Y0,SX,SY: INTEGER): BOOLEAN;
     VAR K,X,Y: INTEGER;
      BEGIN
         Posa:=FALSE;
         X:=X0+SX*(L-1); Y:=Y0+SY*(L-1);
         IF (X<1) OR (X>8) OR (Y<1) OR (Y>10) THEN EXIT;
         FOR K:=0 TO L-1 DO
          IF T[Q,X0+K*SX,Y0+K*SY]<>0 THEN EXIT;
         FOR K:=0 TO L-1 DO
          T[Q,X0+K*SX,Y0+K*SY]:=V;
         Posa:=TRUE;
      END;

    PROCEDURE NetejaLinia (FILA: BYTE);
      BEGIN
         TEXTBACKGROUND(0);
         GOTOXY(1,FILA); CLREOL;
      END;

    PROCEDURE Linia25;
      BEGIN
         NetejaLinia(25);
         GOTOXY(5,25);
      END;

    PROCEDURE Barra (S: LINIA; L: INTEGER);
      BEGIN
         TEXTBACKGROUND(7); TEXTCOLOR(0);
         GOTOXY(1,25);
         WRITE(S,L,' amb les TECLES del CURSOR i pitja ',#17,#217);
         CLREOL;
         TEXTBACKGROUND(0);
      END;

    PROCEDURE Av (S: LINIA);
      BEGIN
         TEXTCOLOR(20); GOTOXY(12,24);
         WRITE('E R R O R: ',S,#7,#7);
         DELAY(3000);
         NetejaLinia(24);
      END;

    { Mou un cursor pel tauler de col.locacio fins que es prem ENTER }
    PROCEDURE Tria (VAR X,Y: BYTE; PX,PY: BYTE);
     VAR K: CHAR;
      BEGIN
         REPEAT
            TEXTCOLOR(15); GOTOXY(X*4+1,Y*2); WRITE('*');
            K:=Tecla;
            IF K<>#13 THEN
             BEGIN
                GOTOXY(X*4+1,Y*2);
                IF (X=PX) AND (Y=PY) THEN
                 BEGIN
                    TEXTCOLOR(13); WRITE('*');
                 END
                ELSE WRITE(' ');
                Mou(K,X,Y);
             END;
         UNTIL K=#13;
         TEXTCOLOR(13); GOTOXY(X*4+1,Y*2); WRITE('*');
      END;

    PROCEDURE Posar_Vaixells (V,L: INTEGER);
     VAR
        X,Y,X1,Y1: BYTE;
        SX,SY,I,AX,AY: INTEGER;
        OK,VALID: BOOLEAN;
      BEGIN
         X:=1; Y:=5;
         REPEAT
            Barra('   Col.loca un EXTREM del vaixell de ',L);
            Tria(X,Y,0,0);
            X1:=X; Y1:=Y;
            IF L>1 THEN
             BEGIN
                Barra('  Marca l''ALTRE EXTREM del vaixell de ',L);
                IF X<8 THEN X1:=X+1 ELSE X1:=X-1;
                Tria(X1,Y1,X,Y);
             END;
            AX:=X1-X; AY:=Y1-Y;
            VALID:=((AX=0) OR (ABS(AX)=L-1)) AND ((AY=0) OR (ABS(AY)=L-1))
                AND (DIAGONALS OR (AX=0) OR (AY=0))
                AND ((L=1) OR (AX<>0) OR (AY<>0));
            OK:=VALID;
            SX:=Sg(AX); SY:=Sg(AY);
            IF OK THEN OK:=Posa(0,V,L,X,Y,SX,SY);
            TEXTBACKGROUND(0);
            GOTOXY(X*4+1,Y*2); WRITE(' ');
            GOTOXY(X1*4+1,Y1*2); WRITE(' ');
            IF NOT OK THEN
             BEGIN
                IF VALID THEN Av('Posici'+#162+' JA EXISTENT!')
                ELSE Av('LONGITUD INCORRECTA!');
             END;
         UNTIL OK;
         TEXTCOLOR(V+6);
         FOR I:=0 TO L-1 DO
          BEGIN
             GOTOXY((X+I*SX)*4+42,(Y+I*SY)*2); WRITE('*');
          END;
      END;

    { Vaixells de l'ordinador: posicio i direccio a l'atzar }
    PROCEDURE PosaOrdinador (V,L: INTEGER);
     VAR X,Y,D,K: INTEGER;
         OK: BOOLEAN;
      BEGIN
         REPEAT
            X:=RANDOM(8)+1; Y:=RANDOM(10)+1; D:=RANDOM(8);
            IF NOT DIAGONALS THEN D:=D AND 6;
            OK:=FALSE; K:=0;
            WHILE (K<8) AND NOT OK DO
             BEGIN
                OK:=Posa(1,V,L,X,Y,DX[D],DY[D]);
                IF DIAGONALS THEN D:=(D+1) AND 7 ELSE D:=(D+2) AND 7;
                K:=K+1;
             END;
         UNTIL OK;
      END;

    PROCEDURE PintaMarca (Q,CX,CY,MARCA: BYTE);
      BEGIN
         TEXTCOLOR(11+3*Q);
         GOTOXY(CX*4+1+41*Q,CY*2); WRITE(SIM[MARCA]);
      END;

    PROCEDURE Marcadors;
      BEGIN
         TEXTCOLOR(7);
         GOTOXY(8,23);  WRITE('Enfonsats: ',ENF[0],' de 9');
         GOTOXY(49,23); WRITE('Enfonsats: ',ENF[1],' de 9');
      END;

    PROCEDURE Noms;
      BEGIN
         TEXTCOLOR(14); GOTOXY(8,24); WRITE('LA TEVA FLOTA');
         TEXTCOLOR(11); GOTOXY(49,24); WRITE('FLOTA ENEMIGA');
      END;

    { Passa de la col.locacio al joc sense tornar a dibuixar les graelles }
    PROCEDURE MostraTaulers;
     VAR I,J: BYTE;
      BEGIN
         TEXTBACKGROUND(0);
         FOR I:=1 TO 8 DO
          FOR J:=1 TO 10 DO
           BEGIN
              GOTOXY(I*4+42,J*2); WRITE(' ');
              IF T[0,I,J]<>0 THEN
               BEGIN
                  TEXTCOLOR(T[0,I,J]+6);
                  GOTOXY(I*4+1,J*2); WRITE('*');
               END;
           END;
         NetejaLinia(24);
         NetejaLinia(25);
         Noms;
         Marcadors;
      END;

    { R: 'A' aigua, 'T' tocat, 'E' enfonsat si es dispara a (X,Y) del tauler Q }
    FUNCTION Resultat (Q,X,Y: BYTE): CHAR;
     VAR ID: BYTE;
      BEGIN
         ID:=T[Q,X,Y];
         Resultat:='A';
         IF ID<>0 THEN
          IF E[Q,ID]+1>=LONGVAIX[ID] THEN Resultat:='E' ELSE Resultat:='T';
      END;

    PROCEDURE Dispara (Q,X,Y: BYTE);
     VAR ID,I,J: BYTE;
      BEGIN
         ID:=T[Q,X,Y];
         TOCAT:=ID<>0;
         M[Q,X,Y]:=1;
         IF TOCAT THEN
          BEGIN
             M[Q,X,Y]:=2;
             E[Q,ID]:=E[Q,ID]+1;
             IF E[Q,ID]>=LONGVAIX[ID] THEN
              BEGIN
                 ENF[Q]:=ENF[Q]+1;
                 IF ENF[Q]=9 THEN FI:=TRUE;
                 FOR I:=1 TO 8 DO
                  FOR J:=1 TO 10 DO
                   IF T[Q,I,J]=ID THEN
                    BEGIN
                       M[Q,I,J]:=3; PintaMarca(Q,I,J,3);
                    END;
                 Marcadors;
              END;
          END;
         PintaMarca(Q,X,Y,M[Q,X,Y]);
      END;

    PROCEDURE Diu (R: CHAR);
      BEGIN
         IF R='A' THEN
          BEGIN
             TEXTCOLOR(11); WRITE('AIGUA!');
          END;
         IF R='T' THEN
          BEGIN
             TEXTCOLOR(14); WRITE('TOCAT!');
          END;
         IF R='E' THEN
          BEGIN
             TEXTCOLOR(12); WRITE('ENFONSAT!');
          END;
      END;

    PROCEDURE TretJugador;
     VAR
        K,C2: CHAR;
        FET: BOOLEAN;
      BEGIN
         FET:=FALSE; TOCAT:=FALSE;
         REPEAT
            TEXTCOLOR(15);
            GOTOXY(CURX*4+42,CURY*2); WRITE('+');
            K:=Tecla;
            PintaMarca(1,CURX,CURY,M[1,CURX,CURY]);
            Mou(K,CURX,CURY);
            IF K='S' THEN
             BEGIN
                Linia25;
                TEXTCOLOR(12);
                WRITE('Vols abandonar la partida (S/N)?');
                READ(KBD,C2);
                IF UPCASE(C2)='S' THEN
                 BEGIN
                    SORTIR:=TRUE; FI:=TRUE; FET:=TRUE;
                 END;
                NetejaLinia(25);
             END;
            IF K=#13 THEN
             IF M[1,CURX,CURY]<>0 THEN
              BEGIN
                 Linia25;
                 TEXTCOLOR(12); WRITE('Aquesta casella ja te un tret.');
                 DELAY(900); NetejaLinia(25);
              END
             ELSE
              BEGIN
                 Linia25;
                 Diu(Resultat(1,CURX,CURY));
                 Dispara(1,CURX,CURY);
                 FET:=TRUE;
                 DELAY(900); NetejaLinia(25);
              END;
         UNTIL FET;
      END;

    { ---- Intel.ligencia de l'ordinador. Nomes mira M[0] ---- }

    FUNCTION EsTocat (CX,CY: INTEGER): BOOLEAN;
      BEGIN
         EsTocat:=FALSE;
         IF (CX>=1) AND (CX<=8) AND (CY>=1) AND (CY<=10) THEN
          EsTocat:=M[0,CX,CY]=2;
      END;

    { Nivell NORMAL: dispara al voltant dels vaixells tocats }
    PROCEDURE PesaVeins;
     VAR I,J,D: INTEGER;
      BEGIN
         FOR I:=1 TO 8 DO
          FOR J:=1 TO 10 DO
           IF M[0,I,J]=0 THEN
            FOR D:=0 TO 7 DO
             IF (DIAGONALS OR NOT ODD(D)) AND EsTocat(I+DX[D],J+DY[D]) THEN
              BEGIN
                 PES[I,J]:=PES[I,J]+1;
                 { dos tocats en linia: aquesta casella es la bona }
                 IF EsTocat(I+2*DX[D],J+2*DY[D]) THEN PES[I,J]:=PES[I,J]+20;
              END;
      END;

    { Nivell DIFICIL: compta de quantes maneres hi pot haver cada vaixell }
    PROCEDURE PesaPosicions;
     VAR
        V,I,J,D,K,LL,DD,CX,CY,TC,W: INTEGER;
        OK: BOOLEAN;
      BEGIN
         FOR V:=1 TO 9 DO
          IF E[0,V]<LONGVAIX[V] THEN
           BEGIN
              LL:=LONGVAIX[V];
              FOR I:=1 TO 8 DO
               FOR J:=1 TO 10 DO
                FOR D:=0 TO 3 DO
                 IF ((D=0) OR (LL>1)) AND ((D<2) OR DIAGONALS) THEN
                  BEGIN
                     DD:=DIRS[D];
                     CX:=I+DX[DD]*(LL-1); CY:=J+DY[DD]*(LL-1);
                     OK:=(CX>=1) AND (CX<=8) AND (CY>=1) AND (CY<=10);
                     TC:=0; K:=0;
                     WHILE OK AND (K<LL) DO
                      BEGIN
                         CX:=M[0,I+K*DX[DD],J+K*DY[DD]];
                         IF (CX=1) OR (CX=3) THEN OK:=FALSE;
                         IF CX=2 THEN TC:=TC+1;
                         K:=K+1;
                      END;
                     IF OK THEN
                      BEGIN
                         W:=1;
                         IF TC>0 THEN W:=TC*40-20;
                         FOR K:=0 TO LL-1 DO
                          IF M[0,I+K*DX[DD],J+K*DY[DD]]=0 THEN
                           PES[I+K*DX[DD],J+K*DY[DD]]:=PES[I+K*DX[DD],J+K*DY[DD]]+W;
                      END;
                  END;
           END;
      END;

    { Tria a l'atzar entre les caselles lliures amb mes pes }
    PROCEDURE TriaTret (VAR XC,YC: BYTE);
     VAR
        I,J: BYTE;
        MILLOR,IGUALS: INTEGER;
      BEGIN
         FILLCHAR(PES,160,0);
         IF NIVELL=2 THEN PesaVeins;
         IF NIVELL=3 THEN PesaPosicions;
         MILLOR:=-1; IGUALS:=0;
         FOR I:=1 TO 8 DO
          FOR J:=1 TO 10 DO
           IF M[0,I,J]=0 THEN
            BEGIN
               IF PES[I,J]>MILLOR THEN
                BEGIN
                   MILLOR:=PES[I,J]; IGUALS:=0;
                END;
               IF PES[I,J]=MILLOR THEN
                BEGIN
                   IGUALS:=IGUALS+1;
                   IF RANDOM(IGUALS)=0 THEN
                    BEGIN
                       XC:=I; YC:=J;
                    END;
                END;
            END;
      END;

    PROCEDURE TretOrdinador;
     VAR
        XC,YC: BYTE;
        TECLA,CORRECTA: CHAR;
      BEGIN
         TriaTret(XC,YC);
         CORRECTA:=Resultat(0,XC,YC);
         Linia25;
         TEXTCOLOR(15);
         WRITE('L''ordinador dispara a ',CHAR(64+XC),YC);
         IF AUTOMATIC THEN
          BEGIN
             WRITE(': '); Diu(CORRECTA);
             DELAY(1500);
          END
         ELSE
          BEGIN
             WRITE('  (A)igua, (T)ocat o (E)nfonsat? ');
             REPEAT
                REPEAT
                   READ(KBD,TECLA); TECLA:=UPCASE(TECLA);
                UNTIL TECLA IN ['A','T','E'];
                IF TECLA<>CORRECTA THEN
                 BEGIN
                    NetejaLinia(24);
                    TEXTCOLOR(12); GOTOXY(5,24);
                    WRITE('Segur? Mira be la casella ',CHAR(64+XC),YC,'.',#7);
                 END;
             UNTIL TECLA=CORRECTA;
             NetejaLinia(24);
             Noms;
          END;
         Dispara(0,XC,YC);
         NetejaLinia(25);
      END;

    PROCEDURE PreparaFlotes;
     VAR V: BYTE;
      BEGIN
         REPEAT
            TEXTBACKGROUND(0);
            CLRSCR;
            FILLCHAR(T,160,0);
            FaQuadricula(3,6);
            FaQuadricula(44,2);
            FOR V:=1 TO 9 DO Posar_Vaixells(V,LONGVAIX[V]);
            NetejaLinia(25);
            GOTOXY(5,25); TEXTCOLOR(0); TEXTBACKGROUND(7);
            WRITE('Estan tots els vaixells correctament situats (S/n)?');
            READ(KBD,RESPOSTA); RESPOSTA:=UPCASE(RESPOSTA);
            TEXTBACKGROUND(0);
         UNTIL RESPOSTA<>'N';
         FOR V:=1 TO 9 DO PosaOrdinador(V,LONGVAIX[V]);
      END;

    PROCEDURE FinalPartida;
     VAR I,J: BYTE;
      BEGIN
         { Ensenyem els vaixells enemics que quedaven amagats }
         TEXTCOLOR(13);
         FOR I:=1 TO 8 DO
          FOR J:=1 TO 10 DO
           IF (T[1,I,J]<>0) AND (M[1,I,J]=0) THEN
            BEGIN
               GOTOXY(I*4+42,J*2); WRITE('*');
            END;
         NetejaLinia(24);
         NetejaLinia(25);
         GOTOXY(5,24); TEXTCOLOR(14);
         IF SORTIR THEN WRITE('Has abandonat la partida.')
         ELSE
          IF ENF[1]=9 THEN
           WRITE('HAS GUANYAT! Has enfonsat tota la flota enemiga.')
          ELSE
           WRITE('HAS PERDUT! L''ordinador ha enfonsat tota la teva flota.');
         GOTOXY(5,25); TEXTCOLOR(7); WRITE('Vols jugar una altra partida (S/N)?');
         REPEAT
            READ(KBD,RESPOSTA); RESPOSTA:=UPCASE(RESPOSTA);
         UNTIL RESPOSTA IN ['S','N'];
      END;

    BEGIN
       TORN_EXTRA:=FALSE;
       DIAGONALS:=TRUE;
       AUTOMATIC:=FALSE;
       GRAFIC:=TRUE;
       NIVELL:=2;
       RANDOMIZE;
       REPEAT
          OpcionsPartida;
          FILLCHAR(M,160,0);
          FILLCHAR(E,18,0);
          ENF[0]:=0; ENF[1]:=0;
          CURX:=4; CURY:=5;
          FI:=FALSE; SORTIR:=FALSE;
          PreparaFlotes;
          MostraTaulers;
          TEXTCOLOR(15); GOTOXY(5,25);
          WRITE('El teu torn: fletxes i ENTER per disparar, S per sortir.');
          REPEAT
             REPEAT
                TretJugador;
             UNTIL FI OR (NOT TORN_EXTRA) OR (NOT TOCAT);
             IF NOT FI THEN
              REPEAT
                 TretOrdinador;
              UNTIL FI OR (NOT TORN_EXTRA) OR (NOT TOCAT);
          UNTIL FI;
          FinalPartida;
       UNTIL RESPOSTA='N';
       TEXTCOLOR(7); TEXTBACKGROUND(0);
       CLRSCR;
    END.
