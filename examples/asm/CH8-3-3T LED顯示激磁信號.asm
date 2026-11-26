;==== 8-3-3 思考題：P1 的 LED 跟著顯示激磁信號 ====
;
; 思考題要求：
; 在本單元裡的程式，主要是控制步進馬達，請增添其顯示功能，讓 Port 1 上的 LED
; 能夠反應激磁信號的狀態，讓此控制器更有看頭！
;
; 怎麼從範例（CH8-3-3 步進馬達正反轉）改成這一題：
;   每個激磁信號都是在 EXCITE 裡輸出的，所以只要在 EXCITE 輸出到馬達的同時也送到 P1：
;     CPL A       主板 LED 寫 0 才亮，激磁信號是 1 = 通電，反相後「通電的那一相亮」
;     ORL A,#0F0H 只顯示低 4 位元：DS1~DS4 = A1 B1 A2 B2，DS5~DS8 不亮
;                 （PATTERN 的高 4 位元會跟著繞，見範例說明，不擋掉的話 DS5~DS8 會亂跳）
;     MOV P1,A    送到 LED
;     MOV A,PATTERN  取回原本的激磁信號，後面左移、右移照舊
;   START 也加一行 MOV P1,#0FFH：馬達斷電時 LED 也全滅。
;   看起來：1 相一次亮一顆、2 相一次亮兩顆、1-2 相一顆兩顆交替，正轉往右跑、反轉往左跑
;   （P1.0 = DS1 在板子最左邊）。
; 電路、接線與原理都跟範例相同，請先看範例檔頭的說明；改過的地方在程式裡用【加】標出來。
;
; ---- 以下是範例檔頭 ----
; 電路：主板 + KDM+ 擴充板的步進馬達（模擬器載入範例時自動接好）
;   P0.0 → A1、P0.1 → B1、P0.2 → A2、P0.3 → B2
;     課本接的是 LTC-KDM 的 JP4；這塊 KDM+ 是 JP7，絲印 B2 B1 A2 A1，照名字接，不是照順序
;     P0 同時接著主板指撥開關 SW1，8 個開關都要撥 OFF（撥 ON 會把那一相拉成 0）
;   寫 1 = 那一相通電（經 ULN2803 吸入電流），寫 0 = 不通電
;   P1.0~P1.3 → 主板 LED DS1~DS4（寫 0 亮）：顯示 A1 B1 A2 B2 哪一相通電
;   P2.0~P2.5 → 按鈕：杜邦線一端接 GND 去碰（模擬器：點 GND 再點 P2.x 接上，再點一次拆掉）；
;     P2.0、P2.1 剛好是主板的 PB3、PB4，直接按也可以
;     P2.0 1 相正轉、P2.1 2 相正轉、P2.2 1-2 相正轉、P2.3 1 相反轉、P2.4 2 相反轉、P2.5 1-2 相反轉
;
; 激磁信號（低 4 位元 = B2 A2 B1 A1）：
;   1 相   1,2,4,8          = A1 → B1 → A2 → B2，一次一相通電，每個信號走 1 步
;   2 相   3,6,12,9         = A1B1 → B1A2 → A2B2 → B2A1，一次兩相，力量大、耗電也大
;   1-2 相 1,3,2,6,4,12,8,9 = 1 相、2 相交錯，每個信號只走半步（半步激磁）
;   照這個順序是正轉，倒過來輸出就反轉。
;
; 原理：把「輸出一個信號 + 算出下一個」寫成副程式 EXCITE，呼叫前指定參數：
;   PATTERN（40H）= 這次要輸出的激磁信號；F0 = 轉向（0 左移正轉、1 右移反轉）。
;   EXCITE 輸出、延時 0.5 秒，然後把信號移一位、修正溢位，存回 PATTERN，下次直接再呼叫。
;   左移溢位：左移後 ACC.4 = 1 就把 ACC.0 設 1（8 → 16+1、9 → 18+1…）。
;     課本這裡沒有清掉 ACC.4，所以 PATTERN 的高 4 位元會跟著繞，但低 4 位元（接馬達的那 4 支）
;     一直是對的，P0.4~P0.7 會跟著跳，沒接東西所以不影響。
;   右移溢位：右移後 ACC.7 = 1（從 ACC.0 移出去的）就清掉 ACC.7、把 ACC.3 設 1（1 → 8、9 → 12）。
;   1-2 相就是輪流拿 1 相信號（R1）和 2 相信號（R2）呼叫 EXCITE，一圈兩個半步 = 1 步。
;   每個信號延時 0.5 秒：1 相、2 相 100 步 50 秒，1-2 相 100 步（200 個半步）100 秒。
;
; 跟課本不一樣的地方（照題意修正，程式裡標【修】）：
;   1-2 相（RUN2、RUN5）課本把 LOOP2 / LOOP5 標在 CALL EXCITE 那一行，第二圈起 PATTERN
;   裡放的還是上一圈的 2 相信號，1 相信號（R1）再也沒被輸出：正轉會變成 1,3,6,6,12,12…
;   標籤往上移一行，標在 MOV PATTERN,R1，每圈才會 1 相、2 相輪流。
;
STEP_MOTOR	EQU	P0		;步進馬達輸出埠（低 4 位元）
LED	EQU	P1		;【加】LED 輸出埠（寫 0 亮）
PB	EQU	P2		;PORT2 為按鈕輸入埠
PATTERN	EQU	40H		;激磁信號樣板暫存區（EXCITE 的參數）
STEPS	EQU	100		;步進數
?100MS	EQU	5		;每個信號延時 5 × 0.1 秒 = 0.5 秒
	ORG	0		;程式從 0 位址開始
