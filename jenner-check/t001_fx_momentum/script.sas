/* TS_VS_XS_Momentum.sas - FX time-series vs cross-section momentum
   Adapted from original: hardcoded PROC IMPORT replaced with
   inline DATALINES (3 FX pairs, 30 daily observations each).
   EWMA computed via DATA step retain with separate accumulator to avoid
   warmup contamination; rolling std via circular buffer array.
   All three signal pairs (short vs long EWMA) are computed in one pass. */

/* Mock SPOT data: EUR/USD, GBP/USD, USD/JPY daily prices */
data WORK.SPOT;
  input NAME date9. EUR GBP JPY;
  format NAME date9.;
  datalines;
04JAN2010 1.3500 1.5800 92.00
05JAN2010 1.3489 1.5785 91.94
06JAN2010 1.3547 1.5775 91.11
07JAN2010 1.3574 1.5751 90.99
08JAN2010 1.3584 1.5775 91.63
11JAN2010 1.3639 1.5787 91.22
12JAN2010 1.3557 1.5812 91.94
13JAN2010 1.3561 1.5803 92.23
14JAN2010 1.3444 1.5775 92.50
15JAN2010 1.3515 1.5754 92.71
18JAN2010 1.3536 1.5830 92.09
19JAN2010 1.3583 1.5688 90.65
20JAN2010 1.3534 1.5603 91.13
21JAN2010 1.3589 1.5491 91.59
22JAN2010 1.3508 1.5485 91.43
25JAN2010 1.3518 1.5563 91.78
26JAN2010 1.3547 1.5625 92.04
27JAN2010 1.3497 1.5559 91.78
28JAN2010 1.3538 1.5538 93.07
29JAN2010 1.3472 1.5437 93.50
01FEB2010 1.3588 1.5486 93.97
02FEB2010 1.3706 1.5478 93.17
03FEB2010 1.3663 1.5569 92.36
04FEB2010 1.3666 1.5594 92.18
05FEB2010 1.3726 1.5650 93.48
08FEB2010 1.3778 1.5594 93.16
09FEB2010 1.3710 1.5685 92.84
10FEB2010 1.3705 1.5758 92.44
11FEB2010 1.3682 1.5586 91.84
12FEB2010 1.3636 1.5626 92.49
;
run;

/* Transpose SPOT from wide to long */
PROC SORT DATA=WORK.SPOT; BY NAME; RUN;
proc transpose data=SPOT out=SPOT_NEW; by NAME; run;

DATA WORK.SPOT_NEW;
  SET WORK.SPOT_NEW;
  IF MISSING(COL1)=1 THEN DELETE;
  /* _NAME_ holds the variable name (currency code) from the wide dataset */
  CUR=_NAME_;
  DROP _NAME_;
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
  else SPOT1 = .;
RUN;
DATA SPOT_NEW;
  SET SPOT_NEW; BY CUR;
  IF LAST.CUR=1 THEN SPOT1=.;
  RET=LOG(SPOT1/COL1);
  RET2=RET*RET;
RUN;

/* Compute all six EWMA signals in one data step.
   Pattern: separate _acc retain for each series so warmup
   suppression does not poison the accumulator.
   Short signals [S2,S3,S4] and long signals [L3,L4,L5].
   (Scaled-down analogs of the paper's [S8,S16,S32] vs [L24,L48,L96].) */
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
  /* Expose values only after warmup period (order+1 obs) */
  if _nc > 2 then S2=_a_s2; else S2=.;
  if _nc > 3 then S3=_a_s3; else S3=.;
  if _nc > 4 then S4=_a_s4; else S4=.;
  if _nc > 3 then L3=_a_l3; else L3=.;
  if _nc > 4 then L4=_a_l4; else L4=.;
  if _nc > 5 then L5=_a_l5; else L5=.;
run;

/* EWMA difference signals (mirrors paper's X1=S8-L24, X2=S16-L48, X3=S32-L96) */
DATA COMPACTDATA3;
  SET COMPACTDATA3;
  X1=S2-L3;
  X2=S3-L4;
  X3=S4-L5;
RUN;

/* 5-obs rolling std dev for volatility scaling
   (represents the paper's 63-day MOVSTD63) */
data COMPACTDATA3
  (drop=_b1-_b5 _nc _i _mn _ss _nv);
  set COMPACTDATA3; by CUR;
  array _b{5} _b1-_b5;
  retain _b1-_b5 . _nc 0;
  if first.CUR then do;
    do _i=1 to 5; _b{_i}=.; end; _nc=0;
  end;
  _nc+1;
  _b{mod(_nc-1,5)+1} = COL1;
  _nv = min(_nc,5);
  if _nv >= 2 then do;
    _mn=0;
    do _i=1 to 5; if not missing(_b{_i}) then _mn+_b{_i}; end;
    _mn=_mn/_nv;
    _ss=0;
    do _i=1 to 5; if not missing(_b{_i}) then _ss+(_b{_i}-_mn)**2; end;
    MOVSTD63=sqrt(_ss/(_nv-1));
  end;
  else MOVSTD63=.;
run;

DATA COMPACTDATA3;
  SET COMPACTDATA3;
  IF MOVSTD63=0 THEN MOVSTD63=.;
  Y1=X1/MOVSTD63;
  Y2=X2/MOVSTD63;
  Y3=X3/MOVSTD63;
RUN;

/* 5-obs rolling std dev of Y signals for normalisation */
%macro rolstd_y(outvar=, invar=);
data COMPACTDATA3
  (drop=_b1-_b5 _nc _i _mn _ss _nv);
  set COMPACTDATA3; by CUR;
  array _b{5} _b1-_b5;
  retain _b1-_b5 . _nc 0;
  if first.CUR then do;
    do _i=1 to 5; _b{_i}=.; end; _nc=0;
  end;
  _nc+1;
  _b{mod(_nc-1,5)+1} = &invar;
  _nv = min(_nc,5);
  if _nv >= 2 then do;
    _mn=0;
    do _i=1 to 5; if not missing(_b{_i}) then _mn+_b{_i}; end;
    _mn=_mn/_nv;
    _ss=0;
    do _i=1 to 5; if not missing(_b{_i}) then _ss+(_b{_i}-_mn)**2; end;
    &outvar=sqrt(_ss/(_nv-1));
  end;
  else &outvar=.;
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

/* Momentum signal: non-linear transform from paper Section 3.2 */
DATA COMPACTDATA3;
  SET COMPACTDATA3;
  U1=(Z1*EXP(-Z1*Z1/4))/0.89;
  U2=(Z2*EXP(-Z2*Z2/4))/0.89;
  U3=(Z3*EXP(-Z3*Z3/4))/0.89;
  MOM=(1/3)*(U1+U2+U3);
RUN;

/* Rank currencies by momentum signal each date */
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

/* Cross-section portfolio: top-ranked long, bottom-ranked short */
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

/* Time-series portfolio: long if MOM>0, short otherwise */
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

/* Display portfolio returns */
title "Cross-Section FX Momentum Portfolio Returns";
proc print data=CROSS_PORT1;
  format NAME date9. RET1 8.6;
run;

title "Time-Series FX Momentum Portfolio Returns";
proc print data=CROSS_PORT_MOM_T1;
  format NAME date9. RET1 8.6;
run;
