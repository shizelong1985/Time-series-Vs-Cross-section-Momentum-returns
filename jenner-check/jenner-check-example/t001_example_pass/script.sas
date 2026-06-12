/* Example test: sum a column, check the total */
data work.sales;
    input item $ amount;
    datalines;
apple  10
pear   20
plum   30
;
run;

proc summary data=work.sales;
    var amount;
    output out=work.totals(drop=_type_ _freq_) sum=total_sales;
run;
