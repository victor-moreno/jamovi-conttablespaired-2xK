# Smoke test, run by tools/install.sh right after installing the module into
# jamovi desktop and/or the docker container (the runner has put jamovi's
# libraries and the installed module on .libPaths() and attached it).
# Moved here from the docker target of the previous install.sh; the full
# testthat suite it also ran in the container is run by tests/ instead.

# classic paired-survey example: chi2=17.36, OR=150/86=1.744
dat <- data.frame(
    s1 = factor(c("Approve","Approve","Disapprove","Disapprove"), c("Approve","Disapprove")),
    s2 = factor(c("Approve","Disapprove","Approve","Disapprove"), c("Approve","Disapprove")),
    n  = c(794, 150, 86, 570))

r <- conttablespaired2xK::contTablesPaired(data=dat, rows="s1", cols="s2", counts="n")

or <- r$odds$asDF
stopifnot(isTRUE(all.equal(or[["v[o]"]][1], 150/86)))
cat(sprintf("   paired odds-ratio smoke test passed (OR = %.3f)\n", or[["v[o]"]][1]))
