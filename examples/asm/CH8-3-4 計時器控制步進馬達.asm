;==== 8-3-4 計時器控制步進馬達：Timer 0 中斷讓馬達正轉 100 步、反轉 100 步，主程式跑霹靂燈 ====
;
; 電路：主板 + KDM+ 擴充板的步進馬達（模擬器載入範例時自動接好）
;   P0.0 → A1、P0.1 → B1、P0.2 → A2、P0.3 → B2（KDM+ JP7，照絲印名字接）；指撥開關全撥 OFF
;   P1 → 主板 LED DS1~DS8（寫 0 亮）；P3.7 → 蜂鳴器（寫 0 響）
;
; 原理：馬達交給計時器，主程式做別的事。
;   Timer 0（Mode 1）每 50ms 中斷一次，中斷 X = 10 次（0.5 秒）才走一步：
;     查表 PHASE10（正轉 1,2,4,8）或 PHASE11（反轉 8,4,2,1）輸出 1 相激磁信號，
;     STEP_COUNTS 數到 100 步就把 F0 反過來（正轉 ↔ 反轉），信號指標歸零。
;     正轉 100 步 50 秒、反轉 100 步 50 秒，一直循環。
;   主程式：霹靂燈從 DS1 跑到 DS8 再跑回來（每格 0.1 秒），跑完一趟嗶兩聲，再重來。
;   中斷副程式會用到 ACC，所以一進來先 PUSH ACC、出去前 POP ACC；SP 先搬到 30H。
;
; 跟課本不一樣的地方（照題意修正，程式裡標【修】）：
;   課本中斷裡寫 CJNE A,X,_RET。少了 #，比的是記憶體位址 10（0AH）裡的值，不是 10 這個數。
;   0AH 是暫存器庫 1 的 R2，程式沒用到，開機內容不一定（模擬器是 0）：是 0 的話要中斷 256 次
;   （12.8 秒）才走一步。改成 CJNE A,#X,_RET 才是每 0.5 秒一步。
;   M1_TL 的註解課本寫成「高 8 位元」，改成低 8 位元（只有註解）。
;
BUZZER	EQU	P3.7		;蜂鳴器輸出埠
LED	EQU	P1		;LED 輸出埠
STEP_MOTOR	EQU	P0		;步進馬達輸出埠（低 4 位元）
STEPS	EQU	100		;步進數
M1_TH	EQU	40H		;計時量高 8 位元暫存區
M1_TL	EQU	41H		;計時量低 8 位元暫存區
INT_COUNTS	EQU	42H		;中斷次數
SM_COUNTS	EQU	43H		;激磁信號指標（0~3）
STEP_COUNTS	EQU	44H		;步數計數器
T0X	EQU	50000		;計時量 50000us = 50ms
X	EQU	10		;中斷 10 次走一步（10 × 50ms = 0.5 秒）
	ORG	0		;程式從 0 位址開始
	JMP	START		;跳至 START
	ORG	0BH		;TIMER 0 中斷向量
	JMP	T0_STEP		;跳至 T0_STEP
START:	MOV	STEP_MOTOR,#0	;四相都不通電（防燙）
	MOV	SP,#30H		;堆疊搬到 30H
	MOV	IE,#82H		;啟用 TIMER 0 中斷（EA + ET0）
	MOV	TMOD,#1		;TIMER 0 Mode 1
	MOV	INT_COUNTS,#0	;中斷次數歸零
	MOV	M1_TH,#HIGH(-T0X)	;計量 -50000 的高 8 位元
	MOV	TH0,M1_TH	;載入
	MOV	M1_TL,#LOW(-T0X)	;計量 -50000 的低 8 位元
	MOV	TL0,M1_TL	;載入
	MOV	STEP_COUNTS,#0	;步數歸零
	CLR	F0		;先正轉
	SETB	TR0		;啟動 TIMER 0
;==== 主程式：霹靂燈（DS1 → DS8 → DS1），跑完一趟嗶兩聲 ===================
PILI:	MOV	R0,#7		;往右走 7 次
	MOV	A,#0FEH		;DS1 亮
PILI_L:	MOV	LED,A		;輸出
	MOV	R6,#200		;200 × 0.5ms = 0.1 秒
	CALL	DELAY500us
	RL	A		;RL：亮點往 DS8（板子上看是往右）
	DJNZ	R0,PILI_L	;7 次
	MOV	R0,#8		;往回走 8 次
PILI_R:	MOV	LED,A		;輸出
	MOV	R6,#200		;0.1 秒
	CALL	DELAY500us
	RR	A		;RR：亮點往 DS1（板子上看是往左）
	DJNZ	R0,PILI_R	;8 次
	MOV	R0,#2		;嗶兩聲
	CALL	BEEP
	JMP	PILI		;再跑一趟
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
;==== T0_STEP：Timer 0 中斷，每 50ms 一次，每 X 次走一步 =================
T0_STEP:	PUSH	ACC		;暫存 ACC
	MOV	TH0,M1_TH	;重填計時量（Mode 1 不會自動重載）
	MOV	TL0,M1_TL
	INC	INT_COUNTS	;中斷次數加 1
	MOV	A,INT_COUNTS
	CJNE	A,#X,_RET	;【修】課本 A,X（比的是位址 10 的內容）；還不到 X 次就返回
	MOV	INT_COUNTS,#0	;滿 X 次：歸零，走一步
	JB	F0,RIGHT	;判斷轉向
LEFT:	MOV	DPTR,#PHASE10	;正轉表
	JMP	OUTPUT
RIGHT:	MOV	DPTR,#PHASE11	;反轉表
OUTPUT:	MOV	A,SM_COUNTS	;信號指標
	MOVC	A,@A+DPTR	;取出激磁信號
	MOV	STEP_MOTOR,A	;輸出到步進馬達
	INC	SM_COUNTS	;指標加 1
	MOV	A,SM_COUNTS
	CJNE	A,#4,NEXT_STEP	;超過 4 個信號了嗎？
	MOV	SM_COUNTS,#0	;是：指標歸零
NEXT_STEP:
	INC	STEP_COUNTS	;步數加 1
	MOV	A,STEP_COUNTS
	CJNE	A,#STEPS,_RET	;還沒 100 步就返回
	MOV	STEP_COUNTS,#0	;滿 100 步：步數歸零
	MOV	SM_COUNTS,#0	;信號指標歸零
	JNB	F0,_FOR		;換方向
_REV:	CLR	F0		;原本反轉 → 改正轉
	JMP	_RET
_FOR:	SETB	F0		;原本正轉 → 改反轉
_RET:	POP	ACC		;取回 ACC
	RETI		;返回
;==== 激磁信號表 =========================================================
PHASE10:	;正轉 1 相激磁
	DB	1,2,4,8
PHASE11:	;反轉 1 相激磁
	DB	8,4,2,1
	END
