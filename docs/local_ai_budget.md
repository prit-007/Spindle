# local_ai Budget — On-Device AI Size Constraints

This file defines the size budget for on-device AI components in Spindle.
Per the project's out-of-scope rules (Section 16 of the Full Improvement Pass),
**no new AI model downloads above this budget** are permitted without an owner
decision recorded in `docs/decisions.md`.

---

## Budget summary

| Component | Size | Source | Notes |
|-----------|------|--------|-------|
| YAMNet ONNX model | ~50 MB | `tract-onnx` | 521-class acoustic classifier. Bundled with the app, loaded via `rust/audio_indexer/yamnet.rs`. |
| 16D acoustic embedding | N/A (computed) | `symphonia` + Rust features | Extracted from RMS peaks at index time; no model download. |
| LinUCB bandit state | ~2 KB (JSON) | `LocalAiTrainer` | Stored in `ai_model_state` Drift table; grows only with trained event count. |
| Mood scorer priors | ~1 KB (hardcoded) | `MoodScorer` | 16D prior weights per mood, compiled into Dart. |

**Total AI footprint: ~51 MB** (dominated by the YAMNet ONNX model).

---

## Constraints

1. **No new model downloads above budget.** Any AI model larger than the
   remaining budget requires an owner decision in `docs/decisions.md`.
2. **All AI runs on-device.** No cloud inference, no API keys for AI features.
3. **Model is bundled, not downloaded.** YAMNet ships with the app binary via
   `tract-onnx`; it is not fetched at runtime.
4. **Index-time feature extraction.** The 16D embedding is computed during
   library scanning (off UI isolate) and stored as a BLOB in `track_embeddings`.
   No per-track model inference at playback time.

---

## Size tracking

If a new model is added, update this table and re-verify the total stays under
the agreed budget. Exceeding the budget without an owner decision blocks the
release.
