; CMDRHELP.HLP, the rows of Commander's
; Help. TAS CMDRHELP CMDRHELP.HLP builds
; it. Up to 20 bytes a row, bit 7 set on
; the last, and ENDROW after each list.
; help.asm starts at a row's number, so
; HVIEW and HPANEL there follow these.

ENDROW    EQU   $80

  ORG $0100

; Row 0: the editor, which goes on into
; the viewer's.

  DB "Up/Down Scrol",'l'+80h
  DB "Esc Bac",'k'+80h
  DB "Ctrl+S Sav",'e'+80h
  DB "Ctrl+X Cu",'t'+80h
  DB "Ctrl+V Past",'e'+80h
  DB "Ctrl+R Replac",'e'+80h
  DB "Enter Spli",'t'+80h
  DB "Bksp Delet",'e'+80h
  DB "Type over mark",'s'+80h

; Row 9, HVIEW: the viewer.

  DB "Up/Down Scrol",'l'+80h
  DB "Esc Bac",'k'+80h
  DB "Arrows Mov",'e'+80h
  DB "Ctrl+Up/Dn Pag",'e'+80h
  DB "Ctrl+Left/Right End",'s'+80h
  DB "Shift+arrows Selec",'t'+80h
  DB "Ctrl+C Copy line",'s'+80h
  DB "Ctrl+F Fin",'d'+80h
  DB ENDROW

; Row 18, HPANEL: the panels.

  DB "F1 Help",32+80h
  DB "Up/Down Scrol",'l'+80h
  DB "Esc Bac",'k'+80h
  DB "F2 Renam",'e'+80h
  DB "F3 Vie",'w'+80h
  DB "F4 Edi",'t'+80h
  DB "(TED/BASIC",')'+80h
  DB "F5 Cop",'y'+80h
  DB "F6 Mov",'e'+80h
  DB "F7 Volume",'s'+80h
  DB "F8 Delet",'e'+80h
  DB "F9 Men",'u'+80h
  DB "In it: Enter Ru",'n'+80h
  DB "Ctrl+Enter Edi",'t'+80h
  DB "Tab Volume or SYSTE",'M'+80h
  DB "F9 Inf",'o'+80h
  DB "F10 Qui",'t'+80h
  DB "Ctrl: selected nam",'e'+80h
  DB "Ctrl+F3 View by nam",'e'+80h
  DB "Ctrl+F4 Edit by nam",'e'+80h
  DB "Ctrl+F5 Copy a",'s'+80h
  DB "Ctrl+F6 Move a",'s'+80h
  DB "Shift: blank nam",'e'+80h
  DB "Shift+F3 View fil",'e'+80h
  DB "Shift+F4 Edit or ne",'w'+80h
  DB "Shift+F5 Copy a",'s'+80h
  DB "Shift+F6 Move a",'s'+80h
  DB "Tab Swa",'p'+80h
  DB "Left/Right Pane",'l'+80h
  DB "Space Mar",'k'+80h
  DB "Shift+Up/Dn Mar",'k'+80h
  DB "Enter Ope",'n'+80h
  DB "Type to ru",'n'+80h
  DB "Ctrl+Enter Prefil",'l'+80h
  DB "Shift+Enter Filenam",'e'+80h
  DB "Esc Clear mark",'s'+80h
  DB "Ctrl+Up/Dn Pag",'e'+80h
  DB "Ctrl+Left/Right End",'s'+80h
  DB ENDROW
