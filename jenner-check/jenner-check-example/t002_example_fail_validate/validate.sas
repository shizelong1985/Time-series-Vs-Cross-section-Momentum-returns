/* Validator expects 60 but the script only sums to 30. Should report fail.
 *
 * Same Jenner-portable shape as t001: PROC SQL INTO + plain DATA step. */
proc sql noprint;
    select total_sales into :actual_total trimmed from work.totals;
quit;

data work.jc_validation;
    length status $8 message $256;
    if &actual_total = 60 then do;
        status  = "pass";
        message = "total_sales=&actual_total";
    end; else do;
        status  = "fail";
        message = "expected 60, got &actual_total";
    end;
    keep status message;
    output;
    stop;
run;
