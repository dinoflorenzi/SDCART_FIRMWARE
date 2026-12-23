
*------------------------------------------------------
* VETTORI IN RAM
*------------------------------------------------------
DK_OPC  EQU $2048   codice comando controller floppy
DK_DRV  EQU $2049   numero del lettore floppy
DK_TRK  EQU $204a   n° traccia (2 byte)
DK_SEC  EQU $204c   n° settore
DK_NUM  EQU $204d   interlacciamento
DK_STA  EQU $204e   stato corrente controller floppy
DK_BUF  EQU $204f   indirizzo buffer settore (2 byte)
* posizione testine    n° traccia + n° settore (2 byte)
SD_LBA  EQU $2051   posizione testina lettore 0 (non utilizzata)
*TRACK1  EQU $2053   posizione testina lettore 1 (non utilizzata)
*TRACK2  EQU $2055   posizione testina lettore 2 (non utilizzata)
*TRACK3  EQU $2057   posizione testina lettore 3 (non utilizzata)
* indicatori del controller di floppy
ROTAT   EQU $2058   indicatore di rotazione del motore (non utilizzata)
DKFLG   EQU $2080   indicatore presenza controller disco

* Aree di lavoro sulla pila di sistema per il driver della scheda SD
SNAP  EQU $208E   indirizzo dell'inizio del file .sd nella scheda SD
*SD_TYP  EQU $2092   tipo di scheda SD=0 SDHC=1
BLOCKS   EQU $2093   definizione del comando CMD17 o CMD24
*SD_LBA  EQU $2094   indirizzo del settore corrente nella scheda SD
FNAME   EQU $2310
UDIR_MODE EQU $201D
UDIR_LEN  EQU $201E
UDIR_TRUNC EQU $201F

DKWE5   EQU $20e5   codice errore
DKWE7   EQU $20e7   puntatore sul nome del file
DKWE9   EQU $20e9   puntatore sul buffer
DKWEB   EQU $20eb   tipo di file
DKWEC   EQU $20ec   flag di file
DKWED   EQU $20ed   blocco libero nella FAT
DKWF0   EQU $20f0   codice operazione logica
DKWF5   EQU $20f5   numero di settore
DKWF6   EQU $20f6   numero di blocco
DKWF7   EQU $20f7   numero di byte nell'ultimo settore del file
DKWF9   EQU $20f9   numero di blocco allocato
DKWFA   EQU $20fa   numero del primo settore del blocco
DKWFB   EQU $20fb   numero di traccia del blocco corrente
BUFFER  EQU $2200   buffer di lettura/scrittura settore

*------------------------------------------------------
* ROM DEL CONTROLLER
*------------------------------------------------------
  ORG $A000
  FCB $53        S  controller scheda SD
  FCB $54        T  fat di 160 byte
  FCB $44        D  doppia densità
  FCB $40        @  checksum $53+$54+$44+$55=$140

OPTABL
  LBRA  DKCONT   funzioni standard
  LBRA  DKBOOT   avvio del boot
  LBRA  DKFMT    formattazione
  LBRA  LECFA    caricamento della fat
  LBRA  RECFI    apertura di un file
  LBRA  RECUP    cancellazione di un file
  LBRA  ECRSE    scrittura di un settore
  LBRA  ALLOD    creazione di un file
  LBRA  ALLOB    allocazione di un blocco
  LBRA  MAJCL    aggiornamento cluster
  LBRA  FINTR    chiusura di scrittura
  LBRA  PLAYSOUND ;A025
  LBRA  PLAYVIDEO ;A028

*------------------------------------------------------
* DKBOOT = Avvio del boot
*------------------------------------------------------
DKBOOT
  LBSR  DPINIT

  LDS   #$20CC
  LDA   DK_STA
  ANDA  #$FB
  STA   DK_STA

  LDA   #$02
  STA   DK_OPC
  CLR   DK_DRV
  CLR   DK_TRK
  CLR   DK_TRK+1
  LDA   #$01
  STA   DK_SEC
  LEAU  BUFFER,PCR
  STU   DK_BUF
  BSR   DKCONT
  BCS   DKB9

  LEAU  BUFFER,PCR
  LEAY  $7F,U
  PSHS  Y
  LDA   #$55
DKB4
  DEC   ,U
  COM   ,U
  ADDA  ,U+
  CMPU  ,S
  BNE   DKB4
  PULS  Y
  CMPA  ,U
  BNE   DKB9
  JMP   BUFFER,PCR
DKB9
  LDX #$A800
  STX $205E
  CLR   DKFLG       roleur
  JMP   [$001e]     oid


*------------------------------------------------------
* DKCONT = Funzioni standard
*------------------------------------------------------
DKCONT
  PSHS  U,Y,X,DP,B,A,CC ; push dei registri
  LBSR  DPINIT         ; inizializzazione DP $20 o $60
  CLR   DK_STA         ; reset del codice di errore
  BSR   STDOP          ; esecuzione dell'operazione
  PULS  A              ; pop vecchio CC in A
  EXG   A,CC           ; ripristina il CC salvato
  LSRA                 ; sostituisce il bit carry di CC
  PULS  A,B,DP,X,Y,U,PC ; ritorno

*------------------------------------------------------
* Esecuzione funzione standard
*------------------------------------------------------
STDOP
  LDA   DK_OPC       Codice operazione
  LEAY  RESET,PCR     Reset controller
  BITA  #$01          Bit reset
  BNE   STDOP2        Esecuzione reset
  LEAY  RS256,PCR     Lettura settore logico
  BITA  #$02          Bit lettura settore
  BNE   STDOP2        Esegue lettura settore
  LEAY  SWRITE,PCR    Scrittura settore logico
  BITA  #$08          Bit scrittura settore
  BNE   STDOP2        Esegue lettura settore
  LEAY  FIND0,PCR     Ricerca traccia 0
  BITA  #$20          Bit ricerca traccia 0
  BNE   STDOP2        Esegue ricerca traccia 0
  LEAY  FINDT,PCR     Ricerca traccia
  BITA  #$40          Bit ricerca traccia x
  BNE   STDOP2        Esegue ricerca traccia x
  BITA  #$04          Bit passaggio semplice densità
  BNE   STDOP1        Non fare nulla
  BITA  #$10          Bit passaggio doppia densità
  BNE   STDOP1        Non fare nulla
  COMB                Set Carry = funzione sconosciuta
STDOP1
  RTS                 Ritorno
STDOP2
  JMP   ,Y            Esecuzione della funzione

*------------------------------------------------------
* INIZIALIZZAZIONE DP PER ACCESSO ALLA SCHEDA SD
*------------------------------------------------------
SDCONF
  ORCC  #$50          disattiva le interruzioni
  LDA   #$A7
  TFR   A,DP
  RTS

*------------------------------------------------------
* INIZIALIZZAZIONE DP $20 (MO)
*------------------------------------------------------
DPINIT
  LDA   #$20           ; DP=$20
  TFR   A,DP           ; DP=$20
  RTS

*------------------------------------------------------
* INIZIALIZZAZIONE
*------------------------------------------------------
RESET
  PSHS X,D,DP
  BSR   SDCONF

    LDA #$EA           ;tasto CTRL
	STA   <$C1
	LDA   <$C1
	ANDA #$80
	BNE  RS268
	LDX  #$FFFF
	LDY  #8
RS270
	LEAY -1,Y
	BEQ DISABLE_CONTROLLER
RS269
    LEAX -1,X
	BEQ RS270
	LDA #$EA           ;tasto CTRL
	STA   <$C1
	LDA   <$C1
	ANDA #$80
	BEQ  RS269
	LDA #$36
	STA  <$BF
	CLR  <$BE
	LBSR  CH376_WAIT_INT
	BSR PAL_REST
	CLR $2300
	LDU #$A7C0
	LDX #$F65C
	LDS #$20BE
	LDA #$20
	TFR A,DP
	LDD #$3601
	JMP $F1b8