START:	MOV	STEP_MOTOR,#0	;四相都不通電（防燙）
	MOV	LED,#0FFH	;【加】LED 全滅
	MOV	PB,#0FFH	;PORT2 規畫為輸入埠
PB0:	MOV	20H,PB		;讀取按鈕，放到可位元定址的 20H
	JB	20H.0,PB1	;P2.0 沒碰（1）就看下一支
	JMP	RUN0		;P2.0 碰到地 → RUN0
PB1:	JB	20H.1,PB2	;P2.1 沒碰（1）就看下一支
	JMP	RUN1		;P2.1 碰到地 → RUN1
PB2:	JB	20H.2,PB3	;P2.2 沒碰（1）就看下一支
	JMP	RUN2		;P2.2 碰到地 → RUN2
PB3:	JB	20H.3,PB4	;P2.3 沒碰（1）就看下一支
	JMP	RUN3		;P2.3 碰到地 → RUN3
PB4:	JB	20H.4,PB5	;P2.4 沒碰（1）就看下一支
	JMP	RUN4		;P2.4 碰到地 → RUN4
PB5:	JB	20H.5,PB0	;P2.5 也沒碰：回去重讀
	JMP	RUN5		;P2.5 碰到地 → RUN5
;==== 1 相激磁、正轉 ========================================
RUN0:	MOV	PATTERN,#1	;起始激磁信號
	MOV	R0,#STEPS	;指定步數
	CLR	F0		;正轉：F0 = 0，左移
LOOP0:	CALL	EXCITE		;輸出、延時，算出下一個信號
	DJNZ	R0,LOOP0	;判斷是否完成指定步數
	JMP	START		;從頭開始
;==== 2 相激磁、正轉 ========================================
RUN1:	MOV	PATTERN,#3	;起始激磁信號
	MOV	R0,#STEPS	;指定步數
	CLR	F0		;正轉：F0 = 0，左移
LOOP1:	CALL	EXCITE		;輸出、延時，算出下一個信號
	DJNZ	R0,LOOP1	;判斷是否完成指定步數
	JMP	START		;從頭開始
;==== 1-2 相激磁、正轉 ========================================
RUN2:	MOV	R1,#1		;1 相起始信號
	MOV	R2,#3		;2 相起始信號
	MOV	R0,#STEPS	;指定步數（一圈兩個半步 = 1 步）
	CLR	F0		;正轉：F0 = 0，左移
	;=== 1 相激磁
