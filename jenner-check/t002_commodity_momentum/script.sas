/* TS_VS_XS_Momentum_COMMODITY.sas - commodity momentum strategy
   Adapted from original: hardcoded PROC IMPORT replaced with
   inline DATALINES (GOLD/CRUDE/SILVER, 30 daily observations).
   Same algorithmic structure as the FX and equity scripts.
   EWMA computed via DATA step retain with separate accumulator. */

/* proc datasets library=work kill; run; quit; */
/* (skipped - WORK is already clean at start of run) */

/* Mock spot price data for commodity assets */
data WORK.SPOT;
  input DATE date9. GOLD CRUDE SILVER;
  format DATE date9.;
  datalines;
04JAN2010  1095.00  81.50  17.10
05JAN2010  1097.80  81.88  17.14
06JAN2010  1133.00  83.10  18.40
07JAN2010  1128.70  82.74  18.28
08JAN2010  1138.50  82.76  18.33
11JAN2010  1152.00  83.00  18.65
12JAN2010  1150.20  79.64  18.45
13JAN2010  1133.20  79.64  17.90
14JAN2010  1125.50  78.93  17.68
15JAN2010  1129.80  78.00  17.98
19JAN2010  1113.60  77.00  17.75
20JAN2010  1089.20  76.08  16.65
21JAN2010  1077.60  73.26  16.55
22JAN2010  1090.00  74.54  16.63
25JAN2010  1095.30  74.68  16.90
26JAN2010  1072.40  73.32  16.28
27JAN2010  1082.90  72.92  16.49
28JAN2010  1083.70  73.47  16.65
29JAN2010  1082.30  72.82  16.55
01FEB2010  1078.60  72.61  16.22
02FEB2010  1063.10  71.46  15.87
03FEB2010  1044.00  70.89  15.30
04FEB2010  1053.20  71.79  15.57
05FEB2010  1056.90  73.47  15.69
08FEB2010  1066.90  72.64  15.87
09FEB2010  1069.80  73.54  15.79
10FEB2010  1073.30  74.74  15.88
11FEB2010  1083.80  74.86  16.03
12FEB2010  1094.00  74.88  16.48
17FEB2010  1118.10  76.37  17.04
;
run;

/* Clean missing dates */
DATA WORK.SPOT;
  SET WORK.SPOT;
  IF MISSING(DATE)=1 THEN DELETE;
RUN;

PROC SORT DATA=WORK.SPOT; BY DATE; RUN;

/* Transpose from wide (date x commodity) to long */
proc transpose data=SPOT out=SPOT_NEW;
  by DATE;
run;

DATA WORK.SPOT_NEW;
  SET WORK.SPOT_NEW;
  RENAME DATE=NAME _NAME_=_LABEL2_;
  IF MISSING(COL1)=1 THEN DELETE;
  CUR=_NAME_;
  DROP _NAME_;
RUN;

DATA WORK.SPOT_NEW;
  SET WORK.SPOT_NEW;
  LABEL NAME='NAME' CUR='CUR';
  YEAR=YEAR(NAME);
  QUARTER=QTR(NAME);
  format NAME date9. YEAR BEST12. QUARTER BEST12.;
RUN;

/* Assign next-period spot for return computation */
PROC SORT DATA=SPOT_NEW; BY CUR NAME; RUN;

DATA SPOT_NEW;
  SET SPOT_NEW end=finished;
  if not finished then do;
    pt = _N_ + 1;
    set SPOT_NEW (keep=COL1 rename=(COL1=SPOT1)) point=pt;
  end;
  else SPOT1=.;
RUN;
DATA SPOT_NEW;
  SET SPOT_NEW; BY CUR;
  IF LAST.CUR=1 THEN SPOT1=.;
  RET=LOG(SPOT1/COL1);
  RET2=RET*RET;
RUN;

/* Six EWMA signals: short [S2,S3,S4] and long [L3,L4,L5]
   Separate accumulator retain avoids warmup contamination. */