RS268

    LDA   #$30
    LBSR   COMMAND
    LBSR DELAY
    CMPB #$14
    BNE RESET5

    LDA   #$31
    LBSR	COMMAND
    LBSR DELAY
    CMPB #$14
    BNE  RESET5

  LDA  #1
  STA  BLOCKS


*------------------------------------------------------
* RESET termina senza errore
*------------------------------------------------------
RESET3
  PULS D,X,DP
  CLRA
  RTS


DISABLE_CONTROLLER
  CLR $A000
  PULS D,X,DP
  RTS


RESET5
	CLR $2055
	LBSR CH376S_RESET
	PULS D,X,DP
	CLRA
	COMA
	RTS

PAL_REST
   PSHS X,Y,D
   LDY #16
   LEAX SYSPALETTE,PCR
   CLR <$DB
PAL_REST1
   LDD ,X++
   STB <$DA
   STA <$DA
   LEAY -1,Y
   BNE PAL_REST1
   PULS X,Y,D,PC


GETSIZE
   LDD  #$0C68
   STA  <$BF
   STB  <$BE
   LDB  <$BE
   LDA  <$BE
   LDA  <$BE
   LDA  <$BE
   RTS

COMMAND
	STA $A7BF
; ---------------------------------------------------------
; CH376_WAIT_INT
; Attende che il CH376S completi l’operazione:
; 1) attende BUSY=0 (bit 4)
; 2) attende INT#=0 (bit 7)
; 3) ritorna il byte di stato in B
; ---------------------------------------------------------

CH376_WAIT_INT
    PSHS X

    LDX #$4FFF          ; timeout più ampio (~20ms a 1 MHz)

; --- Attesa BUSY=0 ---------------------------------------
CH376_WAIT_BUSY
    LDA $A7BF
    BITA #$10           ; bit 4 = BUSY
    BEQ CH376_WAIT_INT1 ; se 0 → pronto
    LEAX -1,X
    BNE CH376_WAIT_BUSY
    BRA CH376_TIMEOUT   ; timeout

; --- Attesa INT#=0 ----------------------------------------
CH376_WAIT_INT1
    LDA $A7BF
    BITA #$80           ; bit 7 = INT#
    BEQ CH376_READ      ; se 0 → interrupt attivo
    LEAX -1,X
    BNE CH376_WAIT_INT1
    BRA CH376_TIMEOUT   ; timeout

; --- Lettura stato finale ---------------------------------
CH376_READ
    LDB $A7BE           ; stato CH376S
    PULS X
    RTS

; --- Timeout ----------------------------------------------
CH376_TIMEOUT
    LDB #$FF            ; codice errore personalizzabile
    PULS X
    RTS

*------------------------------------------------------
* RESET termina senza errore
*------------------------------------------------------
RESET4
  PULS D,X,DP
  ORCC #$01
  RTS

DELAY
  PSHS X
  LDX #$1fff
DELAY1
  LEAX -1,X
  CMPX #0
  BNE DELAY1
  PULS X,PC


*------------------------------------------------------
* Lettura di un settore di 256 byte
* LBA in funzione di: unità, traccia, settore, tipo scheda
* Indirizzo del buffer in DK_BUF
* Scrittura del buffer indicizzata dal registro Y
*------------------------------------------------------
RS256
  PSHS D,U,X,Y,DP
  ;LDA   #6
  ;CMPA  $277A
  TST   $277A
  BNE   RS256F
  LDA   #6
  STA   $277A
  LEAX  COMMANDS,PCR
  STX   $277B
  LEAX  START,PCR
  STX   $277D
RS256F
  TST   $277F
  BNE   RS256H
  LDA   #1
  STA   $277F
  LEAX  UDIS_NAMES,PCR
  STX   $2780
  LEAX  UDIRF,PCR
  STX   $2782
RS256H
  LEAX  UDIR_CRUNCH_HOOK,PCR
  STX   $27D7
  LDA   #$7E
  STA   $27D6
RS263
  LBSR  DPINIT
  LBSR  SETLBA
  LDY   DK_BUF
  BRA   RS266
RS265
  PSHS D,U,X,Y,DP
RS266
  LBSR   SDCONF
  LDA  #$3A	       ;BYTE READ (BLOCKS)
  STA  <$BF
  CLR  <$BE
  LDA   BLOCKS
  STA  <$BE
RS257
  LBSR	CH376_WAIT_INT
  CMPB #$1D
  BNE  RS267
RS258
  LDA #$27          ;BYTE REQUEST
  STA  <$BF
  LDB  <$BE
  BEQ RS264
RS260
  LDA <$BE        ;lettura di un byte
  STA   ,Y+        ;memorizzazione nel buffer

  DECB
  BNE   RS260      ;nuova lettura
  LDA #$3B         ;BYTE READ GO
  LBSR	COMMAND
  BRA   RS258      ;nuova lettura
RS264
  PULS X,Y,D,U,DP
  CLRA
  RTS
RS267
  PULS X,Y,D,U,DP
  LDA #$50
  STA $204E
  CLRA
  COMA
  RTS

*------------------------------------------------------
* Nuove funzioni Basic gestione USB DRIVE
* UDIR
* MOUNT
* INFO
* LAUNCH
* CREATE
* DEL
*------------------------------------------------------

START
  ;PSHS  D,X,Y,DP
  CMPA  #$FA
  BEQ   SETFILE
  CMPA  #$F9
  LBEQ   UDIR
  CMPA  #$FB
  LBEQ  RESTORE
  CMPA  #$FC
  LBEQ  CREATE
  CMPA  #$FD
  LBEQ  INFO
  CMPA  #$FE
  LBEQ  REMOVE
  PULS  D,X,Y,DP,PC


CH376S_RESET
    LDA   #$15
    STA   <$BF
	LDA   #$05
    STA   <$BE
	LDA   <$BE
	LDA   <$BE
    ;LBSR	CH376_WAIT_INT
    LBSR DELAY

    LDA   #$15
    STA   <$BF
	LDA   #$07
    STA   <$BE
	LDA   <$BE
	LDA   <$BE
    ;LBSR	CH376_WAIT_INT
    LBSR DELAY

    LDA   #$15
    STA   <$BF
	LDA   #$06
    STA   <$BE
	LDA   <$BE
	LDA   <$BE
    ;LBSR	CH376_WAIT_INT
    LBSR DELAY

    LDA   #$30
    LBSR   COMMAND
    LBSR DELAY

    LDA   #$31
    LBSR	COMMAND
    LBSR DELAY
    RTS

*------------------------------------------------------
* DEL
*------------------------------------------------------

REMOVE
	PSHS  D,X,Y,DP
	BSR ULOAD
    LDA   #$35
    LBSR  COMMAND
    PULS  D,X,Y,DP,PC


*------------------------------------------------------
* MOUNT
*------------------------------------------------------
SETFILE
  PSHS  D,X,Y,DP
  BSR   ULOAD
  PULS  D,X,Y,DP,PC

ULOAD
	LDX #$FFFF
	PSHS X
	PSHS X
	PSHS X
    JSR $21C0	;STRINGA
	JSR $21C6
	LBEQ UNMOUNT
	JSR $BF30
	PSHS X,B
	JSR $21C6
	BEQ ULOAD6
        JSR $EFEC
	STX 3,S
	JSR $21C6
	BEQ ULOAD6
	JSR $EFEC
	STX 5,S
	JSR $21C6
	BEQ ULOAD6
	JSR $EFEC
	STX 7,S
ULOAD6
	JSR $EFE6
	PULS X,B
	CMPB #0
	LBEQ ULOAD14
	PSHS B
	LEAY  FNAME,PCR
ULOAD4
	LDA ,X+
	STA ,Y+
	CMPA #'.'
	BNE ULOAD7
	LDA ,X
	CMPA #'K'
	BNE ULOAD7
	LDA 1,X
	CMPA #'7'
	BNE ULOAD7
	CMPB #3
	BNE ULOAD7
	LDA #$A8
	STA $205E
	CLR $205F
