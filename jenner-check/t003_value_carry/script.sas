/* TS_VS_XS_VALUE_CARRY.sas - FX carry and value strategy
   Adapted from original: PROC IMPORT from Windows paths replaced with
   inline DATALINES (EUR/GBP/JPY, 30 quarterly observations for SPOT/FWD/CPI).
   Tests the carry (FWD premium) and value (PPP deviation) signal construction
   and both TS and XS portfolio implementations. */

/* SPOT data: EUR/USD, GBP/USD, USD/JPY daily spot rates
   Format: quarterly (one obs per quarter per currency after transpose) */
data WORK.SPOT;
  input NAME date9. EUR GBP JPY;
  format NAME date9.;
  datalines;
31MAR2000 1.0760 1.5780 102.50
30JUN2000 1.0380 1.5200 106.80
30SEP2000 0.8910 1.4700 108.60
31DEC2000 0.9400 1.4900 114.20
31MAR2001 0.8780 1.4200 125.20
30JUN2001 0.8550 1.4100 124.40
30SEP2001 0.9090 1.4700 119.50
31DEC2001 0.8910 1.4530 131.80
31MAR2002 0.8760 1.4260 132.80
30JUN2002 0.9850 1.4660 119.50
30SEP2002 0.9870 1.5610 121.40
31DEC2002 1.0490 1.6030 119.60
31MAR2003 1.0770 1.5780 118.20
30JUN2003 1.1460 1.6500 119.10
30SEP2003 1.1680 1.6600 111.30
31DEC2003 1.2610 1.7550 107.10
31MAR2004 1.2280 1.8380 104.20
30JUN2004 1.2140 1.8290 108.80
30SEP2004 1.2420 1.8180 110.90
31DEC2004 1.3620 1.9180 102.60
31MAR2005 1.2970 1.8890 107.20
30JUN2005 1.2090 1.7920 111.00
30SEP2005 1.2020 1.7650 113.20
31DEC2005 1.1840 1.7210 117.70
31MAR2006 1.2130 1.7370 117.20
30JUN2006 1.2730 1.8480 114.40
30SEP2006 1.2670 1.8750 118.00
31DEC2006 1.3200 1.9590 119.20
31MAR2007 1.3340 1.9680 117.80
30JUN2007 1.3510 2.0150 123.00
;
run;

/* FORWARD rates: 90-day FWD for each currency */
data WORK.FWD;
  input NAME date9. FEUR FGBP FJPY;
  format NAME date9.;
  datalines;
31MAR2000 1.0740 1.5760 102.30
30JUN2000 1.0360 1.5180 106.60
30SEP2000 0.8890 1.4680 108.40
31DEC2000 0.9380 1.4880 114.00
31MAR2001 0.8760 1.4180 125.00
30JUN2001 0.8530 1.4080 124.20
30SEP2001 0.9070 1.4680 119.30
31DEC2001 0.8890 1.4510 131.60
31MAR2002 0.8740 1.4240 132.60
30JUN2002 0.9830 1.4640 119.30
30SEP2002 0.9850 1.5590 121.20
31DEC2002 1.0470 1.6010 119.40
31MAR2003 1.0750 1.5760 118.00
30JUN2003 1.1440 1.6480 118.90
30SEP2003 1.1660 1.6580 111.10
31DEC2003 1.2590 1.7530 106.90
31MAR2004 1.2260 1.8360 104.00
30JUN2004 1.2120 1.8270 108.60
30SEP2004 1.2400 1.8160 110.70
31DEC2004 1.3600 1.9160 102.40
31MAR2005 1.2950 1.8870 107.00
30JUN2005 1.2070 1.7900 110.80
30SEP2005 1.2000 1.7630 113.00
31DEC2005 1.1820 1.7190 117.50
31MAR2006 1.2110 1.7350 117.00
30JUN2006 1.2710 1.8460 114.20
30SEP2006 1.2650 1.8730 117.80
31DEC2006 1.3180 1.9570 119.00
31MAR2007 1.3320 1.9660 117.60
30JUN2007 1.3490 2.0130 122.80
;
run;

/* CPI data: quarterly CPI index by currency (long format) */
data WORK.CPI;
  input YEAR QUARTER FEUR FGBP FJPY;
  datalines;
