;==== 8-3-4 思考題：鍵盤輸入步數與轉向，七節顯示，Timer 0 轉馬達、Timer 1 掃鍵盤與七節 ====
;
; 思考題要求：
; 請利用另一個計時器，以控制 4x4 鍵盤組與七節顯示器（可參考第 3 章），讓使用者可由
; 4x4 鍵盤組輸入步數與轉向，並顯示在七節顯示器上。而步進馬達將按指定的步數與轉向，開始轉動。
;
; 怎麼用：
;   0~9  輸入步數（從右邊推進來，最多 3 位：0~999）
;   A    正轉（最左位不亮）      B    反轉（最左位顯示 -）
;   F    開始轉；轉的時候七節顯示「還剩幾步」，一步減 1，走完嗶兩聲
;   C    清成 000；轉到一半按 C 會馬上停
;   轉動中只有 C 有用，其他鍵不理。每 0.5 秒走一步（跟範例一樣）。
;
; 電路（模擬器載入範例時自動接好）：
;   步進馬達：P0.0 → A1、P0.1 → B1、P0.2 → A2、P0.3 → B2（跟範例一樣）
;   七節與鍵盤：照第 3 章 CH3-7-5，只有段碼從 P0 改到 P1（P0 給馬達用了）
;     P1.7~P1.0 → 七節 a~dp（主板 LED DS1~DS8 也在 P1，會跟著段碼閃，不用理它）
;     P2.7~P2.4 → 4 位七節的位選（最左 → 最右），同時是鍵盤掃描線 X3~X0
;     P2.3~P2.0 → 鍵盤讀回線 Y3~Y0（P2.0、P2.1 也接著主板 PB3、PB4，不用管）
;     鍵值 = 4 × X + Y，跟鍵盤上印的 0~9 A~F 一樣
;   P3.7 → 蜂鳴器；指撥開關全撥 OFF
;
; 怎麼從範例（CH8-3-4 計時器控制步進馬達）改成這一題：
;   這題功能差很多，不是小改。留下來的：Timer 0 中斷走步（每 50ms 中斷、X 次走一步、
;   PHASE10 表、M1_TH/M1_TL 重載）、BEEP、DELAY500us。拿掉的：霹靂燈（P1 給七節用）、
;   正反轉自動切換。新加的：
;   1. Timer 1（Mode 1，每 5ms 中斷）掃一位七節、順便讀那一行鍵盤，4 次掃完一輪（20ms）。
;      掃描碼、七節碼表照 CH3-7-5；一輪裡看到有鍵、而上一輪沒有，才算「按了一下」，
;      放進 KEY 給主程式（按住不放只算一次，20ms 一輪也順便把彈跳濾掉）。
;   2. 主程式等 KEY，照上面的表處理；按 F 就 SETB RUN（20H.0）。
;   3. Timer 0：RUN = 0 就不動；RUN = 1 時每 0.5 秒先看剩幾步，0 就停（四相斷電、
;      RUN = 0、DONE = 1 讓主程式嗶兩聲），不是 0 就走一步、剩下步數減 1。
;      剩下步數直接用顯示緩衝區的三位 BCD（DIG2 DIG1 DIG0）來數：個位減到 0 再減就變 9 跟
;      十位借 1，十位同理。這樣七節上看到的就是剩下步數，不用另外換算。
;   4. 走一步：信號指標 SM_COUNTS 正轉加 1、反轉減 1，再 ANL #3 只留 0~3，查 PHASE10（1,2,4,8）。
;      範例是換方向時指標歸零、改查反轉表，會在原地多停一步；加減同一個指標就不會。
;   5. 兩個中斷都會用到 A、DPTR、旗標，進來都先 PUSH ACC、PSW、DPH、DPL；
;      Timer 1 還要用 R0 算顯示緩衝區位址，切到暫存器庫 1（SETB RS0），不動主程式的 R0。
;   中斷優先權一樣，不會互相打斷。
;
BUZZER	EQU	P3.7		;蜂鳴器
STEP_MOTOR	EQU	P0		;步進馬達輸出埠（低 4 位元）
SEGP	EQU	P1		;七節段碼輸出埠（第 3 章是 P0）
KEYP	EQU	P2		;位選 + 鍵盤掃描輸出（高 4 位元）、鍵盤讀回（低 4 位元）
M1_TH	EQU	40H		;Timer 0 計時量高 8 位元
M1_TL	EQU	41H		;Timer 0 計時量低 8 位元
INT_COUNTS	EQU	42H		;Timer 0 中斷次數
SM_COUNTS	EQU	43H		;激磁信號指標（0~3）
M1_TH1	EQU	45H		;Timer 1 計時量高 8 位元
M1_TL1	EQU	46H		;Timer 1 計時量低 8 位元
COL	EQU	47H		;現在掃第幾位（0 = 最右）
KEYNOW	EQU	48H		;這一輪掃到的鍵（0FFH = 沒按）
KEYLAST	EQU	49H		;上一輪掃到的鍵
KEY	EQU	4AH		;新按下的鍵，給主程式（0FFH = 沒有）
DIG0	EQU	60H		;顯示緩衝區：最右位（步數個位）
DIG1	EQU	61H		;步數十位
DIG2	EQU	62H		;步數百位
DIG3	EQU	63H		;最左位：轉向（不亮 = 正轉、- = 反轉）
RUN	BIT	00H		;20H.0：1 = 馬達轉動中
DONE	BIT	01H		;20H.1：1 = 剛走完，主程式要嗶
T0X	EQU	50000		;Timer 0：50ms
X	EQU	10		;中斷 10 次走一步（0.5 秒）
T1X	EQU	5000		;Timer 1：5ms 掃一位
BLANK	EQU	16		;七節碼表第 16 筆：全暗
MINUS	EQU	17		;七節碼表第 17 筆：-
	ORG	0
	JMP	START
	ORG	0BH		;TIMER 0 中斷向量
	JMP	T0_STEP
	ORG	1BH		;TIMER 1 中斷向量
	JMP	T1_SCAN
