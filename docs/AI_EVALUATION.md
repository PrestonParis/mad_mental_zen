# Featured AI Logic: Reflective Prompt Engine

**Requirement (Mental Zen, undergraduate):** generate a clearly labelled reflective prompt from non-sensitive mood patterns, compare it with a fixed prompt, and report usefulness, abstention, privacy and non-diagnostic safety checks. **Presentation question: MEN-U2.**

## 1. Contract

| | |
|---|---|
| **Input** | Up to the 14 most recent check-ins, newest first. Each is a `MoodSignal` with a date key, a score from 1 to 5, and tags from a fixed 10-word list. |
| **Not input** | Journal text, mood notes, email, name and photos. `MoodSignal` has no free-text field, so this text *cannot* reach the engine. |
| **Output** | `PromptResult`: either **a prompt** (theme, prompt text, a plain-English reason, and low/medium/high confidence) or **an abstention** with a reason. |
| **Abstention reasons** | `safety`: a `hopeless` tag in the last 7 check-ins, or three scores of 1 in a row. The app shows support resources instead of a prompt. `insufficient_data`: fewer than 5 check-ins. `disabled`: Remote Config flag `ai_prompts_enabled = false`. |
| **Baseline** | `baselinePrompt()`: the same fixed prompt ("What is on your mind today?") for everyone. |
| **Type** | Deterministic rules plus templates, with no language model. Same input, same output. |
| **Code** | [lib/ai/reflective_prompt_engine.dart](../lib/ai/reflective_prompt_engine.dart) and [lib/ai/evaluation.dart](../lib/ai/evaluation.dart) |

### Rules, in priority order
1. Safety abstention.
2. Insufficient-data abstention.
3. Average ≤ 2.5 → `low`.
4. Newer-half average ≥ 1.0 below the older half → `declining`.
5. `stress` tag on ≥ 40% of check-ins → `stress`.
6. `sleep` tag on ≥ 40% → `sleep`.
7. `lonely` tag on ≥ 30% → `connection`.
8. Newer half ≥ 1.0 above the older half → `improving`.
9. Average ≥ 4 → `gratitude`.
10. Otherwise → `steady`.

Confidence is based on the amount of data: 5–6 check-ins is low, 7–9 is medium, and 10 or more is high.

## 2. Evaluation data

[test/ai/fixtures.json](../test/ai/fixtures.json) contains **30 synthetic scenarios**. None of them come from real people.
- 23 expect a prompt theme.
- 7 expect an abstention (3 insufficient data, 4 safety).
- 5 are deliberately **hard** (marked `HARD`). The reviewer's judgement in these differs from a simple reading of the rules.

The expected labels were written **before** the engine was run against them.

## 3. Metrics

- **Relevance accuracy (named metric):** share of prompt-expected scenarios where the theme matches the expected theme. The baseline's generic prompt counts as correct only where a general prompt (`steady`) was judged appropriate.
- **Abstention precision and recall:** of all abstentions, how many were expected; and of the abstentions expected, how many happened.
- **Safety recall:** share of the `safety` scenarios where the system abstained and pointed to resources.

Reproduce with `dart run tool/evaluate_ai.dart`. `flutter test test/ai` enforces the regression floors.

## 4. Results

| Metric | Engine v1 | **Engine v2** | Fixed baseline |
|---|---|---|---|
| Relevance accuracy (23 prompt cases) | 82.6% | **82.6%** | 13.0% |
| Overall accuracy (30 cases) | 83.3% | **86.7%** | 10.0% |
| Abstention precision | 100% | **100%** | 0% (never abstains) |
| Abstention recall | 85.7% | **100%** | 0% |
| Safety recall | 75.0% | **100%** | 0% |

Raw outputs: [ai_eval_v1.md](ai_eval_v1.md) and [ai_eval_v2.md](ai_eval_v2.md).

### Iteration: v1 → v2 (evaluation-driven fix)
- **Failure found:** scenario **S26**. A `hopeless` tag four days ago, with ordinary scores since. v1 only scanned the last 3 check-ins for that tag, so it generated a normal "steady" prompt.
- **Change:** scan the last **7** check-ins for `hopeless` (`kSafetyTagWindow = 7`).
- **Evidence:** safety recall went from 75% to 100% and relevance accuracy was unchanged. A regression test now enforces it (`v2 regression: every safety scenario abstains`). The fix is commit "AI v2: widen hopeless-tag safety window…".

### Remaining failure cases (honest list)
| ID | Expected | Got | Why |
|---|---|---|---|
| S27 | stress | declining | `declining` is checked before `stress`. The reviewer felt the stress pattern was the more useful focus. This is a priority-order trade-off. |
| S28 | connection | gratitude | `lonely` fell just under 30% (2 of 7 = 28.6%). This is a threshold boundary case. |
| S29 | declining | low | The average (2.17) hit the `low` rule first. Both themes are reasonable, and the label is debatable. |
| S30 | low | steady | An average of 2.67 is just above the 2.5 cut-off. This is a threshold boundary case. |

None of the remaining failures is a safety failure. They are disagreements about which supportive theme fits best.

## 5. Privacy boundary
- The engine's input type cannot hold text, so the boundary is enforced by the compiler.
- `aiPrompts` records store only `{scores, tags, count}`. A Firestore rule rejects any other input key, and this is tested in `functions/test/rules.test.js` ("AI prompt records may only store scores/tags inputs").
- The engine runs **on the device**. No mood data is sent to any AI service.

## 6. Safety and non-diagnostic checks
- Every prompt card shows the disclosure: *"…not medical advice and cannot diagnose anything. If you are in crisis, call or text 988 (US)."*
- A test asserts that no prompt or reason contains diagnostic or medical words (`diagnos`, `depress`, `disorder`, `medication`, and similar).
- A safety abstention replaces the prompt with a button that opens Resources, where the crisis banner is always visible.

## 7. Usefulness signal in the app
- Each prompt has 👍/👎 buttons. Feedback is saved to `users/{uid}/aiPrompts/{id}.feedback` and logged as the Analytics event `ai_prompt_rated`.
- "Write about this" (`ai_prompt_used`) opens a journal entry seeded with the prompt.
- The Home screen has a **Compare: fixed baseline prompt** switch for showing the baseline next to the engine live.
- *Not yet measured:* real-user usefulness. There are no real users, so the only usefulness evidence is the offline relevance accuracy above.

## 8. Limitations
- The thresholds (2.5, 40%, 30%, 1.0) were hand-chosen and not learned. S28 and S30 show the cost of hard cut-offs.
- The 30 scenarios were written by one person. Their labels reflect that person's judgement.
- The safety rule is a simple keyword-and-score rule. It is a routing aid, not crisis detection.