ULOAD7
	DECB
	BNE ULOAD4
	CLR ,Y
	LEAY  FNAME,PCR
  LBSR  SDCONF
  LDA   #$2F			;SET FILE NAME
  STA   <$BF
  STA   <$BE
  LDA   ,Y
  CMPA  #'/'
  BNE   ULOAD2
  LEAY  1,Y
ULOAD2
  LDA  ,Y+
  STA   <$BE
  CMPA  #0
  BNE   ULOAD2
ULOAD3
  LEAY FNAME,PCR
  PULS B
  INCB
  STB -1,Y
  LBSR	CH376_WAIT_INT
  LEAY CREATE3,PCR
  CMPY 6,S
  LBEQ   CREATE3
  LDA   #$32             ;OPEN FILE
  LBSR	COMMAND
  CMPB  #$41
  BEQ   ULOAD14
  CMPB  #$42
  BEQ   ULOAD14
  CMPB   #$14
  BNE   ULOAD15
ULOAD5
	PULS Y
	PULS D
	PULS X
	CMPY #$FFFF
	LBNE ULOADM
  CLR $2300
  LDA $204E
  ANDA #$EF
  STA $204E
ULOAD16
  RTS
ULOAD14
  LEAS 6,S
  LEAY  FNF_ERR,PCR
  LBSR  PRINT
  LBSR  PRINTHEX
  RTS
ULOAD15
  LEAS 6,S
  LEAY  FNF_ERR,PCR
  LBSR  PRINT
  LBSR  PRINTHEX
  LBSR CH376S_RESET
  RTS
UNMOUNT
  LEAS 6,S
  LDA #$36
  STA $A7BF
  CLR $A7BE
  LBSR	CH376_WAIT_INT
  RTS




*------------------------------------------------------
* UDIR
*------------------------------------------------------

UDIR
  JMP   UDIR_STATEMENT


*------------------------------------------------------
* LAUNCH
*------------------------------------------------------

RESTORE
	PSHS  D,X,Y,DP
	LBSR  ULOAD
	ORCC #$D0
	LDS #$5FFF
	LDA #$39            ;BYTE LOCATE
	STA <$BF
	CLR <$BE
	LDA #$04
	STA <$BE
	CLR <$BE
	CLR <$BE
	LBSR	CH376_WAIT_INT

	LDA <$C0
	ANDA #$FE
	STA <$C0

	LDA #$20	;VIDEO RAM 0
	STA BLOCKS
	LDY  #0
	LBSR RS265

	LDD $1F40
	STD <$DC
	LDX #$1F42
	CLR <$DB
	LDY #$10
LOOP2
	LDD ,X++
	STA <$DA
	STB <$DA
	LEAY -1,Y
	BNE LOOP2

	INC <$C0

	LDA #$5E	;VIDEO RAM 1 + BANK 1(<5E00)
	STA BLOCKS
	LDY  #0
	LBSR RS265

	LDB #2        ; setta il banco 2
LOOP
	STB <$E5
	LDA #$40	;BANK 2 - 7     $6000 - $9FFF
	STA BLOCKS
	LDY  #$6000
	LBSR RS265
	INCB
	CMPB #8
	BNE  LOOP

	LDS #$1FFF


	LDA #$2	;BANK 1
	STA BLOCKS
	LDY  #$5E00
	LBSR RS265
	JMP $1F70

PRINT
	PSHS B
PRINT1
    LDB ,Y+
	BEQ  PRINT2
	SWI
	FCB  $02
	BRA  PRINT1
PRINT2
	PULS B
    RTS


COMMANDS
  FCB 'U','D','I','R'|0x80
  FCB 'M','O','U','N','T'|0x80
  FCC "LAUNC"
  FCB 0xC8
  FCC "CREAT"
  FCB 0xC5
  FCC "INF"
  FCB 0xCF
  FCB 'D','E','L'|0x80
FNF_ERR
  FCC "ERROR 0x"
  FCB 7,0

*------------------------------------------------------
* Calcolo del LBA
*------------------------------------------------------

SETLBA
  PSHS  U,X,D
  LBSR  DPINIT
  LDB   <$4B
  BMI   SETLB8
  CMPB  #$50
  BHS   SETLB8
  LDA   #16
  MUL
  TFR   D,X
  LDB   <$4C
  BEQ   SETLB8
  CMPB  #$10
  BHI   SETLB8
  DECB
  ABX
  TFR   X,D
  TST   <$49
  BEQ   SETLB2
  LSLB
  ROLA
SETLB2
  STD  <$52
  CLR  <$54
  CLR  <$51
  CLRA
  LBSR SDCONF
  LDA   #$39
  STA   <$BF
  LDD   $2053
  STB   <$BE
  STA   <$BE
  LDD   $2051
  STB   <$BE
  STA   <$BE
  LBSR	CH376_WAIT_INT
SETLB10
  PULS  D,X,U,PC
SETLB7
  LBSR  ERR10
  BRA   SETLB10
SETLB8
  LBSR  ERR04
  BRA   SETLB10


*------------------------------------------------------
* Scrittura di un settore floppy
*------------------------------------------------------
SWRITE
  LBSR  SETLBA      calcolo SD_LBA
  BCS  SWRITE9     errore unità/traccia/settore
SWRITE5
  LDY   DK_BUF    indirizzo del buffer
  LDA   #$3C
  STA	<$BF
  CLR   <$BE
  LDA   #$01
  STA   <$BE
SWRITE1
  LBSR	CH376_WAIT_INT
  CMPB #$1E
  BNE   SWRITE9
SWRITE3
  LDA   #$2D
  STA   <$BF
  LDA   <$BE
  LDB   <$BE
  BEQ   SWRITE4
SWRITE2
  LDA   ,Y+
  STA   <$BE
  DECB
  BNE   SWRITE2
  LDA   #$3D
  STA   <$BF
  LBSR	CH376_WAIT_INT
  BRA   SWRITE3
SWRITE4
  CLRA             clear Carry
  RTS
SWRITE9
  LDA #$50
  STA $204E
  CLRA
  COMA
  RTS

*------------------------------------------------------
* Ritorno di un codice errore
*------------------------------------------------------
ERRSET
  STA   DK_STA
  COMA
  COMA
  RTS

*------------------------------------------------------
* Errore di settore
*------------------------------------------------------
ERR04
  LDA   #$04
  BRA   ERRSET

*------------------------------------------------------
* Errore unità
*------------------------------------------------------
ERR10
  LDA   #$10
  BRA   ERRSET

*------------------------------------------------------
* Ricerca traccia
*------------------------------------------------------
FINDT
FIND0
  CLRA             clear CC
  RTS              ritorno

*------------------------------------------------------
* DKFMT = formattazione del floppy
*------------------------------------------------------
DKFMT
  PSHS  U,Y,X,DP,B,A,CC
  ORCC  #$50       disattiva le interruzioni
  LBSR  DPINIT     inizializzazione DP $20 o $60
  CLR   DK_TRK
  CLR   DK_TRK+1  traccia 0
  LBSR  FMTRK      formattazione traccia 0
  LBSR  INIT20     inizializzazione traccia 20
  PULS  CC,A,B,DP,X,Y,U,PC

*------------------------------------------------------
* Formattazione di una traccia
*------------------------------------------------------
FMTRK
  LDA   #$E5       carattere di riempimento
  BSR   INIBUF     riempimento buffer
  LDA   #$01       numero primo settore
  STA   DK_SEC    memorizzazione numero settore
FMTRK1
  LBSR  SWRITE     scrittura di un settore
  LDA   DK_SEC    numero di settore
  CMPA  #$10       settore 16
  BEQ   FMTRK9     fine traccia
  INCA             incremento settore
  STA   DK_SEC    memorizzazione numero settore
  BRA   FMTRK1     settore successivo
FMTRK9
  RTS              ritorno

*------------------------------------------------------
* Riempimento del buffer di settore
*------------------------------------------------------
INIBUF
  LDY   DK_BUF    inizializzazione indirizzo
  CLRB             numero byte settore
