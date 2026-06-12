/* Intentionally produces a sum that the validator will reject. */
data work.sales;
    input item $ amount;
    datalines;
apple  10
pear   20
;
run;

proc summary data=work.sales;
    var amount;
    output out=work.totals(drop=_type_ _freq_) sum=total_sales;
run;
