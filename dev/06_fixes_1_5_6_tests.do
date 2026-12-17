*! Regression tests for the 1.5.6 fixes: basewt() with manualtargets(),
*! units of e(lambdas), targets(2) with many distinct values.
*!
*! Every check is an assert. Success is the line "ALL 1.5.6 TESTS PASSED" at
*! the end of the log. Run from the repo root:
*!   /Applications/Stata/StataMP.app/Contents/MacOS/stata-mp -b do dev/06_fixes_1_5_6_tests.do

clear all
set more off
adopath ++ "`c(pwd)'/e"
which ebalance

* ---------- 1: canonical example as in dev/baseline_1.5.3.txt ----------
use "c/cps1re74.dta", clear
ebalance treat age educ black, tar(1) gen(w)
assert reldif(e(maxdiff), 0.0003638677) < 1e-8
quietly summarize w if treat == 0
assert reldif(r(max), 0.9179355547) < 1e-8
assert reldif(r(sd),  0.0462624973) < 1e-8

* ---------- 2: basewt() with manualtargets() ----------
* The solution has the form w = basewt * exp(a + x*lambda), so ln(w/basewt)
* must be linear in the covariates, with slopes e(lambdas). (Tolerances of
* 1e-6 because the command stores base weights in single precision.)
clear
set seed 1
set obs 500
generate double x1 = rnormal()
generate double x2 = rnormal(10, 2)
generate byte b = runiform() < .4
generate double bw = cond(b == 1, 5, 1) * (1 + runiform())
ebalance x1 x2 b, manualtargets(.2 10.5 .5) basewt(bw) gen(w_bw) tol(1e-8)
matrix L = e(lambdas)
matrix P = e(preBal)
quietly summarize x1 [aweight = bw]
assert reldif(P[1,1], r(mean)) < 1e-6
foreach v in "x1 .2" "x2 10.5" "b .5" {
	gettoken x target : v
	quietly summarize `x' [aweight = w_bw]
	assert reldif(r(mean), `target') < 1e-6
}
generate double lr = ln(w_bw / bw) - L[1,1]*x1 - L[2,1]*x2 - L[3,1]*b
quietly summarize lr
assert r(sd) < 1e-6
quietly summarize w_bw
assert reldif(r(sum), 500) < 1e-8
* equal base weights give the same answer as no base weights
generate one = 1
ebalance x1 x2 b, manualtargets(.2 10.5 .5) basewt(one) gen(w_one)
ebalance x1 x2 b, manualtargets(.2 10.5 .5) gen(w_none)
assert reldif(w_one, w_none) < 1e-12
assert _N == 500
* observations without a base weight get no weight
replace bw = . in 1/10
ebalance x1 x2 b, manualtargets(.2 10.5 .5) basewt(bw) gen(w_mis)
assert missing(w_mis) == (_n <= 10)

* ---------- 3: e(lambdas) reproduce two-group weights ----------
clear
set seed 2
set obs 1000
generate double x1 = rnormal()
generate double x2 = rnormal(50, 8)
generate double x3 = rnormal(0, .01) + .02
generate byte t = runiform() < invlogit(-1 + .5*x1 + .02*(x2 - 50))
generate double bw = 1 + runiform()
ebalance t x1 x2 x3, basewt(bw) gen(w) tol(1e-8)
matrix L = e(lambdas)
generate double lr = ln(w / bw) - L[1,1]*x1 - L[2,1]*x2 - L[3,1]*x3 if t == 0
quietly summarize lr
assert r(sd) < 1e-6

* ---------- 4: higher moments ----------
* 20,000 distinct values: more rows than -tabulate- allows
clear
set seed 3
set obs 60000
generate double x = rnormal()
generate byte d = runiform() < .5
generate byte t = runiform() < invlogit(-.5 + .3*x + .2*d)
ebalance t x d, targets(2) gen(w) tol(1e-6)
quietly summarize x if t == 1
local v = r(Var)
quietly summarize x [aweight = w] if t == 0
assert reldif(r(Var), `v') < 1e-5
* the binary covariate gets a first-moment constraint only
assert rowsof(e(lambdas)) == 3
* covariates with exactly three values still get higher-order constraints
keep in 1/3000
generate byte k = floor(3 * runiform())
ebalance t k d, targets(2) gen(w3)
assert rowsof(e(lambdas)) == 3

display as result "ALL 1.5.6 TESTS PASSED"
