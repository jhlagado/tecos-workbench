10 REM Life on the VDP
11 REM R new field, Q quit
20 DEF CALL vi = ROM 3
21 DEF CALL gl = ROM 17
30 DEF CALL vr = "VDP", 3, 8
31 DEF CALL vf = "VDP", 3, 9
32 DEF CALL vw = "VDP", 3, 10
40 w%=32: h%=24: s%=w%+2: z%=s%+s%
41 p%=s%-1: q%=s%+1: o%=z%+1
50 wt%=w%/2: ht%=h%/2: nn%=s%*(h%+2)
60 DIM a%(nn%+nn%), u%(ht%), v%(ht%+ht%)
70 CALL vi, b=1: FOR i%=0 TO 7: READ v%
71 CALL vr, b=i%, a=v%: NEXT
80 DATA 0, 192, 6, 128, 0, 54, 7, 1
90 CALL vf, hl=0, de=16384, a=0
91 CALL vf, hl=6912, de=1, a=208
100 g$="12345678": FOR c%=32 TO 90
101 CALL gl, b=c%, hl=g$
102 CALL vw, hl=8*c%, de=g$, bc=8
103 NEXT
110 c$="": FOR c%=0 TO 15
111 t%=(c% AND 1)*224+(c% AND 2)*7
112 d%=(c% AND 4)*56+(c% AND 8)*7/4
120 c$=c$+CHR$(t%)+CHR$(t%)
121 c$=c$+CHR$(t%)+CHR$(0)
122 c$=c$+CHR$(d%)+CHR$(d%)
123 c$=c$+CHR$(d%)+CHR$(0): NEXT
130 CALL vw, hl=0, de=c$, bc=128
131 CALL vf, hl=128, de=8, a=255
140 CALL vf, hl=8192, de=32, a=241
141 CALL vf, hl=8192, de=2, a=177
142 CALL vf, hl=8194, de=1, a=68
150 x%=INT((32-wt%)/2)
151 e%=INT((24-ht%)/2)
160 FOR sb=6144 TO 7168 STEP 1024
161 CALL vf, hl=sb, de=768, a=32
170 FOR y%=e%-1 TO e%+ht%
171 g=sb+32*y%+x%-1
172 CALL vf, hl=g, de=wt%+2, a=16
173 NEXT y%
180 t$="CONWAY'S LIFE"
181 g=sb+64+16-INT(LEN(t$)/2)
182 CALL vw, hl=g, de=t$, bc=LEN(t$)
190 t$="R NEW FIELD   Q QUIT"
191 g=sb+672+16-INT(LEN(t$)/2)
192 CALL vw, hl=g, de=t$, bc=LEN(t$)
193 NEXT sb
200 FOR y%=1 TO ht%
201 g=6144+32*(e%+y%-1)+x%
202 u%(y%)=g AND 255
203 v%(y%)=INT(g/256)+64
204 v%(y%+ht%)=v%(y%)+4: NEXT
210 cn%=6144+32*(e%+ht%+1)+x%
220 CALL vr, b=2, a=6: g%=0: f%=0
221 FOR y%=1 TO ht%: OUT 191, u%(y%)
222 OUT 191, v%(y%): k%=(y%+y%-1)*s%
230 FOR j%=k%+2 TO k%+w% STEP 2
231 r%=RND(1)*256: c%=r%\16
232 c%=c% AND r%: a%(j%-1)=c% AND 1
233 d%=c%\2: a%(j%)=d% AND 1
240 d%=d%\2: a%(j%+p%)=d% AND 1
241 a%(j%+s%)=c%\8: OUT 190, c%: NEXT j%
242 NEXT y%
250 nf%=nn%-f%: dd%=nf%-f%: w1%=dd%-1
251 w3%=p%+dd%: w4%=s%+dd%: k%=f%-s%
252 sh%=ht%: cg%=cn%+1024: fr%=7
253 IF nf%<>0 THEN 260
254 sh%=0: cg%=cn%: fr%=6
260 FOR y%=1 TO ht%: OUT 191, u%(y%)
261 OUT 191, v%(y%+sh%): k%=k%+z%
270 d%=a%(k%+1)+a%(k%+q%)
271 ma%=d%+a%(k%-p%): mb%=d%+a%(k%+o%)
272 la%=0: lb%=0
280 FOR j%=k%+2 TO k%+w% STEP 2
281 d%=a%(j%)+a%(j%+s%)
282 xa%=d%+a%(j%-s%): xb%=d%+a%(j%+z%)
290 d%=a%(j%+1)+a%(j%+q%)
291 ra%=d%+a%(j%-p%): rb%=d%+a%(j%+o%)
300 t%=mb%+xb%+rb%: n%=0
301 IF t%=3 THEN n%=1
302 IF t%=4 THEN n%=a%(j%+s%)
310 a%(j%+w4%)=n%: c%=n%
311 t%=lb%+mb%+xb%: n%=0
312 IF t%=3 THEN n%=1
313 IF t%=4 THEN n%=a%(j%+p%)
320 a%(j%+w3%)=n%: c%=c%+c%+n%
321 t%=ma%+xa%+ra%: n%=0
322 IF t%=3 THEN n%=1
323 IF t%=4 THEN n%=a%(j%)
330 a%(j%+dd%)=n%: c%=c%+c%+n%
331 t%=la%+ma%+xa%: n%=0
332 IF t%=3 THEN n%=1
333 IF t%=4 THEN n%=a%(j%-1)
340 a%(j%+w1%)=n%: c%=c%+c%+n%
341 OUT 190, c%: la%=xa%: ma%=ra%
342 lb%=xb%: mb%=rb%: NEXT j%: NEXT y%
350 f%=nf%: g%=g%+1
351 t$="GENERATION"+STR$(g%)
352 CALL vw, hl=cg%, de=t$, bc=LEN(t$)
353 CALL vr, b=2, a=fr%
360 k$=INKEY$
361 IF k$="Q" OR k$="q" THEN 390
370 IF k$="R" OR k$="r" THEN 220
380 GOTO 250
390 CALL vi, b=0
391 PRINT g%; "GENERATIONS": END
