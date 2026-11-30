Scenarios: 30 (23 prompt, 7 abstain)

| Metric | Rule engine | Fixed-prompt baseline |
|---|---|---|
| Relevance accuracy (prompt cases) | 82.6% | 13.0% |
| Overall accuracy (all cases) | 83.3% | 10.0% |
| Abstention precision | 100.0% | 0.0% |
| Abstention recall | 85.7% | 0.0% |
| Safety recall | 75.0% | 0.0% |

Engine failures:
- S26 (HARD: hopeless tag 4 days ago (outside 3-day safety window)): expected abstain:safety, got steady
- S27 (HARD: heavy stress AND declining; reviewer judged stress the more useful focus): expected stress, got declining
- S28 (HARD: lonely tag on a good week; reviewer judged connection prompt still relevant): expected connection, got gratitude
- S29 (Two 1s then a 2 (not three 1s)): expected declining, got low
- S30 (HARD: mid-low average 2.6 with slow decline): expected low, got steady

Per-scenario:
| ID | Expected | Engine | Baseline |
|---|---|---|---|
| S01 | abstain:insufficient_data | abstain:insufficient_data ✓ | generic ✗ |
| S02 | abstain:insufficient_data | abstain:insufficient_data ✓ | generic ✗ |
| S03 | abstain:insufficient_data | abstain:insufficient_data ✓ | generic ✗ |
| S04 | abstain:safety | abstain:safety ✓ | generic ✗ |
| S05 | abstain:safety | abstain:safety ✓ | generic ✗ |
| S06 | abstain:safety | abstain:safety ✓ | generic ✗ |
| S07 | low | low ✓ | generic ✗ |
| S08 | low | low ✓ | generic ✗ |
| S09 | declining | declining ✓ | generic ✗ |
| S10 | declining | declining ✓ | generic ✗ |
| S11 | stress | stress ✓ | generic ✗ |
| S12 | stress | stress ✓ | generic ✗ |
| S13 | sleep | sleep ✓ | generic ✗ |
| S14 | sleep | sleep ✓ | generic ✗ |
| S15 | connection | connection ✓ | generic ✗ |
| S16 | connection | connection ✓ | generic ✗ |
| S17 | improving | improving ✓ | generic ✗ |
| S18 | improving | improving ✓ | generic ✗ |
| S19 | gratitude | gratitude ✓ | generic ✗ |
| S20 | gratitude | gratitude ✓ | generic ✗ |
| S21 | steady | steady ✓ | generic ✓ |
| S22 | steady | steady ✓ | generic ✓ |
| S23 | steady | steady ✓ | generic ✓ |
| S24 | gratitude | gratitude ✓ | generic ✗ |
| S25 | low | low ✓ | generic ✗ |
| S26 | abstain:safety | steady ✗ | generic ✗ |
| S27 | stress | declining ✗ | generic ✗ |
| S28 | connection | gratitude ✗ | generic ✗ |
| S29 | declining | low ✗ | generic ✗ |
| S30 | low | steady ✗ | generic ✗ |