INIB1
  STA   ,Y+        memorizzazione byte riempimento
  DECB             decremento contatore
  BNE   INIB1      byte successivo
  RTS              ritorno

*------------------------------------------------------
* Inizializzazione traccia 20
*------------------------------------------------------
INIT20
  LDX   #$0014     traccia 20
  STX   DK_TRK
  LDA   #$FF       valore di riempimento
  BSR   INIBUF     riempimento buffer
  LDA   #$08
  ORA   DK_OPC
  STA   DK_OPC
  CLRB             inizializzazione n° settore
INIT21
  INCB             settore successivo
  STB   DK_SEC
  LBSR  DKCONT     scrittura del settore
  BLO   INIT29
  CMPB  #$10       settore 16
  BNE   INIT21
  LDX   DK_BUF
  CLR   ,X         primo byte FAT = 0
  LDD   #$FEFE     blocchi riservati
  STD   $29,X      per traccia 20
  LDA   #$02
  STA   DK_SEC
  LBSR  DKCONT     scrittura del settore
  BLO   INIT29     ritorno in errore
  CLRA             nessun errore
INIT29
  RTS

*------------------------------------------------------
* SCRATCH DOS
*------------------------------------------------------
SCRDOS
  FCC   "SCRATCH"
  FCC   " DOS"

*------------------------------------------------------
* FINTR = chiusura di scrittura
*------------------------------------------------------
FINTR
  LDB   DKWF0     codice operazione logica
  CMPB  #$02
  BEQ   FINTR3
  DEC   DKWF0     codice operazione logica
  BSR   RECFI      apertura file
  BLO   FINTR9
  TSTB
  BEQ   FINTR1
  LBSR  RECUP
  BLO   FINTR9
FINTR1
  INC   DKWF0     codice operazione logica
  BSR   RECFI
  BLO   FINTR9
  LDB   #$0a
  LDX   DKWE7
FINTR2
  LDA   B,X
  STA   B,Y
  DECB
  BGE   FINTR2
  BSR   ECRSE      scrittura settore
  BLO   FINTR9
****************** salvataggio della FAT
FINTR3
  LDA   #$02
  STA   DK_SEC    settore 2
  LDB   #$14
  CLRA
  STD   DK_TRK    traccia 20
  LDD   DKWED     indirizzo della FAT
  STD   DK_BUF    indirizzo del buffer settore
  BSR   ECRSE      scrittura settore
  BLO   FINTR9     errore scrittura
  CLR   $20f0       indicatore chiusura file
FINTR9
  RTS

*------------------------------------------------------
* LECFA = Lettura della FAT
*------------------------------------------------------
LECFA
  LDX   DKWED     indirizzo della FAT
  STX   DK_BUF    indirizzo del buffer settore
  LDA   #$02       numero settore da leggere
  BRA   LSEC20     lettura settore traccia 20

*------------------------------------------------------
* Uscita in errore
*------------------------------------------------------
RETERR
  STA   DKWE5
  COMA
  COMA
  RTS

*------------------------------------------------------
* Caricamento 1° settore catalogo
*------------------------------------------------------
LDIR0
  LDA   #$03
  LDX   DKWE9     puntatore sul buffer
  STX   DK_BUF

*------------------------------------------------------
* Caricamento settore traccia 20
*------------------------------------------------------
LSEC20
  STA   DK_SEC
  LDB   #$14
  CLRA
  STD   DK_TRK
  LDA   #$02
  BRA   SECTIO

*------------------------------------------------------
* ECRSE = Scrittura di un settore
*------------------------------------------------------
ECRSE
  LDA   #$08

*------------------------------------------------------
* Operazione su settore
*------------------------------------------------------
SECTIO
  STA   DK_OPC
  LDY   DKWE9     puntatore sul buffer
  LBSR  OPTABL
  LDA   #$03
  RTS

*------------------------------------------------------
* RECFI = Apertura di un file
*------------------------------------------------------
RECFI
  CLR   $FFF0
  BSR   LDIR0      carica 1° settore catalogo
RECFI1
  BLO   RETERR     esce se errore
  LDX   #$0008     contatore di nomi in X
  LDY   DKWE9     puntatore sul buffer
RECFI2
  LDU   DKWE7
  LDB   DKWF0     codice operazione logica
  CMPB  #$03
  BNE   RECFI3
  LEAU  SCRDOS,PCR indirizzo del nome del file
RECFI3
  CLRB
RECFI4
  CMPB  #$0b
  BHS   RECFI8
  LDA   B,Y
  CMPA  #$ff
  BEQ   RECFI7
  INCB
  CMPA  ,U+
  BEQ   RECFI4
  LEAY  $20,Y
  LEAX  -$01,X
  CMPX #0
  BNE   RECFI2
  INC   DK_SEC
  LDA   DK_SEC
  CMPA  #$10
  BHI   RECFI7
  LBSR  OPTABL
  LDA   #$03          errore I/O
  BRA   RECFI1
RECFI7
  CLRB
  BRA   RECFI9
RECFI8
  LDB   $0b,Y
  CMPB  DKWEB
  BNE   RECFI7
  LDB   $0c,Y
  CMPB  DKWEC
  BNE   RECFI7
  LDB   DK_SEC
  LDA   $0d,Y
  STA   DKWF6
  CLR   DKWF5
  LDX   $0e,Y
  STX   DKWF7
  STY   DKWFA
RECFI9
  STB   DKWF9     numero di blocco allocato
  CLRA
  RTS

*------------------------------------------------------
* ALLOD = allocazione di un file
*------------------------------------------------------
ALLOD
  LDY   DKWED     indirizzo della FAT
  BSR   ALLOB4     test posto libero
ALLOD1
  BLO   RECFI1     errore più spazio
  STB   DKWF6     numero di blocco
  LBSR  LDIR0      carica inizio directory
ALLOD2
  BLO   ALLOD1     uscita in errore
  LDY   DKWE9     puntatore sul buffer
  LDX   #$0008     contatore di nomi in X
ALLOD3
  LDB   ,Y         primo byte del nome
  BEQ   ALLOD6     0=file cancellato
  LDA   #$05
  CMPB  #$ff
  BEQ   ALLOD6
  LEAY  $20,Y
  LEAX  -$01,X
  CMPX #0
  BNE   ALLOD3
  INC   DK_SEC
  LDA   DK_SEC
  CMPA  #$10
  BHI   ALLOD4
  LBSR  OPTABL     carica il settore successivo
  LDA   #$03
  BRA   ALLOD2
ALLOD4
  LDA   #$05       codice "disco pieno"
ALLOD5
  BRA   ALLOD1     esce con errore
ALLOD6
  LDX   DKWE7
  LDB   DKWF0     codice operazione logica
  CMPB  #$03
  BNE   ALLOD7
  LEAX  SCRDOS,PCR indirizzo nome del file
ALLOD7
  LDB   #$0a
ALLOD8
  LDA   B,X        copia il nome del file
  STA   B,Y        nel catalogo
  DECB
  BGE   ALLOD8
  LDA   DKWEB     tipo di file
  STA   $0b,Y
  LDA   DKWEC     copia il numero di blocco
  LDB   DKWF6     nel catalogo
  STD   $0c,Y
  LBRA  ECRSE      scrittura del repertorio

*------------------------------------------------------
* ALLOB = allocazione di un blocco
*------------------------------------------------------
ALLOB
  LDB   DKWF6     numero di blocco
  CMPB  #$50
  BHI   ALLOB3
ALLOB1
  TSTB
ALLOB2
  BEQ   ALLOB4
  LDA   B,Y
  CMPA  #$ff
  BEQ   ALLOB8
  DECB
  CMPB  #$50
  BLS   ALLOB1
ALLOB3
  ADDB  #$02
  CMPB  #$A1
  BRA   ALLOB2
ALLOB4
  LDB   #$50
ALLOB5
  LDA   #$05
  CMPB  #$A0
  LBHI  RETERR
  LDA   B,Y
  CMPA  #$ff
  BEQ   ALLOB8
  PSHS  B
  SUBB  #$50
  NEGB
  ADDB  #$50
  LDA   B,Y
  CMPA  #$ff
  BEQ   ALLOB6
  PULS  B
  INCB
  BRA   ALLOB5
