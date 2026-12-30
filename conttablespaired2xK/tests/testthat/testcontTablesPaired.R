testthat::context('contTablesPaired')

testthat::test_that('fully-default options (a fresh user opening the analysis) do not error', {

    # symmetry/margHom/agreement/kappa all default to FALSE, so the
    # Agreement table ends up with zero visible columns -- confirmed this
    # makes jmvcore's Table$asDF() error ("invalid 'row.names' length"),
    # but that only happens if something explicitly calls asDF() on an
    # entirely-invisible table (an R-scripting-API edge case); the actual
    # rendering path (print(), which is what a real jamovi session and the
    # a.yaml usage example both exercise) is unaffected. Guard against that
    # specific asDF() trap regressing unnoticed, and confirm print() itself
    # is always safe regardless of which measures are toggled off.
    dat <- data.frame(
        s1 = factor(c('Approve', 'Approve', 'Disapprove', 'Disapprove'), c('Approve', 'Disapprove')),
        s2 = factor(c('Approve', 'Disapprove', 'Approve', 'Disapprove'), c('Approve', 'Disapprove')),
        n  = c(794, 150, 86, 570))

    r <- conttablespaired2xK::contTablesPaired(data=dat, rows='s1', cols='s2', counts='n')
    testthat::expect_output(print(r), 'McNemar')
    testthat::expect_error(r$agree$asDF, "invalid 'row.names' length")
})

testthat::test_that('2x2 tests, comparative measures and agreement match oracle values', {

    # classic paired-survey example (1st survey x 2nd survey), used as the
    # worked example in the .a.yaml docs: chi2=17.4 (uncorrected), 16.8
    # (corrected) -- cross-checked directly against base R stats::mcnemar.test,
    # stats::binom.test, and exact2x2::exact2x2(paired=TRUE)
    dat <- data.frame(
        s1 = factor(c('Approve', 'Approve', 'Disapprove', 'Disapprove'), c('Approve', 'Disapprove')),
        s2 = factor(c('Approve', 'Disapprove', 'Approve', 'Disapprove'), c('Approve', 'Disapprove')),
        n  = c(794, 150, 86, 570))

    r <- conttablespaired2xK::contTablesPaired(
        data=dat, rows='s1', cols='s2', counts='n',
        chiSq=TRUE, chiSqCorr=TRUE, exactBinom=TRUE,
        symmetry=TRUE, margHom=TRUE,
        oddsRatio=TRUE, oddsExact=TRUE, diffProp=TRUE,
        agreement=TRUE, kappa=TRUE)

    freqs <- r$freqs$asDF
    testthat::expect_equal(freqs[['.total[count]']], c(944, 656, 1600))
    testthat::expect_equal(unname(unlist(freqs[3, c('1[count]', '2[count]')])), c(880, 720))

    test <- r$test$asDF
    testthat::expect_equal(test[['value[mcn]']], 17.355932, tolerance=1e-5)
    testthat::expect_equal(test[['df[mcn]']], 1)
    testthat::expect_equal(test[['value[cor]']], 16.817797, tolerance=1e-5)
    testthat::expect_equal(test[['p[bin]']], 3.715936e-05, tolerance=1e-6)
    # Bowker's test and Stuart-Maxwell are generalizations of McNemar's
    # chi-square, so for a genuine 2x2 table they must reduce to (be
    # numerically identical to) the same uncorrected chi-square value
    testthat::expect_equal(test[['value[bow]']], 17.355932, tolerance=1e-5)
    testthat::expect_equal(test[['df[bow]']], 1)
    testthat::expect_equal(test[['value[sm]']], 17.355932, tolerance=1e-5)
    testthat::expect_equal(test[['df[sm]']], 1)
    testthat::expect_equal(test[['value[n]']], 1600)

    odds <- r$odds$asDF
    testthat::expect_equal(odds[['v[o]']], 150 / 86, tolerance=1e-9)
    testthat::expect_equal(odds[['cil[o]']], 1.338017, tolerance=1e-5)
    testthat::expect_equal(odds[['ciu[o]']], 2.273653, tolerance=1e-5)
    testthat::expect_equal(odds[['v[oe]']], 1.744186, tolerance=1e-5)
    testthat::expect_equal(odds[['cil[oe]']], 1.329228, tolerance=1e-5)
    testthat::expect_equal(odds[['ciu[oe]']], 2.300979, tolerance=1e-5)
    testthat::expect_equal(odds[['v[dp]']], (150 - 86) / 1600, tolerance=1e-9)

    agree <- r$agree$asDF
    testthat::expect_equal(agree[['v[obs]']], (794 + 570) / 1600, tolerance=1e-9)
    testthat::expect_equal(agree[['cil[obs]']], 0.8342807, tolerance=1e-5)
    testthat::expect_equal(agree[['ciu[obs]']], 0.8690307, tolerance=1e-5)
    testthat::expect_equal(agree[['v[kap]']], 0.6995927, tolerance=1e-5)
    testthat::expect_equal(agree[['cil[kap]']], 0.6643542, tolerance=1e-5)
    testthat::expect_equal(agree[['ciu[kap]']], 0.7348312, tolerance=1e-5)
})