START:	MOV	STEP_MOTOR,#0	;四相都不通電（防燙）
	MOV	SP,#30H		;堆疊搬到 30H（暫存器庫 1 要給 Timer 1 用）
	MOV	TMOD,#11H	;TIMER 1、TIMER 0 都是 Mode 1
	MOV	M1_TH,#HIGH(-T0X)	;Timer 0 計量
	MOV	TH0,M1_TH
	MOV	M1_TL,#LOW(-T0X)
	MOV	TL0,M1_TL
	MOV	M1_TH1,#HIGH(-T1X)	;Timer 1 計量
	MOV	TH1,M1_TH1
	MOV	M1_TL1,#LOW(-T1X)
	MOV	TL1,M1_TL1
	MOV	INT_COUNTS,#0
	MOV	SM_COUNTS,#0
	CLR	RUN		;先不轉
	CLR	DONE
	CLR	F0		;預設正轉
	MOV	DIG0,#0		;步數 000
	MOV	DIG1,#0
	MOV	DIG2,#0
	MOV	DIG3,#BLANK	;正轉：最左位不亮
	MOV	COL,#0
	MOV	KEYNOW,#0FFH
	MOV	KEYLAST,#0FFH
	MOV	KEY,#0FFH
	MOV	IE,#8AH		;啟用 TIMER 1、TIMER 0 中斷（EA + ET1 + ET0）
	SETB	TR0
	SETB	TR1
;==== 主程式：走完就嗶，有新按鍵就處理 ===================================
MAIN:	JNB	DONE,GETKEY	;剛走完嗎？
	CLR	DONE
	MOV	R0,#2		;嗶兩聲
	CALL	BEEP
GETKEY:	MOV	A,KEY		;有新按鍵嗎？
	CJNE	A,#0FFH,HAVEKEY
	JMP	MAIN		;沒有
HAVEKEY:	MOV	KEY,#0FFH	;收下了
	CJNE	A,#12,NOT_C	;C 鍵？
	CLR	RUN		;C：停（轉到一半也停）
	MOV	STEP_MOTOR,#0	;四相斷電
	MOV	DIG0,#0		;步數清成 000
	MOV	DIG1,#0
	MOV	DIG2,#0
	JMP	MAIN