2000 1 96.1 93.2 100.0
2000 2 96.5 93.7 100.2
2000 3 97.0 94.2 100.1
2000 4 97.4 94.8 100.0
2001 1 97.8 95.3 99.9
2001 2 98.2 95.8 99.8
2001 3 98.7 96.3 99.7
2001 4 99.1 96.8 99.6
2002 1 99.5 97.4 99.5
2002 2 99.9 97.9 99.4
2002 3 100.4 98.5 99.3
2002 4 100.8 99.1 99.2
2003 1 101.3 99.7 99.1
2003 2 101.7 100.3 99.0
2003 3 102.2 100.9 98.9
2003 4 102.6 101.5 98.8
2004 1 103.1 102.1 98.7
2004 2 103.5 102.7 98.6
2004 3 104.0 103.3 98.5
2004 4 104.4 103.9 98.4
2005 1 104.9 104.5 98.3
2005 2 105.4 105.1 98.2
2005 3 105.9 105.7 98.1
2005 4 106.4 106.3 98.0
2006 1 106.9 107.0 97.9
2006 2 107.4 107.6 97.8
2006 3 107.9 108.3 97.7
2006 4 108.4 108.9 97.6
2007 1 108.9 109.6 97.5
2007 2 109.4 110.3 97.4
;
run;

/* US CPI for PPP computation */
data WORK.CPI_USD;
  input YEAR QUARTER CPI_USD;
  datalines;
2000 1 169.3
2000 2 171.5
2000 3 172.8
2000 4 174.0
2001 1 175.1
2001 2 177.1
2001 3 178.3
2001 4 176.7
2002 1 177.4
2002 2 179.7
2002 3 180.7
2002 4 181.5
2003 1 183.1
2003 2 183.7
2003 3 185.2
2003 4 185.4
2004 1 186.2
2004 2 188.0
2004 3 189.9
2004 4 191.0
2005 1 193.1
2005 2 194.4
2005 3 199.2
2005 4 197.6
2006 1 199.8
2006 2 202.9
2006 3 203.8
2006 4 201.8
2007 1 205.4
2007 2 207.9
;
run;

/* Transpose SPOT from wide to long */
PROC SORT DATA=WORK.SPOT; BY NAME; RUN;
proc transpose data=SPOT out=SPOT_NEW; by NAME; run;

DATA WORK.SPOT_NEW;
  SET WORK.SPOT_NEW;
  IF MISSING(COL1)=1 THEN DELETE;
  CUR=_NAME_;
  DROP _NAME_;
  YEAR=YEAR(NAME);
  QUARTER=QTR(NAME);
  format NAME date9. YEAR BEST12. QUARTER BEST12.;
RUN;

/* Transpose FWD from wide to long */
PROC SORT DATA=WORK.FWD; BY NAME; RUN;
proc transpose data=FWD out=FWD_NEW; by NAME; run;

DATA WORK.FWD_NEW;
  SET WORK.FWD_NEW;
  IF MISSING(COL1)=1 THEN DELETE;
  /* Strip leading 'F' from variable name to get currency code */
  CUR=substr(_NAME_,2,lengthn(_NAME_));
  DROP _NAME_;
  YEAR=YEAR(NAME);
  QUARTER=QTR(NAME);
  format NAME date9. YEAR BEST12. QUARTER BEST12.;
RUN;

/* Transpose CPI from wide to long */
proc transpose data=CPI out=CPI_NEW; by YEAR QUARTER; run;

DATA WORK.CPI_NEW;
  SET WORK.CPI_NEW;
  IF MISSING(COL1)=1 THEN DELETE;
  CUR=substr(_NAME_,2,lengthn(_NAME_));
  DROP _NAME_;
RUN;

/* Merge SPOT and FWD */
proc sql;
  create table CompactData as
  select distinct a.NAME,a.YEAR,a.QUARTER,a.CUR,a.COL1 as SPOT,b.COL1 as FWD
  from SPOT_NEW as a, FWD_NEW as b
  where a.NAME=b.NAME and a.YEAR=b.YEAR and a.QUARTER=b.QUARTER and a.CUR=b.CUR
  order by a.NAME,a.YEAR, a.QUARTER,a.CUR;
quit;

/* Assign 252-day ahead values (quarterly: use next period) */
PROC SORT DATA=CompactData; BY CUR NAME; RUN;
data CompactData1;
  set CompactData;
  by CUR;
run;

DATA COMPACTDATA1;
  SET COMPACTDATA1 end=finished;
  if not finished then do;
    pt = _N_ + 1;
    set COMPACTDATA1 (keep=FWD rename=(FWD=FWD1)) point=pt;
  end;
  else FWD1=.;
RUN;
DATA COMPACTDATA1;
  SET COMPACTDATA1 end=finished;
  if not finished then do;
    pt = _N_ + 1;
    set COMPACTDATA1 (keep=SPOT rename=(SPOT=SPOT1)) point=pt;
  end;
  else SPOT1=.;