testthat::test_that('marginal percentages are blank on interior cells, populated on the totals', {

    dat <- data.frame(
        s1 = factor(c('Approve', 'Approve', 'Disapprove', 'Disapprove'), c('Approve', 'Disapprove')),
        s2 = factor(c('Approve', 'Disapprove', 'Approve', 'Disapprove'), c('Approve', 'Disapprove')),
        n  = c(794, 150, 86, 570))

    r <- conttablespaired2xK::contTablesPaired(data=dat, rows='s1', cols='s2', counts='n', pcMarg=TRUE)
    freqs <- r$freqs$asDF

    testthat::expect_true(all(is.na(freqs[['1[pcMarg]']][1:2])))
    testthat::expect_true(all(is.na(freqs[['2[pcMarg]']][1:2])))
    testthat::expect_equal(freqs[['.total[pcMarg]']][1:2], c(944 / 1600, 656 / 1600))
    testthat::expect_equal(unname(unlist(freqs[3, c('1[pcMarg]', '2[pcMarg]')])), c(880 / 1600, 720 / 1600))
})

testthat::test_that('the Total column shows % for pcRow/pcCol, matching conttables2xK', {

    # the original contTablesPaired only ever put a count in the Total
    # column, never a percentage, even with pcRow/pcCol on -- conttables2xK
    # (independent samples) does show one there (trivially 1 under pcRow,
    # and the row's marginal share of N under pcCol); replicate that here

    dat <- data.frame(
        s1 = factor(c('Approve', 'Approve', 'Disapprove', 'Disapprove'), c('Approve', 'Disapprove')),
        s2 = factor(c('Approve', 'Disapprove', 'Approve', 'Disapprove'), c('Approve', 'Disapprove')),
        n  = c(794, 150, 86, 570))

    r <- conttablespaired2xK::contTablesPaired(data=dat, rows='s1', cols='s2', counts='n', pcRow=TRUE, pcCol=TRUE)
    freqs <- r$freqs$asDF

    testthat::expect_equal(freqs[['.total[pcRow]']], c(1, 1, 1))
    testthat::expect_equal(freqs[['.total[pcCol]']], c(944 / 1600, 656 / 1600, 1))
})

testthat::test_that('RxR tables get Bowker/Stuart-Maxwell and kappa, not OR/DP', {

    # cross-checked against DescTools::StuartMaxwellTest (chi-sq=0.31718,
    # df=2, p=0.8533) and stats::mcnemar.test (chi-sq=0.38803, df=3,
    # p=0.9427, which for R>2 IS Bowker's test of symmetry)
    mat3 <- matrix(c(20, 5, 3, 4, 25, 6, 2, 7, 15), nrow=3, byrow=TRUE)
    lv <- c('A', 'B', 'C')
    dat <- data.frame(
        r1 = factor(rep(lv, each=3), lv),
        r2 = factor(rep(lv, times=3), lv),
        n  = as.vector(t(mat3)))

    r <- conttablespaired2xK::contTablesPaired(
        data=dat, rows='r1', cols='r2', counts='n',
        symmetry=TRUE, margHom=TRUE, oddsRatio=TRUE, diffProp=TRUE,
        agreement=TRUE, kappa=TRUE, kappaWeighted=TRUE)

    test <- r$test$asDF
    testthat::expect_equal(test[['value[bow]']], 0.38803088, tolerance=1e-5)
    testthat::expect_equal(test[['df[bow]']], 3)
    testthat::expect_equal(test[['value[sm]']], 0.3171806, tolerance=1e-5)
    testthat::expect_equal(test[['df[sm]']], 2)

    odds <- r$odds$asDF
    testthat::expect_true(is.nan(odds[['v[o]']]))
    testthat::expect_true(is.nan(odds[['v[dp]']]))

    agree <- r$agree$asDF
    testthat::expect_equal(agree[['v[obs]']], 60 / 87, tolerance=1e-9)
    testthat::expect_equal(agree[['cil[obs]']], 0.5861618, tolerance=1e-5)
    testthat::expect_equal(agree[['ciu[obs]']], 0.7771084, tolerance=1e-5)

    # oracle: vcd::Kappa(mat3)$Weighted, confint(..., level=0.95)['Weighted', ]
    # (vcd's default "Equal-Spacing" weighting IS linear-weights kappa)
    testthat::expect_equal(agree[['v[wkap]']], 0.5556951, tolerance=1e-5)
    testthat::expect_equal(agree[['cil[wkap]']], 0.4055421, tolerance=1e-5)
    testthat::expect_equal(agree[['ciu[wkap]']], 0.7058528, tolerance=1e-5)
})

testthat::test_that('weighted kappa is unavailable for a 2x2 table (identical to unweighted)', {

    dat <- data.frame(
        s1 = factor(c('Approve', 'Approve', 'Disapprove', 'Disapprove'), c('Approve', 'Disapprove')),
        s2 = factor(c('Approve', 'Disapprove', 'Approve', 'Disapprove'), c('Approve', 'Disapprove')),
        n  = c(794, 150, 86, 570))

    r <- conttablespaired2xK::contTablesPaired(
        data=dat, rows='s1', cols='s2', counts='n', kappaWeighted=TRUE)

    agree <- r$agree$asDF
    testthat::expect_true(is.nan(agree[['v[wkap]']]))
})