NOT_C:	JB	RUN,MAIN	;轉動中，其他鍵不理
	CJNE	A,#10,CHKNUM	;跟 10 比，只為了設 C：A < 10（數字鍵）→ C = 1
CHKNUM:	JNC	NOT_NUM		;不是數字鍵
	MOV	DIG2,DIG1	;數字鍵：步數左移一位（百位掉出去）
	MOV	DIG1,DIG0
	MOV	DIG0,A		;新數字放個位
	JMP	MAIN
NOT_NUM:	CJNE	A,#10,NOT_A	;A 鍵？
	CLR	F0		;A：正轉
	MOV	DIG3,#BLANK	;最左位不亮
	JMP	MAIN
NOT_A:	CJNE	A,#11,NOT_B	;B 鍵？
	SETB	F0		;B：反轉
	MOV	DIG3,#MINUS	;最左位顯示 -
	JMP	MAIN
NOT_B:	CJNE	A,#15,TO_MAIN	;F 鍵？其他鍵不理
	MOV	A,DIG0		;F：步數是 000 就不轉
	ORL	A,DIG1
	ORL	A,DIG2
	JZ	TO_MAIN
	MOV	INT_COUNTS,#0	;從現在開始數 0.5 秒
	SETB	RUN		;開始轉
TO_MAIN:	JMP	MAIN
;==== DELAY500us：延時 R6 × 0.5ms ========================================
DELAY500us:	MOV	R7,#250		;內圈 250 次
	DJNZ	R7,$		;2us × 250 = 500us
	DJNZ	R6,DELAY500us	;× R6
	RET		;返回
;==== BEEP：嗶 R0 聲（1kHz 響 0.1 秒、停 0.1 秒）==========================
BEEP:	MOV	50H,#100	;100 個週期
BE0:	CLR	BUZZER		;BUZZER = 0：響
	MOV	R6,#1		;0.5ms
	CALL	DELAY500us
	SETB	BUZZER		;BUZZER = 1：不響
	MOV	R6,#1		;0.5ms
	CALL	DELAY500us
	DJNZ	50H,BE0		;(0.5ms + 0.5ms) × 100 = 0.1 秒
	; 靜音
	MOV	R6,#200		;200 × 0.5ms = 0.1 秒
	CALL	DELAY500us
	DJNZ	R0,BEEP		;嗶 R0 聲
	RET		;返回
;==== T0_STEP：Timer 0 中斷，每 50ms 一次，轉動中每 X 次走一步 =========
T0_STEP:	PUSH	ACC		;暫存 ACC、PSW、DPTR
	PUSH	PSW
	PUSH	DPH
	PUSH	DPL
	MOV	TH0,M1_TH	;重填計時量
	MOV	TL0,M1_TL
	JNB	RUN,T0_RET	;沒在轉就返回
	INC	INT_COUNTS	;中斷次數加 1
	MOV	A,INT_COUNTS
	CJNE	A,#X,T0_RET	;還不到 0.5 秒就返回
	MOV	INT_COUNTS,#0
	MOV	A,DIG0		;剩下步數是 000 嗎？
	ORL	A,DIG1
	ORL	A,DIG2
	JNZ	ONE_STEP	;不是：走一步
	CLR	RUN		;是：走完了，停
	MOV	STEP_MOTOR,#0	;四相斷電（最後一步已經停了 0.5 秒）
	SETB	DONE		;讓主程式嗶兩聲
	JMP	T0_RET
ONE_STEP:	JB	F0,REV		;判斷轉向
	INC	SM_COUNTS	;正轉：信號指標加 1
	JMP	OUTPUT
REV:	DEC	SM_COUNTS	;反轉：信號指標減 1
OUTPUT:	ANL	SM_COUNTS,#3	;只留 0~3（3 加 1 回 0、0 減 1 變 3）
	MOV	A,SM_COUNTS
	MOV	DPTR,#PHASE10	;1 相激磁表 1,2,4,8
	MOVC	A,@A+DPTR
	MOV	STEP_MOTOR,A	;輸出到步進馬達
	; 剩下步數（BCD 三位）減 1
	MOV	A,DIG0
	JNZ	DEC0		;個位不是 0：直接減
	MOV	DIG0,#9		;個位 0 → 9，跟十位借
	MOV	A,DIG1
	JNZ	DEC1		;十位不是 0：直接減
	MOV	DIG1,#9		;十位 0 → 9，跟百位借
	DEC	DIG2		;百位減 1（前面確定不是 000，所以借得到）
	JMP	T0_RET