ALLOB6
  LEAS  $01,S
ALLOB8
  CLR   B,Y
  DECB
  STB   DKWF9     numero di blocco allocato
ALLOB9
  CLRA
  RTS

*------------------------------------------------------
* RECUP = liberazione di un blocco
*------------------------------------------------------
RECUP
  LDA   $0d,Y
  STA   DKWF6     numero di blocco
  CLR   ,Y
  LBSR  ECRSE
  BLO   ALLOD5
  LDY   DKWED
  LDB   DKWF6     numero di blocco
RECUP1
  INCB
  LDA   B,Y
  CLR   B,Y
  DEC   B,Y
  TFR   A,B
  CMPA  #$c0
  BLO   RECUP1
  BRA   ALLOB9

*------------------------------------------------------
* MAJCL = Aggiornamento cluster
*------------------------------------------------------
MAJCL
  LDB   DKWF6       numero blocco
  CLRA
  LSRB               dividi per 2
  STD   DKWFB       numero traccia
  INCA
  STA   DKWF5
  BHS   MAJCL9
  LDA   #$09
MAJCL9
  STA   DKWFA
  RTS

UDIS_NAMES
  FCB  'U','D','I','S'|0x80

UDIR_CRUNCH_HOOK
  PSHS  D,X,Y,U,DP,CC
  TFR   X,Y
  CLRB
UDIR_HOOK_NEXT
  LDA   ,Y+
  BEQ   UDIR_HOOK_DONE
  TSTB
  BNE   UDIR_HOOK_QUOTED
  CMPA  #$22
  BEQ   UDIR_HOOK_QUOTE_ON
  ORA   #$20
  CMPA  #$75
  BNE   UDIR_HOOK_NEXT
  TFR   Y,U
  LDA   ,U+
  BEQ   UDIR_HOOK_NEXT
  ORA   #$20
  CMPA  #$64
  BNE   UDIR_HOOK_NEXT
  LDA   ,U+
  BEQ   UDIR_HOOK_NEXT
  ORA   #$20
  CMPA  #$69
  BNE   UDIR_HOOK_NEXT
  LDA   ,U+
  BEQ   UDIR_HOOK_NEXT
  ORA   #$20
  CMPA  #$72
  BNE   UDIR_HOOK_NEXT
  LDA   ,U
  BEQ   UDIR_HOOK_NEXT
  ORA   #$20
  CMPA  #$28
  BNE   UDIR_HOOK_NEXT
  LDA   #$53
  STA   -1,U
  BRA   UDIR_HOOK_NEXT
UDIR_HOOK_QUOTE_ON
  LDB   #1
  BRA   UDIR_HOOK_NEXT
UDIR_HOOK_QUOTED
  CMPA  #$22
  BNE   UDIR_HOOK_NEXT
  CLRB
  BRA   UDIR_HOOK_NEXT
UDIR_HOOK_DONE
  PULS  CC,DP,U,Y,X,D
  RTS

  FILL 0,$A800-*
		ORG $A800
		LDA    ,S
		ANDA   #$F0
		STA    ,S
		TFR    A,CC
		LDA    #$20
		TFR    A,DP
		LDB    [$0A,S]
		CMPB   #$20
		LBNE   $F00F
		LDU    #$A7C0
		LDX    <$6A
		LDD    B,X
		BITA   #$F0
		BEQ    BASIC128
		LDX    #$F037
		LDD	   #$A83D
		PSHS   X,B,A
		LDA    ,U
		ANDA   #$DF
		STA    ,U
		BRA    BASIC1
BASIC128
		LDX    #$F043
		LDD    #$A83D
		PSHS   X,B,A
BASIC1
		LDD    $05,S
		LDX    $08,S
		RTS

K7LOGIC
		ORCC   #$D0
        TST    $03,S
        LBEQ   Transmitting
        BRA    Receiving

; --- Loop di Calibrazione Timing ---
SyncLoop:
        LDA    ,U
        EORA   <$44
        BPL    SyncLoop
        COM    <$44
        LDB    #$05
MeasureLoop:
        LDX    #$0000
WaitEdge:
        LDA    ,U
        EORA   <$44
        BMI    NextBit
        LEAX   $01,X
        BRA    WaitEdge

NextBit:
        COM    <$44
        PSHS   X
        DECB
        BNE    MeasureLoop

; --- Validazione Bitstream ---
        LDB    #$05
CheckTiming:
        PULS   X
        CMPX   #$0010
        BCS    TimingError
        CMPX   #$001A
        BCS    SetX1
        CMPX   #$0025
        BCS    TimingError
        CMPX   #$0033
        BCS    SetX2
        BRA    TimingError

SetX1:  LDX    #$01A1
        BRA    VerifyMatch

SetX2:  LDX    #$0341
VerifyMatch:
        CMPB   #$05
        BEQ    StoreFirst
        CMPX   <$44
        BEQ    LoopBits
        BRA    TimingError

StoreFirst:
        STX    <$44
LoopBits:
        DECB
        BNE    CheckTiming
        BRA    ValidHeader

TimingError:
        DECB
        BEQ    Receiving
        PULS   X
        BRA    TimingError

; --- Gestione Pacchetto ---
ValidHeader:
        CMPX   #$01A1
        BNE    AltVector
        LDX    #$0024
        BRA    SetStack

AltVector:
        LDX    #$0041
SetStack:
        PSHS   X
        LDA    ,U
        LDB    #$FF
        STD    <$44
        LEAS   -$02,S

WaitStatus:
        LBSR   DelayShort       ; <--- Modificato in LBSR
        TSTA
        BNE    WaitStatus

Receiving:
        LBSR   CallCH376        ; <--- Modificato in LBSR
        LDA    <$45
        CMPA   #$01
        BNE    Receiving

        LEAS   -$02,S
SkipByte:
        LBSR   CallCH376        ; <--- Modificato in LBSR
        CMPA   #$01
        BEQ    SkipByte

        CMPA   #$3C
        BEQ    CheckSync2
        LEAS   $02,S
        JMP    Receiving

CheckSync2:
        LBSR   CallCH376        ; <--- Modificato in LBSR
        CMPA   #$5A
        BNE    SkipByte

        LBSR   CallCH376        ; <--- Modificato in LBSR
        STA    $06,S
        LBSR   CallCH376        ; <--- Modificato in LBSR
        STA    ,Y+
        STA    <$41
        CLR    $05,S

DataLoop:
        DEC    <$41
        BEQ    CleanExit
        LBSR   CallCH376        ; <--- Modificato in LBSR
        STA    ,Y+
        ADDA   $05,S
        STA    $05,S
        BRA    DataLoop

; --- Sezione Trasmissione ---
Transmitting:
        LDA    #$04
        BITA   <$79
        BNE    SetHigh
        LDX    #$0013
        LDD    #$0017
        BRA    PushValues

SetHigh:
        LDX    #$002C
        LDD    #$0032
PushValues:
        PSHS   X,B,A
        LDD    #$0110
        STD    <$40

SendLoop:
        LDA    <$40
        LBSR   OutputByte       ; <--- Modificato in LBSR
        DEC    <$41
        BNE    SendLoop

        LDA    #$3C
        LBSR   OutputByte       ; <--- Modificato in LBSR
        LDA    #$5A
        LBSR   OutputByte       ; <--- Modificato in LBSR
        LDA    $08,S
        LBSR   OutputByte       ; <--- Modificato in LBSR
        LDA    ,Y
        STA    <$41

PayloadLoop:
        LDA    ,Y+
        LBSR   OutputByte       ; <--- Modificato in LBSR
        DEC    <$41
        BNE    PayloadLoop

        LEAS   $02,S
        LDX    #$0800
        LBSR   DelayLoop        ; <--- Modificato in LBSR

CleanExit:
        LEAS   $02,S
        RTS