testthat::test_that('a non-square table degrades gracefully (no error, NaN + footnotes)', {

    dat <- data.frame(
        r1 = factor(c('A', 'A', 'B', 'B', 'C', 'C'), c('A', 'B', 'C')),
        r2 = factor(c('X', 'Y', 'X', 'Y', 'X', 'Y'), c('X', 'Y')),
        n  = c(10, 5, 3, 12, 7, 8))

    r <- conttablespaired2xK::contTablesPaired(
        data=dat, rows='r1', cols='r2', counts='n',
        symmetry=TRUE, agreement=TRUE, kappa=TRUE)

    test <- r$test$asDF
    testthat::expect_true(is.nan(test[['value[mcn]']]))
    testthat::expect_true(is.nan(test[['value[bow]']]))
    testthat::expect_equal(test[['value[n]']], 45)

    agree <- r$agree$asDF
    testthat::expect_true(is.nan(agree[['v[obs]']]))
})

paired <- function(mat, rowLevels, colLevels, ...) {
    data <- data.frame(
        before = factor(rep(rowLevels, times=length(colLevels)), rowLevels),
        after = factor(rep(colLevels, each=length(rowLevels)), colLevels),
        n = as.vector(mat))
    conttablespaired2xK::contTablesPaired(
        data=data, rows='before', cols='after', counts='n',
        symmetry=TRUE, margHom=TRUE, agreement=TRUE, kappa=TRUE, ...)
}

testthat::test_that('categories are paired by name, whatever order they are in', {

    mat <- matrix(c(40, 5, 20, 35), 2)
    same <- paired(mat, c('no', 'yes'), c('no', 'yes'))
    swapped <- paired(mat[, 2:1], c('no', 'yes'), c('yes', 'no'))
    for (table in c('freqs', 'test', 'odds', 'agree'))
        testthat::expect_equal(swapped[[table]]$asDF, same[[table]]$asDF)
    testthat::expect_equal(same$test$asDF[['value[mcn]']], 9)
})

testthat::test_that('categories with other names are still paired by position, and it says so', {

    mat <- matrix(c(40, 5, 20, 35), 2)
    r <- paired(mat, c('no', 'yes'), c('neg', 'pos'))
    testthat::expect_equal(r$test$asDF[['value[mcn]']], 9)
    testthat::expect_output(print(r), 'paired by position')
})

testthat::test_that('a category seen on one occasion only keeps the table square', {

    mat <- matrix(c(20, 2, 3, 5, 15, 9), 3)
    r <- paired(mat, c('a', 'b', 'c'), c('a', 'b'))
    full <- paired(cbind(mat, 0), c('a', 'b', 'c'), c('a', 'b', 'c'))
    testthat::expect_equal(r$test$asDF, full$test$asDF)
    testthat::expect_equal(r$agree$asDF, full$agree$asDF)
    testthat::expect_equal(r$test$asDF[['value[bow]']], 9 / 7 + 3 + 9)
    testthat::expect_equal(r$agree$asDF[['v[obs]']], 35 / 54)
})

testthat::test_that('Bowker leaves out pairs of categories without changes', {

    mat <- matrix(c(20, 2, 0, 5, 15, 9, 0, 6, 18), 3)
    test <- paired(mat, c('a', 'b', 'c'), c('a', 'b', 'c'))$test$asDF
    testthat::expect_equal(test[['value[bow]']], 9 / 7 + 9 / 15)
    testthat::expect_equal(test[['df[bow]']], 2)
})

testthat::test_that('Stuart-Maxwell leaves out categories nobody moved in or out of', {

    # the third category unused, then used but without changes
    for (n in c(0, 7)) {
        mat <- rbind(cbind(matrix(c(40, 5, 20, 35), 2), 0), c(0, 0, n))
        test <- paired(mat, c('a', 'b', 'c'), c('a', 'b', 'c'))$test$asDF
        testthat::expect_equal(test[['value[sm]']], 9)
        testthat::expect_equal(test[['df[sm]']], 1)
    }

    # changes only within two separate pairs: the sum of two McNemar tests
    mat <- matrix(0, 4, 4)
    mat[1:2, 1:2] <- c(40, 5, 20, 35)
    mat[3:4, 3:4] <- c(10, 3, 9, 12)
    test <- paired(mat, letters[1:4], letters[1:4])$test$asDF
    testthat::expect_equal(test[['value[sm]']], 9 + 3)
    testthat::expect_equal(test[['df[sm]']], 2)
})

testthat::test_that('the footnote on few discordant pairs gives their number', {

    r <- paired(matrix(c(40, 3, 4, 35), 2), c('no', 'yes'), c('no', 'yes'))
    testthat::expect_output(print(r$test), 'Few discordant pairs \\(7\\)')
})
