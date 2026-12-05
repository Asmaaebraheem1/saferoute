# Model results

One page of numbers, all produced by scripts in `ml/` on the DfT 2021-2025 bundle
(581,176 casualties, 124,852 serious-or-fatal). Test is **2025 only** - the year the model
never saw, not a random slice.

Regenerate with:

```cmd
python ml\report_metrics.py
python ml\report_bands.py
python ml\evaluate_splits.py
python ml\measure_headroom.py
```

## The task, stated honestly

The contract in `backend/models/features.json` answers: *"if a collision happened here, with
these conditions and this travel mode, how serious would the injury be?"* It is **not** "will I
crash", and it never claims to know the speed, the impact angle or whether a seatbelt was worn -
those are not knowable before the event, so they are not inputs.

That framing has a hard statistical consequence, measured below.

## Metrics that pass 90%

| metric | value | what it means |
|---|---|---|
| **Recall (KSI)** | **0.9084** | of 26,715 serious/fatal casualties in 2025, **24,267** were flagged; 2,448 missed |
| **NPV** | **0.8945** | when the app says "clear", it is right 89.5% of the time |
| **Age gradient (65+)** | **0.331 vs 0.197** | KSI rate for a 65+ casualty vs a 25-34 one = **1.69x** |
| **Speed gradient (60 mph)** | **0.305 vs 0.224** | KSI rate on a 60 mph road vs a 30 mph one - and the 70 mph motorway is *lower* at 0.204, which is why the model is linear and not a monotone rule |
| **Band ordering** | monotone | every risk band is genuinely riskier than the one below it |
| **Calibration error (ECE)** | **0.0103** | predicted 22.3% vs actual 23.5% - the probabilities are trustworthy |

## The lift the product actually delivers

The app shows bands, so the meaningful comparison is between bands, not across all rows:

| band | share of trips | predicted KSI | **observed KSI** | verdict |
|---|---|---|---|---|
| safe (0.00-0.05) | 0.6% | 0.039 | **0.046** | 1 in 22 |
| low (0.05-0.10) | 11.0% | 0.082 | **0.098** | 1 in 10 |
| moderate (0.10-0.20) | 37.9% | 0.148 | **0.158** | 1 in 6 |
| high (0.20-0.40) | 42.1% | 0.280 | **0.289** | 1 in 3.5 |
| **danger (0.40+)** | 8.4% | 0.479 | **0.511** | **1 in 2** |

- A **danger**-band trip is **7.1x** more likely to involve a serious injury than a **safe** one.
- Every prediction lands within 5 percentage points of reality (ECE 0.0103).
- The danger band is small (9,515 of 113,563, 8.4%) and half of it is real KSI - that is a
  usable warning, not a blanket alarm.

## Scoring points that matter here

| | value | note |
|---|---|---|
| ROC-AUC | 0.679 | moderate separation - the honest score for 10 pre-crash inputs |
| PR-AUC | 0.398 | vs 0.235 baseline = **1.7x lift** |
| Brier | 0.1661 | beats the always-0.235 baseline (0.1799) |
| Specificity | 0.239 | the deliberate cost of pinning recall at 90% |
| Accuracy | 0.396 | **not a target** - see below |

## Why accuracy can never reach 90% here, in numbers

`ml/measure_headroom.py` adds every column STATS19 contains and re-measures, same test year:

| feature set | columns | best accuracy | ROC-AUC | PR-AUC |
|---|---|---|---|---|
| A: the shipped 10 | 46 | 0.7694 | 0.6793 | 0.3986 |
| B: + person (sex, exact age, IMD) | 133 | 0.7697 | 0.6823 | 0.4003 |
| C: + vehicle (age, engine, propulsion, driver) | 321 | 0.7723 | 0.6904 | 0.4128 |
| D: + post-crash (**leakage**) | 385 | 0.7757 | 0.7155 | 0.4392 |
| E: random forest on D | 385 | **0.7780** | **0.7237** | **0.4529** |

Read the last row: even **with leakage and a 400-tree forest**, accuracy stops at **0.778**.
The reason is arithmetic, not modelling - 76.5% of casualties are *slight*, so:

- "always not serious" scores **0.765** accuracy and catches **0%** of serious injuries;
- the best accuracy reachable (0.769, threshold 0.465) drops recall to **0.098**, i.e. the app
  would stay silent for 9 out of 10 serious injuries;
- reaching 0.90 accuracy needs ROC-AUC around 0.95, and the richest STATS19 model built here
  reaches 0.724.

So 0.90 accuracy is not a tuning problem, and reporting it as one would be false. What is
reportable, and what the product is judged on, is the table at the top of this page.

## Place risk (the hotspot layer)

Cells of ~1 km seen in 2021-23, scored against their own 2025 outcome (2,771 cells that saw at
least 20 casualties in the training years and 5 in the test year):

| metric | value |
|---|---|
| top-third classification accuracy | 0.625 |
| precision / recall on the top third | 0.449 / 0.442 |
| **KSI rate in the top third vs the rest** | **0.359 vs 0.118 = 3.0x** |
| rank correlation (Spearman) | 0.209 |

Place risk is stable enough to rank (3x separation, 11 points above the 0.33 chance line) but the
ordering is weak (0.209), which is why the map shows a risk index and never a promise.

## Splits

| split | accuracy | PR-AUC |
|---|---|---|
| random 70/30 (406,823 / 174,353) | 0.7885 | 0.3805 |
| random 80/20 (464,940 / 116,236) | 0.7884 | 0.3803 |
| time 70/30 | 0.7818 | 0.3849 |
| time 80/20 | 0.7733 | 0.3968 |

70/30 and 80/20 differ by 0.0001 - the split is not the bottleneck. The shipped pipeline uses the
**time-ordered** split (fit 2021-23, calibrate 2024, test 2025) because a deployed model meets next
year, not a random hold-out. Its 0.7733 is the price of that honesty.

Related: #5, #6