; --- Subroutine Utility ---

DelayShort:
        NOP
        RTS

CallCH376:
        LBSR   CH376_Link       ; <--- Modificato in LBSR
        RTS

CH376_Link:
        LBSR ONEBYTEREAD
        RTS

OutputByte:
        ; Inserire qui la logica di output del byte
		PSHS A
		LDB   #$3C
		STB	  $A7BF
		LDB   #$01
		STB   $A7BE
		CLR   $A7BE
		LBSR  CH376_WAIT_INT
		CMPB  #$1E
		;BNE   SWRITE9
		LDB   #$2D
		STB   $A7BF
		LDB   $A7BE
		LDB   $A7BE
		;BEQ   SWRITE4
		PULS A
		STA   $A7BE
		LDB   #$3D
		STB   $A7BF
		LBSR  CH376_WAIT_INT
        RTS

DelayLoop:
        LEAX   -$01,X
        BNE    DelayLoop
        CLRA
        RTS



ONEBYTEREAD
	LDB  #$3A	       ;BYTE READ (BLOCKS)
	STB  $A7BF
	LDB  #1
	STB  $A7BE
	CLR  $A7BE
	LBSR	CH376_WAIT_INT
	CMPB #$1D
	;BNE  ULOADM6
	LDB #$27          ;BYTE REQUEST
	STB  $A7BF
	LDB  $A7BE
	LDA  $A7BE        ;lettura di un byte
	PSHS A
	STA  $2045
	LDA #$3B         ;BYTE READ GO
	LBSR COMMAND
	PULS A
	RTS



ULOADM
	CMPD  #$FFFF
	BNE   ULOADM7
	LDD  #$2
ULOADM7
	LDA  $A7E5
	PSHS A
	ANDB #$07
	STB  $A7E5
	LBSR   SDCONF
ULOADM1
	LDA  #$3A	       ;BYTE READ (BLOCKS)
	STA  <$BF
	CLR  <$BE
	LDA  #1
	STA  <$BE
ULOADM2
	LBSR	CH376_WAIT_INT
	CMPB #$1D
	BNE  ULOADM6
ULOADM3
	LDA #$27          ;BYTE REQUEST
	STA  <$BF
	LDB  <$BE
	BEQ ULOADM5
ULOADM4
	LDA <$BE        ;lettura di un byte
	STA   ,Y+        ;memorizzazione nel buffer
	CMPY #$A000
	BNE ULOADM8
	LDA $A7E5
	INCA
	CMPA #8
	BEQ ULOADM6
	STA $A7E5
	LDY #$6000
ULOADM8
	DECB
	BNE   ULOADM4      ;nuova lettura
	LDA #$3B         ;BYTE READ GO
	LBSR	COMMAND
	BRA   ULOADM3  ;nuova lettura
ULOADM5
	BRA   ULOADM1
ULOADM6
	PULS A
	STA $A7E5
	RTS

* ---------------------------------------------------------------------------
* SUBROUTINE: U32TOA_SAFE
* Input:  X = Puntatore al numero 32-bit unsigned
* U = Puntatore al buffer destinazione (min 12 byte)
* Output: Stringa ASCII scritta nel buffer.
* Preserva: U, X, Y, D (A,B), CC
* ---------------------------------------------------------------------------
U32TOA
        * 1. Salva lo stato di tutti i registri sullo Stack
        PSHS U,Y,X,D,CC
        * 4. Setup del buffer temporaneo locale
        LEAY 22,S         ; Y punta alla fine del buffer locale
        CLR ,Y            ; Mette il terminatore NULL (00) alla fine
		LDB #21
		LDA #32
U32TOA1
		STA B,S
		DECB
		CMPB #10
		BNE U32TOA1

CONV_LOOP
        * 5. Dividiamo il numero locale per 10
        LEAX 23,S         ; X punta al nostro numero locale
        BSR DIV32_10_LOC  ; Chiama la divisione. Restituisce il resto in B.

        * 6. Convertiamo in ASCII e salviamo
        ADDB #'0'         ; ASCII '0' = $30
        LEAY -1,Y         ; Sposta il puntatore locale indietro
        STB ,Y            ; Salva il carattere

        * 7. Controlliamo se il numero a 32 bit (il quoziente) è arrivato a 0
        LDA 23,S
        ORA 24,S
        ORA 25,S
        ORA 26,S
        BNE CONV_LOOP     ; Se non è 0, ripeti

        * 8. Trasferiamo la stringa locale al buffer del chiamante (U)
        * Nota: Modifichiamo il registro U temporaneamente (U+), ma il
        * vero valore di U è salvo nello stack e verrà ripristinato dopo!

        * La magia del 6809: ripristina tutti i registri esattamente come
        * erano prima della chiamata, ignorando le modifiche fatte dentro.
        PULS CC,D,X,Y,U,PC

* ---------------------------------------------------------------------------
* SUBROUTINE INTERNA: DIV32_10_LOC
* Input: X = Puntatore al numero 32-bit (garantito locale allo stack)
* Output: B = Resto (0-9), [X] diviso per 10
* Preserva: A, X
* ---------------------------------------------------------------------------
DIV32_10_LOC
        PSHS A,X          ; Salva A e X (B non lo salviamo, conterrà il resto)
        LDB #0
        PSHS B            ; Usa un byte sullo stack (0,S) come "Resto" locale
        LDA #32           ; A = Contatore dei 32 bit

BIT_LOOP
        * Shift globale a 32 bit verso sinistra
        ASL 3,X
        ROL 2,X
        ROL 1,X
        ROL 0,X           ; Il bit più alto esce nel Carry

        ROL ,S           ; Il Carry entra nel Resto (0,S)

        LDB ,S
        CMPB #10
        BLO SKIP_SUB      ; Se Resto < 10, salta

        * Se Resto >= 10
        SUBB #10          ; Sottrai 10
        STB ,S
        INC 3,X           ; Metti a 1 il bit meno significativo del quoziente

SKIP_SUB
        DECA
        BNE BIT_LOOP

        PULS B             ; Prendi il resto finale da 0,S e mettilo in B
        PULS X,A           ; Ripristina X e A
        RTS               ; Ritorno

*------------------------------------------------------
* CREATE
*------------------------------------------------------
CREATE
	PSHS  D,X,Y,DP
	LBSR   ULOAD
CREATE3
	LDA #$34
	LBSR COMMAND
    PULS Y
	PULS X
	PULS D
	LEAS 2,S
	CMPY #$FFFF
	BNE  USAVEM
	LDY DK_BUF
	LDA #$E5
	CLRB
CREATE1
	STA ,Y+
	DECB
	BNE CREATE1
	LDX #$500
CREATE2
	LBSR SWRITE5
	LEAX -1,X
	CMPX #0
	BNE CREATE2
	LDA #$36
	STA <$BF
	LDA #$01
	STA <$BE
	LBSR CH376_WAIT_INT
	LDA #$32
	LBSR COMMAND
	PULS  D,X,Y,DP,PC
USAVEM
	LDA   <$E5
	PSHS  A
	ANDB  #$07
	STB   <$E5
	LDA   #$3C
	STA	  <$BF
	TFR   X,D
	STB   <$BE
	STA   <$BE

	LBSR  CH376_WAIT_INT
	CMPB  #$1E
	BNE   USAVEM3
USAVEM1
	LDA   #$2D
	STA   <$BF
	LDA   <$BE
	LDB   <$BE
	BEQ   USAVEM3
USAVEM2
	LDA   ,Y+
	STA   <$BE
	DECB
	BNE   USAVEM2
	LDA   #$3D
	STA   <$BF
	LBSR  CH376_WAIT_INT
	BRA   USAVEM1
USAVEM3
	PULS  A
	STA   <$E5
	LDA #$36
	STA <$BF
	LDA #$01
	STA <$BE
	LBSR CH376_WAIT_INT
	PULS  D,X,Y,DP,PC

*------------------------------------------------------
* INFO
*------------------------------------------------------