RUN;

/* Filter to analysis period */
DATA COMPACTDATA1;
  SET COMPACTDATA1;
  BY CUR;
  IF NAME<="31Dec2006"d;
RUN;

/* Merge back to get CompactData2 */
proc sql;
  create table CompactData2 as
  select distinct a.*,b.FWD1,b.SPOT1
  from CompactData as a, CompactData1 as b
  where a.NAME=b.NAME and a.YEAR=b.YEAR and a.QUARTER=b.QUARTER and a.CUR=b.CUR
  order by a.NAME,a.YEAR, a.QUARTER,a.CUR;
quit;

/* Carry signal: annualised forward premium */
DATA COMPACTDATA2;
  SET COMPACTDATA2;
  CARRY=4*((SPOT/FWD)-1);
RUN;

/* Merge in CPI */
proc sql;
  create table CompactData3 as
  select distinct a.*,b.COL1 as CPI
  from CompactData2 as a, CPI_NEW as b
  where a.YEAR=b.YEAR and a.QUARTER=b.QUARTER and a.CUR=b.CUR
  order by a.NAME,a.YEAR, a.QUARTER,a.CUR;
quit;
proc sql;
  create table CompactData3 as
  select distinct a.*,b.CPI_USD
  from CompactData3 as a, CPI_USD as b
  where a.YEAR=b.YEAR and a.QUARTER=b.QUARTER
  order by a.NAME,a.YEAR, a.QUARTER,a.CUR;
quit;

/* Value signal: real spot rate deviation from annual mean */
DATA COMPACTDATA3;
  SET COMPACTDATA3;
  SPOTR=LOG(SPOT*(CPI/CPI_USD));
run;

proc sql;
  create table COMPACTDATA4 as
  select distinct YEAR,CUR,mean(SPOTR) as M_SPOTR
  from COMPACTDATA3
  group by YEAR,CUR
  order by YEAR,CUR;
quit;

proc sql;
  create table COMPACTDATA5 as
  select distinct a.*,b.M_SPOTR
  from COMPACTDATA3 as a,COMPACTDATA4 as B
  where a.YEAR=b.YEAR and a.CUR=b.CUR
  order by a.NAME,a.YEAR, a.QUARTER,a.CUR;
quit;

DATA COMPACTDATA5;
  SET COMPACTDATA5;
  VALUE=SPOTR-M_SPOTR;
RUN;

/* Rank by carry signal */
proc rank data=CompactData2 out=Ranks_CARRY_LOW;
  by NAME; var CARRY; ranks LOW;
run;
proc rank data=CompactData2 DESCENDING out=Ranks_CARRY_HIGH;
  by NAME; var CARRY; ranks HIGH;
run;

/* Rank by value signal */
proc rank data=CompactData5 out=Ranks_VALUE_LOW;
  by NAME; var VALUE; ranks LOW;
run;
proc rank data=CompactData5 DESCENDING out=Ranks_VALUE_HIGH;
  by NAME; var VALUE; ranks HIGH;
run;

/* Cross-section carry portfolio */
proc sql;
  create table CompactData1 as
  select distinct a.*,b.HIGH
  from Ranks_CARRY_LOW as a, Ranks_CARRY_HIGH as b
  where a.NAME=b.NAME and a.YEAR=b.YEAR and a.QUARTER=b.QUARTER and a.CUR=b.CUR
  order by a.NAME,a.YEAR, a.QUARTER,a.CUR;
quit;

DATA COMPACTDATA1;
  SET COMPACTDATA1;
  IF HIGH<2 THEN LONG=1;
  IF LOW<2 THEN LONG=0;
RUN;

DATA CROSS_PORT;
  SET COMPACTDATA1;
  IF MISSING(LONG)=1 THEN DELETE;
  IF LONG=1 THEN WT=(1/3);
  IF LONG=0 THEN WT=-(1/3);
RUN;

DATA CROSS_PORT;
  SET CROSS_PORT;
  RET=LOG(SPOT1/SPOT);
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

/* Cross-section value portfolio */
proc sql;
  create table CompactData5 as
  select distinct a.*,b.HIGH
  from Ranks_VALUE_LOW as a, Ranks_VALUE_HIGH as b
  where a.NAME=b.NAME and a.YEAR=b.YEAR and a.QUARTER=b.QUARTER and a.CUR=b.CUR
  order by a.NAME,a.YEAR, a.QUARTER,a.CUR;
quit;

DATA COMPACTDATA5;
  SET COMPACTDATA5;
  IF HIGH<2 THEN LONG=1;
  IF LOW<2 THEN LONG=0;
