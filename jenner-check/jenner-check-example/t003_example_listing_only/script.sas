/* No validate.sas — the runner should record status="no_validator" and
 * still produce an actual.lst we could diff against expected/listing.txt. */
data _null_;
    put "Hello from Jenner compatibility test t003.";
run;