INFO
	PSHS  D,X,Y,DP
	JSR   $21C0
	LBSR  SDCONF
	BSR VERSION
	LEAY HELP,PCR
	LBSR PRINT
	LDA   #$37
	STA   <$BF
	LDA   #$FF
	STA   <$BE
	LBSR CH376_WAIT_INT
	CMPB #$B4
	BEQ INFO2
	LDA #$27
	STA <$BF
	LDA <$BE
	BEQ INFO2
INFO3
	LDB <$BE
	CMPA #22
	BLO  INFO4
	CMPA #24
	BNE INFO1
	PSHS B
	LDB #$2E
	SWI
	FCB $02
	PULS B
INFO1
	SWI
	FCB $02
INFO4
	DECA
	BNE INFO3
INFO2
	PULS  D,X,Y,DP,PC

VERSION
	LEAY VERSION_LAB,PCR
	LBSR PRINT
	LDA #1
	STA <$BF
	LDB <$BE
PRINTHEX
	PSHS B
	LSRB
	LSRB
	LSRB
	LSRB
	BSR  NIBBLE2HEX
	PULS B
	ANDB #$0F
	BSR  NIBBLE2HEX
	PULS  PC
NIBBLE2HEX
	CMPB #10
	BLO NIBBLE2HEX1
	ADDB #7
NIBBLE2HEX1
	ADDB #48
	SWI
	FCB 2
	RTS

HELP
	FCB 13,10,13,10
	FCC "USB INSTRUCTIONS:"
	FCB 13,10
	FCC "MOUNT"
	FCB 34
	FCC  "FILE.EST"
	FCB 34
	FCB 13,10
	FCC "LAUNCH"
	FCB 34
	FCC  "FILE.EST"
	FCB 34
	FCB 13,10
	FCC "CREATE"
	FCB 34
	FCC  "FILE.EST"
	FCB 34
	FCB 13,10
	FCC "DEL"
	FCB 34
	FCC  "FILE.EST"
	FCB 34
	FCB 13,10
	FCC "UDIR"
	FCB 13,10
	FCC "EXEC &HA025 TO STREAM AUDIO"
	FCB 13,10
	FCC "EXEC &HA028 TO STREAM VIDEO"
	FCB 13,10,13,10
	FCC "FILE IMAGE MOUNTED: "
	FCB 0

*------------------------------------------------------
* PLAYSOUND
*------------------------------------------------------

PLAYSOUND
    PSHS X,Y,D,DP
        ORCC #$50
	LDA #$A7
	TFR A,DP
	LDA <$C0
	ANDA #$FB
	STA <$C0
	LDA <$CF
	ANDA #$FB
	STA <$CF
	LDB #$3F
	STB <$CD
	ORA #$04
	STA <$CF
LOOP13
	LDA  #$3A
	STA  <$BF
	LDD  #$FFFF
	STB  <$BE
	STA  <$BE
LOOP14
	LDA  <$BF
	ANDA #$10
	BNE  LOOP14
	LDA #$22
	STA <$BF
	LDA <$BE
	CMPA #$1D
	BNE EXIT4
LOOP15
	LDA #$27          ;BYTE REQUEST
	STA  <$BF
	LDB  <$BE
	BEQ EXIT5
LOOP16
	LDX #5
LOOP18
	LEAX -1,X
	BNE LOOP18
	LDA <$BE
	STA <$CD
	DECB
	BNE LOOP16
	LDA #$3B
	STA <$BF
LOOP17
	LDA  <$BF
	ANDA #$10
	BNE  LOOP17
	BRA  LOOP15
EXIT5
	BRA LOOP13
EXIT4
	PULS X,Y,D,DP,PC

*------------------------------------------------------
* PLAY VIDEO
*------------------------------------------------------

PLAYVIDEO
    PSHS X,Y,D,DP
        ORCC #$50
	LDA #$A7
	TFR A,DP
	LDA <$C0
	ANDA #$FB
	STA <$C0
	LDA <$CF
	ANDA #$FB
	STA <$CF
	LDB #$3F
	STB <$CD
	ORA #$04
	STA <$CF

	LDA <$E7
	ORA #$10
	STA <$E7

	LDA <$E4
	ORA #$C0
	STA <$DD
	LDA <$E5
	PSHS A
	LDA #0
	STA <$E5
LOOP5
  BSR PALETTE
  LDA <$E4
  EORA #$c0
  STA <$DD
  LDA <$E5
  EORA #$03
  STA <$E5
  LDY #$8000
  BSR SCREEN
  LDY #$6000
  BSR SCREEN
LOOP7
  BRA LOOP5
PALETTE
  LDA  #$3A
  STA  <$BF
  LDB  #32
  STB  <$BE
  CLR  <$BE
LOOP1
  LDA  <$BF
  ANDA #$10
  BNE  LOOP1
  LDA #$27          ;BYTE REQUEST
  STA  <$BF
  LDB  <$BE
  BEQ  EXIT3
  LDX  #16
  CLR  <$DB
LOOP6
  LDA <$BE
  LDB <$BE
  STA <$DA
  STB <$DA
  LEAX -1,X
  BNE LOOP6
  LDA #$3B
  STA <$BF
LOOP3
  LDA  <$BF
  ANDA #$10
  BNE  LOOP3
EXIT2
  RTS
SCREEN
  LDX #1
  LDA  #$3A
  STA  <$BF
  LDD  #$2328
  STB  <$BE
  STA  <$BE
LOOP9
  LDA  <$BF
  ANDA #$10
  BNE  LOOP9
LOOP4
  LDA #$27          ;BYTE REQUEST
  STA  <$BF
  LDB  <$BE
  BEQ EXIT
LOOP12
  LEAX -1,X
  BNE SKIP
  LDA <$BE
  STA <$CD
  LDX #9
  BRA SKIP2
SKIP
  LDA <$BE
  STA ,Y+
SKIP2
  DECB
  BNE LOOP12
  LDA #$3B
  STA <$BF
LOOP10
  LDA  <$BF
  ANDA #$10
  BNE  LOOP10
  BRA  LOOP4
EXIT
  RTS
EXIT3
  LEAS 2,S
  PULS A
  STA <$E5
  LDA <$E4
  ANDA #$3F
  STA <$DD
  PULS X,Y,D,DP,PC



SYSPALETTE
  FCB $00,$00,$10,$0F,$10,$F0,$10,$FF,$1F,$00,$1F,$0F,$1F,$F0,$1F,$FF
  FCB $17,$77,$13,$3A,$13,$A3,$13,$AA,$1A,$33,$1A,$3A,$1E,$E7,$10,$7B

  LDA #$39
  STA $A7BF
  CLR $A7BE
  CLR $A7BE
  CLR $A7BE
  CLR $A7BE
  LDA #$22
  STA $A7BF
  RTS


UDIR_STATEMENT
  PSHS  D,X,Y,DP
  CLR   UDIR_MODE
  CLR   UDIR_LEN
  CLR   UDIR_TRUNC
  JSR   $21C0
  BRA   UDIR_PARSE_START

UDIRF
  PSHS  D,X,Y,DP
  CMPA  #$28
  BNE   UDIRF_BAD
  LDA   #1
  STA   UDIR_MODE
  CLR   UDIR_LEN
  CLR   UDIR_TRUNC
  JSR   $21C0
  BRA   UDIR_PARSE_START

UDIRF_BAD
  LDA   #1
  STA   UDIR_MODE
  CLR   UDIR_LEN
  CLR   UDIR_TRUNC
  LBRA  USBMAN5

UDIR_PARSE_START
  TFR   A,B
  LBSR  UDIR_PATTERN_BEGIN
  TFR   B,A
  LDX   #0
  CMPA  #$22
  BEQ   UDIR_PARSE_STRING
  CMPA  #$29
  LBEQ  UDIR_PARSE_DEFAULT_CLOSE
  CMPA  #0
  LBEQ  UDIR_PARSE_DEFAULT
  CMPA  #13
  LBEQ  UDIR_PARSE_DEFAULT
  LBRA  UDIR_PARSE_BAD