DEC1:	DEC	DIG1
	JMP	T0_RET
DEC0:	DEC	DIG0
T0_RET:	POP	DPL
	POP	DPH
	POP	PSW
	POP	ACC
	RETI
;==== T1_SCAN：Timer 1 中斷，每 5ms 掃一位七節、讀那一行鍵盤 ===========
T1_SCAN:	PUSH	ACC		;暫存 ACC、PSW、DPTR
	PUSH	PSW
	PUSH	DPH
	PUSH	DPL
	SETB	RS0		;切到暫存器庫 1，R0 不會動到主程式的
	MOV	TH1,M1_TH1	;重填計時量
	MOV	TL1,M1_TL1
	MOV	SEGP,#0FFH	;先把七節全關（防殘影）
	MOV	A,COL
	MOV	DPTR,#SCAN_CODE
	MOVC	A,@A+DPTR	;第 COL 位的掃描碼（一條 X 是 0，低 4 位元是 1 當輸入）
	MOV	KEYP,A		;選這一位 + 掃這一行鍵盤
	MOV	A,#DIG0		;顯示緩衝區位址 = DIG0 + COL
	ADD	A,COL
	MOV	R0,A
	MOV	A,@R0		;取出要顯示的數字
	MOV	DPTR,#CA_CODE
	MOVC	A,@A+DPTR	;查七節碼
	MOV	SEGP,A		;這一位亮
	MOV	A,KEYP		;讀鍵盤：低 4 位元是 Y3~Y0
	CPL	A		;被按的那一列變 1
	ANL	A,#0FH
	JZ	NEXTCOL		;這一行沒有鍵
	MOV	R0,#0		;找是第幾列：最低的 1 在第幾位
FINDROW:	RRC	A
	JC	GOTROW
	INC	R0
	JMP	FINDROW
GOTROW:	MOV	A,COL		;鍵值 = COL × 4 + 列
	RL	A
	RL	A
	ADD	A,R0
	MOV	KEYNOW,A	;這一輪看到這個鍵
NEXTCOL:	INC	COL		;下一位
	MOV	A,COL
	CJNE	A,#4,T1_RET	;4 位還沒掃完
	MOV	COL,#0		;掃完一輪（20ms）
	MOV	A,KEYLAST	;上一輪沒有鍵、這一輪有 → 剛按下
	CJNE	A,#0FFH,KEEP
	MOV	A,KEYNOW
	CJNE	A,#0FFH,NEWKEY
	JMP	KEEP
NEWKEY:	MOV	KEY,A		;交給主程式
KEEP:	MOV	KEYLAST,KEYNOW
	MOV	KEYNOW,#0FFH	;下一輪重新看
T1_RET:	POP	DPL		;（POP PSW 會把 RS0 還原成暫存器庫 0）
	POP	DPH
	POP	PSW
	POP	ACC
	RETI
;==== 激磁信號表（正轉順序；反轉就倒著走指標）===========================
PHASE10:
	DB	1,2,4,8
;==== 七節碼表（照 CH3-7-5，共陽極 0 = 亮；bit7~bit0 = a b c d e f g dp）====
CA_CODE:
	DB	00000011B,10011111B,00100101B,00001101B	;0 1 2 3
	DB	10011001B,01001001B,01000001B,00011111B	;4 5 6 7
	DB	00000001B,00001001B,00000101B,11000001B	;8 9 A b
	DB	01100011B,10000101B,01100001B,01110001B	;C d E F
	DB	11111111B,11111101B			;16 全暗、17 -（只亮 g）
;==== 掃描碼：COL 0 → P2.4（最右位、X0）… COL 3 → P2.7（最左位、X3）=======
SCAN_CODE:
	DB	11101111B,11011111B,10111111B,01111111B
	END
