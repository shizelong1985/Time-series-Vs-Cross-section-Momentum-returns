/* Validator: expected total is 60.
 *
 * IMPLEMENTATION NOTE: We pull the value into a macro var with PROC SQL
 * INTO before composing work.jc_validation. That two-step shape works
 * both in real SAS and in Jenner (Jenner currently mishandles the
 * "data X; set Y; if … then output; stop;" idiom — see runner README).
 */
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