UDIR_PARSE_STRING
  JSR   $21C0
  CMPA  #$22
  BEQ   UDIR_PARSE_STRING_DONE
  CMPA  #0
  LBEQ  UDIR_PARSE_BAD
  CMPA  #13
  LBEQ  UDIR_PARSE_BAD
  CMPX  #0
  BNE   UDIR_PARSE_STRING_NOT_FIRST
  LDX   #1
  CMPA  #'/'
  BEQ   UDIR_PARSE_STRING_NEXT
  LDX   #2
  BRA   UDIR_PARSE_STRING_SEND
UDIR_PARSE_STRING_NOT_FIRST
  CMPX  #2
  BEQ   UDIR_PARSE_STRING_SEND
  LDX   #2
UDIR_PARSE_STRING_SEND
  LBSR  UDIR_SEND_CHAR
UDIR_PARSE_STRING_NEXT
  BRA   UDIR_PARSE_STRING

UDIR_PARSE_STRING_DONE
  CMPX  #2
  BHS   UDIR_PARSE_STRING_AFTER_DEFAULT
  LDA   #'*
  LBSR  UDIR_SEND_CHAR
UDIR_PARSE_STRING_AFTER_DEFAULT
  JSR   $21C0
  CMPA  #','
  BEQ   UDIR_PARSE_FLAG
  CMPA  #$29
  BEQ   UDIR_PARSE_CLOSE
  CMPA  #0
  BEQ   UDIR_PARSE_FINISH
  CMPA  #13
  BEQ   UDIR_PARSE_FINISH
  LBRA  UDIR_PARSE_BAD

UDIR_PARSE_FLAG
  JSR   $21C0
  CMPA  #'1'
  BNE   UDIR_PARSE_FLAG_ZERO
  LDA   UDIR_MODE
  ORA   #2
  STA   UDIR_MODE
  JSR   $21C0
  BRA   UDIR_PARSE_FLAG_END
UDIR_PARSE_FLAG_ZERO
  CMPA  #'0'
  LBNE  UDIR_PARSE_BAD
  JSR   $21C0
UDIR_PARSE_FLAG_END
  CMPA  #$29
  BEQ   UDIR_PARSE_CLOSE
  CMPA  #0
  BEQ   UDIR_PARSE_FINISH
  CMPA  #13
  BEQ   UDIR_PARSE_FINISH
  LBRA  UDIR_PARSE_BAD

UDIR_PARSE_DEFAULT
  LDA   #'*
  LBSR  UDIR_SEND_CHAR
  BRA   UDIR_PARSE_FINISH
UDIR_PARSE_DEFAULT_CLOSE
  LDA   #'*
  LBSR  UDIR_SEND_CHAR
UDIR_PARSE_CLOSE
  JSR   $21C0
UDIR_PARSE_FINISH
  LBSR  UDIR_PATTERN_END
UDIR_PARSE_SEND
  LBSR  SDCONF
  LDA   #$32
  LBSR  COMMAND
  CMPB  #$14
  BEQ   USBMAN2
  CMPB  #$1D
  BNE   USBMAN8

USBMAN2
  LDA   #$33
  LBSR  COMMAND
  LDA   #$27
  STA   <$BF
  LDA   <$BE
  CMPA  #$20
  BNE   USBMAN_DOTS
USBMAN1
  LDB   <$BE
  CMPA  #24
  BNE   USBMAN3
  PSHS  B
  LDB   #$2E
  LBSR  UDIR_EMIT
  PULS  B
USBMAN3
  CMPA  #5
  BHS   USBMAN10
  PSHS  B
USBMAN10
  CMPA  #22
  BLO   USBMAN6
  CMPB  #32
  BHS   USBMAN4
  LDB   #32
USBMAN4
  CMPB  #126
  BLS   USBMAN7
  LDB   #32
USBMAN7
  LBSR  UDIR_EMIT
USBMAN6
  DECA
  BNE   USBMAN1
  LDA   UDIR_MODE
  ANDA  #2
  BEQ   USBMAN_SIZE
  LEAS  4,S
  BRA   USBMAN11
USBMAN_SIZE
  LDB   #29
  STB   $201C
  LEAS  -12,S
  LBSR  U32TOA
  TFR   S,Y
  CLR   12,Y
  LBSR  UDIR_PRINT
  LEAS  16,S
USBMAN11
  LDB   #10
  LBSR  UDIR_EMIT
  LDB   #13
  LBSR  UDIR_EMIT
USBMAN9
  LDA   UDIR_MODE
  ANDA  #1
  BNE   USBMAN9F
  ANDCC #$AF
  SWI
  FCB   $0A
  BNE   USBMAN5
  BRA   USBMAN2
USBMAN9F
  LDA   UDIR_LEN
  CMPA  #255
  BHS   USBMAN5
  BRA   USBMAN2
USBMAN8
  LEAY  FNF_ERR,PCR
  LBSR  UDIR_PRINT
  LBSR  UDIR_PRINTHEX
  BRA   USBMAN5

USBMAN_DOTS
  LEAY  UDIR_DOTS,PCR
  LBSR  UDIR_PRINT
USBMAN5
  LDA   UDIR_MODE
  ANDA  #1
  BEQ   UDIR_RETURN
  LDA   UDIR_LEN
  STA   $2151
  LDA   #$03
  STA   $2105
UDIR_RETURN
  CLR   UDIR_MODE
  PULS  D,X,Y,DP,PC

UDIR_PATTERN_BEGIN
  LBSR  SDCONF
  LDA   #$2F
  STA   <$BF
  STA   <$BE
  LBSR  DPINIT
  RTS

UDIR_SEND_CHAR
  TFR   A,B
  LBSR  SDCONF
  STB   <$BE
  LBSR  DPINIT
  RTS

UDIR_PATTERN_END
  LBSR  SDCONF
  CLR   <$BE
  LBSR  CH376_WAIT_INT
  LBSR  DPINIT
  RTS

UDIR_EMIT
  PSHS  D,X,DP,CC
  LDA   UDIR_MODE
  ANDA  #1
  BNE   UDIR_EMIT_BUF
  SWI
  FCB   2
  BRA   UDIR_EMIT_OUT
UDIR_EMIT_BUF
  LDA   UDIR_LEN
  CMPA  #255
  BHS   UDIR_EMIT_FULL
  PSHS  B
  CLRA
  LDB   UDIR_LEN
  LDX   #$232F
  LEAX  D,X
  PULS  B
  STB   ,X
  LDA   UDIR_LEN
  INCA
  STA   UDIR_LEN
  BRA   UDIR_EMIT_OUT
UDIR_EMIT_FULL
  LDA   #1
  STA   UDIR_TRUNC
UDIR_EMIT_OUT
  PULS  CC,DP,X,D
  RTS

UDIR_PRINT
  PSHS  B
UDIR_PRINT_LOOP
  LDB   ,Y+
  BEQ   UDIR_PRINT_DONE
  LBSR  UDIR_EMIT
  BRA   UDIR_PRINT_LOOP
UDIR_PRINT_DONE
  PULS  B
  RTS

UDIR_PRINTHEX
  PSHS  B
  LSRB
  LSRB
  LSRB
  LSRB
  BSR   UDIR_NIBBLE
  PULS  B
  ANDB  #$0F
  BSR   UDIR_NIBBLE
  RTS

UDIR_NIBBLE
  CMPB  #10
  BLO   UDIR_NIBBLE1
  ADDB  #7
UDIR_NIBBLE1
  ADDB  #48
  LBSR  UDIR_EMIT
  RTS

UDIR_PARSE_BAD
  LBSR  UDIR_PATTERN_END
  LBRA  USBMAN5

  FILL 0,$AF80-*
  ORG $AF80

VERSION_LAB
  FCC "CONTROLLER VERSION 3.6"
  FCB 13,10
  FCC "CH376S FIRMWARE VERSION 0x"
  FCB 0


UDIR_DOTS
  FCC   "....."
  FCB   10,13,0
		FILL 0,$AFFF-*