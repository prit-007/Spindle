<template>
  <section id="developers" class="section-block">
    <div class="wrap dev-layout">
      <div class="dev-copy">
        <h2>Clean boundaries, verifiable builds.</h2>
        <p>
          Spindle separates pure-Dart domain logic from SQLite persistence, FFI audio engines,
          and the Forui + CustomPainter UI — enforced by automated purity and accessibility gates
          before every release.
        </p>
        <div class="dev-actions">
          <a :href="REPO_URL" target="_blank" rel="noopener noreferrer" class="btn btn-primary">
            Browse Repository
          </a>
          <a :href="SOURCE_TARBALL_URL" target="_blank" rel="noopener noreferrer" class="btn btn-secondary">
            Source Tarball ({{ APP_VERSION }})
          </a>
        </div>
      </div>

      <div class="pkg-list">
        <div v-for="pkg in packages" :key="pkg.name" class="pkg-row">
          <span class="mono pkg-name">{{ pkg.name }}</span>
          <span class="pkg-desc">{{ pkg.desc }}</span>
        </div>
      </div>
    </div>
  </section>
</template>

<script setup>
import { APP_VERSION, REPO_URL, SOURCE_TARBALL_URL } from '../config/release.js'

const packages = [
  { name: 'packages/core_domain', desc: 'Pure Dart entities, queue state machine, RadioRecommender, update contracts' },
  { name: 'packages/core_data', desc: 'Drift SQLite + FTS5, .mplaybackup archive, Wi-Fi preload cache, GitHub updater' },
  { name: 'packages/audio_engine', desc: 'mpv_audio_kit, equal-power BPM crossfade, audio_service, MPRIS & SMTC' },
  { name: 'packages/plugin_host', desc: 'QuickJS-NG sandbox, Smart Replace failover, YTM RDAMVM, LRCLIB waterfall' },
  { name: 'packages/app_ui', desc: 'Forui shell, CustomPainter media widgets, Living Jewel Case, AiWorkerIsolate' },
  { name: 'rust/', desc: 'audio_indexer (lofty + symphonia) & mornye_js cipher runtime via FFI' },
]
</script>

<style scoped>
.dev-layout {
  display: grid;
  grid-template-columns: minmax(0, 0.9fr) minmax(0, 1.1fr);
  gap: 40px;
  align-items: start;
}

.dev-copy h2 {
  font-family: var(--font-display);
  font-size: clamp(1.85rem, 3.2vw, 2.55rem);
  line-height: 1.14;
  margin: 0 0 14px;
}

.dev-copy p {
  margin: 0 0 24px;
  color: var(--muted-ink);
}

.dev-actions {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
}

.pkg-list {
  display: flex;
  flex-direction: column;
  border: 1px solid var(--hairline);
  border-radius: var(--radius-md);
  background: var(--sleeve);
  overflow: hidden;
}

.pkg-row {
  display: grid;
  grid-template-columns: 200px 1fr;
  gap: 14px;
  padding: 14px 18px;
  border-bottom: 1px solid var(--hairline);
  font-size: 0.9rem;
}

.pkg-row:last-child {
  border-bottom: none;
}

.pkg-name {
  color: var(--spindle-gold);
  font-size: 0.82rem;
}

.pkg-desc {
  color: var(--muted-ink);
}

@media (max-width: 900px) {
  .dev-layout {
    grid-template-columns: 1fr;
  }
}

@media (max-width: 560px) {
  .pkg-row {
    grid-template-columns: 1fr;
    gap: 4px;
  }
}
</style>