data COMPACTDATA3
  (drop=_a_s2 _a_s3 _a_s4 _a_l3 _a_l4 _a_l5 _nc);
  set SPOT_NEW; by CUR;
  retain _a_s2 _a_s3 _a_s4 _a_l3 _a_l4 _a_l5 . _nc 0;
  if first.CUR then do;
    _a_s2=RET2; _a_s3=RET2; _a_s4=RET2;
    _a_l3=RET2; _a_l4=RET2; _a_l5=RET2;
    _nc=1;
  end;
  else do;
    _a_s2=(1/2)*RET2+(1-1/2)*_a_s2;
    _a_s3=(1/3)*RET2+(1-1/3)*_a_s3;
    _a_s4=(1/4)*RET2+(1-1/4)*_a_s4;
    _a_l3=(1/3)*RET2+(1-1/3)*_a_l3;
    _a_l4=(1/4)*RET2+(1-1/4)*_a_l4;
    _a_l5=(1/5)*RET2+(1-1/5)*_a_l5;
    _nc+1;
  end;
  if _nc > 2 then S2=_a_s2; else S2=.;
  if _nc > 3 then S3=_a_s3; else S3=.;
  if _nc > 4 then S4=_a_s4; else S4=.;
  if _nc > 3 then L3=_a_l3; else L3=.;
  if _nc > 4 then L4=_a_l4; else L4=.;
  if _nc > 5 then L5=_a_l5; else L5=.;
run;

DATA COMPACTDATA3;
  SET COMPACTDATA3;
  X1=S2-L3;
  X2=S3-L4;
  X3=S4-L5;
RUN;

/* 5-obs rolling std dev for volatility scaling */
data COMPACTDATA3
  (drop=_b1-_b5 _nc _i _mn _ss _nv);
  set COMPACTDATA3; by CUR;
  array _b{5} _b1-_b5;
  retain _b1-_b5 . _nc 0;
  if first.CUR then do; do _i=1 to 5; _b{_i}=.; end; _nc=0; end;
  _nc+1;
  _b{mod(_nc-1,5)+1} = COL1;
  _nv = min(_nc,5);
  if _nv >= 2 then do;
    _mn=0; do _i=1 to 5; if not missing(_b{_i}) then _mn+_b{_i}; end; _mn=_mn/_nv;
    _ss=0; do _i=1 to 5; if not missing(_b{_i}) then _ss+(_b{_i}-_mn)**2; end;
    MOVSTD63=sqrt(_ss/(_nv-1));
  end; else MOVSTD63=.;
run;

DATA COMPACTDATA3;
  SET COMPACTDATA3;
  IF MOVSTD63=0 THEN MOVSTD63=.;
  Y1=X1/MOVSTD63;
  Y2=X2/MOVSTD63;
  Y3=X3/MOVSTD63;
RUN;

/* 5-obs rolling std dev of Y signals */
%macro rolstd_y(outvar=, invar=);
data COMPACTDATA3 (drop=_b1-_b5 _nc _i _mn _ss _nv);
  set COMPACTDATA3; by CUR;
  array _b{5} _b1-_b5;
  retain _b1-_b5 . _nc 0;
  if first.CUR then do; do _i=1 to 5; _b{_i}=.; end; _nc=0; end;
  _nc+1;
  _b{mod(_nc-1,5)+1} = &invar;
  _nv = min(_nc,5);
  if _nv >= 2 then do;
    _mn=0; do _i=1 to 5; if not missing(_b{_i}) then _mn+_b{_i}; end; _mn=_mn/_nv;
    _ss=0; do _i=1 to 5; if not missing(_b{_i}) then _ss+(_b{_i}-_mn)**2; end;
    &outvar=sqrt(_ss/(_nv-1));
  end; else &outvar=.;
run;
%mend;

%rolstd_y(outvar=STD1, invar=Y1);
%rolstd_y(outvar=STD2, invar=Y2);
%rolstd_y(outvar=STD3, invar=Y3);

DATA COMPACTDATA3;
  SET COMPACTDATA3;
  IF STD1=0 THEN STD1=.;
  IF STD2=0 THEN STD2=.;
  IF STD3=0 THEN STD3=.;
RUN;

DATA COMPACTDATA3;
  SET COMPACTDATA3;
  Z1=Y1/STD1;
  Z2=Y2/STD2;
  Z3=Y3/STD3;
RUN;

