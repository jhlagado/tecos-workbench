  call pair
  DB "CONTROL "
  call module
  DB "CT",0
  DW 0,ZCT,0,0
  call pair
  DB "FORMAT  "
  call module
  DB "NF",0
  DW 0,ZNF,0,0
  call pair
  DB "LOADNUM "
  call module
  DB "AL",0
  DW 0,ZAL,0,0
  call pair
  DB "UNARY   "
  call module
  DB "AU",0
  DW 0,ZAU,0,0
  call pair
  DB "ARITH   "
  call module
  DB "AC",0
  DW 0,ZAC,0,0
  call pair
  DB "BINARY  "
  call module
  DB "AB",0
  DW 0,ZAB,0,0
  call pair
  DB "FLOOR   "
  call module
  DB "IF",0
  DW 0,ZIF,0,0
  call pair
  DB "COMPARE "
  call module
  DB "CM",0
  DW 0,ZCM,0,0
  call pair
  DB "INTEGER "
  call module
  DB "I6",0
  DW 0,ZI6,0,0
  call pair
  DB "LOGIC   "
  call module
  DB "LG",0
  DW 0,ZLG,0,0
  call pair
  DB "LOOP    "
  call module
  DB "FR",0
  DW 0,ZFR,0,0
  call pair
  DB "DIM     "
  call module
  DB "AR",0
  DW 0,ZAR,0,0
  call pair
  DB "STRINGS "
  call module
  DB "SR",0
  DW 0,ZSR,0,0
  call pair
  DB "VAL     "
  call module
  DB "DV",0
  DW 0,ZDV,0,0
  call pair
  DB "READDATA"
  call module
  DB "DT",0
  DW 0,ZDT,0,0
  call pair
  DB "INPUTNUM"
  call module
  DB "IN",0
  DW 0,ZIN,0,ZINFix
  call pair
  DB "INPUTSTR"
  call module
  DB "IS",0
  DW 0,ZIS,0,ZISFix
  call pair
  DB "DEFN    "
  call module
  DB "FN",0
  DW 0,ZFN,0,0
  call pair
  DB "MATH    "
  call module
  DB "MF",0
  DW 0,ZMF,0,0
  call pair
  DB "RANDOM  "
  call module
  DB "RN",0
  DW 0,ZRN,0,0