RUN;

DATA CROSS_PORT_VALUE;
  SET COMPACTDATA5;
  IF MISSING(LONG)=1 THEN DELETE;
  IF LONG=1 THEN WT=(1/3);
  IF LONG=0 THEN WT=-(1/3);
RUN;

DATA CROSS_PORT_VALUE;
  SET CROSS_PORT_VALUE;
  RET=LOG(SPOT1/SPOT);
RUN;

data CROSS_PORT_VALUE;
  set CROSS_PORT_VALUE; by NAME;
  Retain SumRET;
  SumRET = sum(SumRET, WT*RET);
  if first.NAME=1 then SumRET=WT*RET;
run;

DATA CROSS_PORT_VALUE1;
  SET CROSS_PORT_VALUE; BY NAME;
  IF LAST.NAME=1 THEN RET1=SumRET;
  KEEP NAME RET1;
  IF MISSING(RET1)=1 THEN DELETE;
RUN;

/* Time-series carry portfolio */
DATA COMPACTDATA1_T;
  SET COMPACTDATA1;
  IF CARRY>0 THEN LONG=1;
  IF CARRY<0 THEN LONG=0;
RUN;

proc sql;
  create table COMPACTDATA1_TB as
  select distinct *,max(LOW)as MAXR
  from COMPACTDATA1_T
  group by NAME,YEAR,QUARTER
  order by NAME,YEAR,QUARTER;
quit;

DATA CROSS_PORT_CARRY_T;
  SET COMPACTDATA1_TB;
  IF MISSING(LONG)=1 THEN DELETE;
  IF LONG=1 THEN WT=(1/MAXR);
  IF LONG=0 THEN WT=-(1/MAXR);
RUN;

DATA CROSS_PORT_CARRY_T;
  SET CROSS_PORT_CARRY_T;
  RET=LOG(SPOT1/SPOT);
RUN;

data CROSS_PORT_CARRY_T;
  set CROSS_PORT_CARRY_T; by NAME;
  Retain SumRET;
  SumRET = sum(SumRET, WT*RET);
  if first.NAME=1 then SumRET=WT*RET;
run;

DATA CROSS_PORT_CARRY_T1;
  SET CROSS_PORT_CARRY_T; BY NAME;
  IF LAST.NAME=1 THEN RET1=SumRET;
  KEEP NAME RET1;
  IF MISSING(RET1)=1 THEN DELETE;
RUN;

/* Time-series value portfolio */
DATA COMPACTDATA5_T;
  SET COMPACTDATA5;
  IF VALUE>0 THEN LONG=1;
  IF VALUE<0 THEN LONG=0;
RUN;

proc sql;
  create table COMPACTDATA5_TB as
  select distinct *,max(LOW)as MAXR
  from COMPACTDATA5_T
  group by NAME,YEAR,QUARTER
  order by NAME,YEAR,QUARTER;
quit;

DATA CROSS_PORT_VALUE_T;
  SET COMPACTDATA5_TB;
  IF MISSING(LONG)=1 THEN DELETE;
  IF LONG=1 THEN WT=(1/MAXR);
  IF LONG=0 THEN WT=-(1/MAXR);
RUN;

DATA CROSS_PORT_VALUE_T;
  SET CROSS_PORT_VALUE_T;
  RET=LOG(SPOT1/SPOT);
RUN;

data CROSS_PORT_VALUE_T;
  set CROSS_PORT_VALUE_T; by NAME;
  Retain SumRET;
  SumRET = sum(SumRET, WT*RET);
  if first.NAME=1 then SumRET=WT*RET;
run;

DATA CROSS_PORT_VALUE_T1;
  SET CROSS_PORT_VALUE_T; BY NAME;
  IF LAST.NAME=1 THEN RET1=SumRET;
  KEEP NAME RET1;
  IF MISSING(RET1)=1 THEN DELETE;
RUN;

/* Display all four portfolio return series */
title "Cross-Section Carry Portfolio Returns";
proc print data=CROSS_PORT1;
  format NAME date9. RET1 8.6;
run;

title "Cross-Section Value Portfolio Returns";
proc print data=CROSS_PORT_VALUE1;
  format NAME date9. RET1 8.6;
run;

title "Time-Series Carry Portfolio Returns";
proc print data=CROSS_PORT_CARRY_T1;
  format NAME date9. RET1 8.6;
run;

title "Time-Series Value Portfolio Returns";
proc print data=CROSS_PORT_VALUE_T1;
  format NAME date9. RET1 8.6;
run;