LOOP2:	MOV	PATTERN,R1	;【修】LOOP2 移到這行：每圈都先放 1 相信號（課本標在下一行）
	CALL	EXCITE		;輸出、延時，算出下一個 1 相信號
	MOV	R1,PATTERN	;存回 1 相信號
	;=== 2 相激磁
	MOV	PATTERN,R2	;換 2 相信號
	CALL	EXCITE		;輸出、延時，算出下一個 2 相信號
	MOV	R2,PATTERN	;存回 2 相信號
	DJNZ	R0,LOOP2	;判斷是否完成指定步數
	JMP	START		;從頭開始
;==== 1 相激磁、反轉 ========================================
RUN3:	MOV	PATTERN,#8	;起始激磁信號
	MOV	R0,#STEPS	;指定步數
	SETB	F0		;反轉：F0 = 1，右移
LOOP3:	CALL	EXCITE		;輸出、延時，算出下一個信號
	DJNZ	R0,LOOP3	;判斷是否完成指定步數
	JMP	START		;從頭開始
;==== 2 相激磁、反轉 ========================================
RUN4:	MOV	PATTERN,#12	;起始激磁信號
	MOV	R0,#STEPS	;指定步數
	SETB	F0		;反轉：F0 = 1，右移
LOOP4:	CALL	EXCITE		;輸出、延時，算出下一個信號
	DJNZ	R0,LOOP4	;判斷是否完成指定步數
	JMP	START		;從頭開始
;==== 1-2 相激磁、反轉 ========================================
RUN5:	MOV	R1,#8		;1 相起始信號
	MOV	R2,#12		;2 相起始信號
	MOV	R0,#STEPS	;指定步數（一圈兩個半步 = 1 步）
	SETB	F0		;反轉：F0 = 1，右移
	;=== 1 相激磁
LOOP5:	MOV	PATTERN,R1	;【修】LOOP5 移到這行：每圈都先放 1 相信號（課本標在下一行）
	CALL	EXCITE		;輸出、延時，算出下一個 1 相信號
	MOV	R1,PATTERN	;存回 1 相信號
	;=== 2 相激磁
	MOV	PATTERN,R2	;換 2 相信號
	CALL	EXCITE		;輸出、延時，算出下一個 2 相信號
	MOV	R2,PATTERN	;存回 2 相信號
	DJNZ	R0,LOOP5	;判斷是否完成指定步數
	JMP	START		;從頭開始
;==== EXCITE：輸出 PATTERN，延時，算出下一個信號存回 PATTERN ==============
;  參數：PATTERN（40H）= 激磁信號；F0 = 轉向，0 左移（正轉）、1 右移（反轉）
EXCITE:	PUSH	ACC		;暫存 ACC
	MOV	A,PATTERN	;載入激磁信號
	MOV	STEP_MOTOR,A	;輸出到步進馬達
	CPL	A		;【加】反相：通電的那一相變 0（LED 寫 0 亮）
	ORL	A,#0F0H		;【加】高 4 位元的 LED 不亮
	MOV	LED,A		;【加】顯示在 DS1~DS4
	MOV	A,PATTERN	;【加】取回激磁信號，後面照舊
	CALL	DELAY		;等馬達轉過去
	JB	F0,RIGHT	;判斷轉向
LEFT:	RL	A		;正轉：左移一位
	JNB	ACC.4,_RETURN	;沒有移出低 4 位元就好了
	SETB	ACC.0		;移出去了：從 ACC.0 補回來
	JMP	_RETURN		;跳至 _RETURN
RIGHT:	RR	A		;反轉：右移一位
	JNB	ACC.7,_RETURN	;ACC.0 沒有移到 ACC.7 就好了
	CLR	ACC.7		;移過去了：清掉 ACC.7
	SETB	ACC.3		;從 ACC.3 補回來
_RETURN:	MOV	PATTERN, A	;存回 PATTERN，下次呼叫直接輸出
	POP	ACC		;取回 ACC
	RET		;返回
;==== DELAY：延時 ?100MS × 0.1 秒 ========================================
DELAY:	MOV	R7,#?100MS	;外圈 ?100MS 次
DE1:	MOV	R6,#200		;中圈 200 次
DE0:	MOV	R5,#250		;內圈 250 次
	DJNZ	R5,$		;2us × 250 = 500us
	DJNZ	R6,DE0		;500us × 200 = 0.1 秒
	DJNZ	R7,DE1		;0.1 秒 × ?100MS
	RET		;返回
	END