/* Momentum signal from paper Section 3.2 */
DATA COMPACTDATA3;
  SET COMPACTDATA3;
  U1=(Z1*EXP(-Z1*Z1/4))/0.89;
  U2=(Z2*EXP(-Z2*Z2/4))/0.89;
  U3=(Z3*EXP(-Z3*Z3/4))/0.89;
  MOM=(1/3)*(U1+U2+U3);
RUN;

/* Rank by momentum signal */
DATA COMPACTDATA3D; SET COMPACTDATA3; RUN;
PROC SORT DATA=CompactData3D OUT=CompactData4; BY NAME; RUN;
DATA COMPACTDATA4;
  SET COMPACTDATA4;
  IF MISSING(MOM)=1 THEN DELETE;
RUN;

proc rank data=CompactData4 out=Ranks_MOM_LOW;
  by NAME; var MOM; ranks LOW;
run;
proc rank data=CompactData4 DESCENDING out=Ranks_MOM_HIGH;
  by NAME; var MOM; ranks HIGH;
run;
proc sql;
  create table CompactData5 as
  select distinct a.*,b.HIGH
  from Ranks_MOM_LOW as a, Ranks_MOM_HIGH as b
  where a.NAME=b.NAME and a.YEAR=b.YEAR and a.QUARTER=b.QUARTER and a.CUR=b.CUR
  order by a.NAME,a.YEAR, a.QUARTER,a.CUR;
quit;

/* Cross-section portfolio */
DATA COMPACTDATA5;
  SET COMPACTDATA5;
  IF HIGH<2 THEN LONG=1;
  IF LOW<2 THEN LONG=0;
RUN;

DATA CROSS_PORT;
  SET COMPACTDATA5;
  IF MISSING(LONG)=1 THEN DELETE;
  IF LONG=1 THEN WT=(1/3);
  IF LONG=0 THEN WT=-(1/3);
  DROP STD1 STD2 STD3 MOVSTD63 L3 L4 L5 S2 S3 S4 X1 X2 X3 Y1 Y2 Y3 Z1 Z2 Z3 U1 U2 U3;
RUN;

data CROSS_PORT;
  set CROSS_PORT; by NAME;
  Retain SumRET;
  SumRET = sum(SumRET, WT*RET);
  if first.NAME=1 then SumRET=WT*RET;
run;

DATA CROSS_PORT1;
  SET CROSS_PORT; BY NAME;
  IF LAST.NAME=1 THEN RET1=SumRET;
  KEEP NAME RET1;
  IF MISSING(RET1)=1 THEN DELETE;
RUN;

/* Time-series portfolio */
DATA COMPACTDATA1_T;
  SET COMPACTDATA5;
  IF MOM>0 THEN LONG=1;
  IF MOM<0 THEN LONG=0;
RUN;

proc sql;
  create table COMPACTDATA1_TB as
  select distinct *,max(LOW)as MAXR
  from COMPACTDATA1_T
  group by NAME,YEAR,QUARTER
  order by NAME,YEAR,QUARTER;
quit;

DATA CROSS_PORT_MOM_T;
  SET COMPACTDATA1_TB;
  IF MISSING(LONG)=1 THEN DELETE;
  IF LONG=1 THEN WT=(1/MAXR);
  IF LONG=0 THEN WT=-(1/MAXR);
RUN;

data CROSS_PORT_MOM_T;
  set CROSS_PORT_MOM_T; by NAME;
  Retain SumRET;
  SumRET = sum(SumRET, WT*RET);
  if first.NAME=1 then SumRET=WT*RET;
run;

DATA CROSS_PORT_MOM_T1;
  SET CROSS_PORT_MOM_T; BY NAME;
  IF LAST.NAME=1 THEN RET1=SumRET;
  KEEP NAME RET1;
  IF MISSING(RET1)=1 THEN DELETE;
RUN;

title "Cross-Section Commodity Momentum Portfolio Returns";
proc print data=CROSS_PORT1;
  format NAME date9. RET1 8.6;
run;

title "Time-Series Commodity Momentum Portfolio Returns";
proc print data=CROSS_PORT_MOM_T1;
  format NAME date9. RET1 8.6;
run;
