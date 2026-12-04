# ADR-0001 — Local ML artifact with pure-Python inference

- **Status:** accepted
- **Date:** 2026-12-03
- **Deciders:** owner + agent

## Context

The product must answer "how severe would a collision here be?" with a number that is explainable and
cannot be hallucinated. The app is Flutter, the backend Flask + SQLite, and the stack forbids hosted
prediction services and extra databases. The owner trains models on their own machine, not on the
machine that authored this code.

## Decision

Train offline with scikit-learn in `ml/`, then **export a JSON artifact**
(`backend/models/severity_ksi.json`): feature order, preprocessing (bin edges / one-hot keys),
coefficients or tree dump, intercept, decision threshold, class labels. The backend loads it at boot
and computes the score in pure Python (sigmoid of a linear score). `metadata.json` carries version,
training years, metrics, the tree-model benchmark and the checksum, mirrored into the `model_versions` table.
A demo-trained artifact (synthetic data, `demo: true`) is committed so the app runs before the owner
trains on real STATS19 CSVs; retraining overwrites the same two files.

## Consequences

### Positive
- Runtime needs no pandas/numpy/scikit-learn → smaller, faster, no version drift in production.
- Fully deterministic and offline; easy to explain (linear contributions per feature).
- The artifact is reviewable in a diff and checksum-verifiable.
- Model versioning in the admin is trivial (file + metadata + one row).

### Negative / trade-offs
- Linear model only in the default path; trees need the optional `.joblib` loader.
- Feature engineering must be duplicated carefully between `ml/features.py` and JSON preprocessing —
  mitigated by `backend/models/features.json` as the single contract and a parity test.

### Follow-ups
- Add a tree export path when a gradient-boosted model beats the linear one (it is benchmarked today,
  recorded in `metadata.json > comparison`, never served).
- Parity test: same feature row → same score in Python training code and backend runtime.

## Alternatives considered

| Alternative | Why not |
|---|---|
| Serve a `.pkl` with joblib in the backend | pins scikit-learn at runtime, large image, pickled-code risk |
| Call a hosted inference API | forbidden by the stack; network dependency; unexplainable |
| Ask the LLM for the probability | hallucination risk; violates the "LLM never produces numbers" rule |

Related: #6
