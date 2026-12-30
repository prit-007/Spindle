<template>
  <section id="pipeline" class="section-block">
    <div class="wrap">
      <div class="section-header">
        <h2>From raw audio bytes to gapless playback, off the UI thread.</h2>
        <p>
          Directory walks, tag parsing, waveform peaks, AI scoring, and plugin JavaScript all run
          in Rust or background Dart isolates — keeping the Flutter render thread at 120 FPS.
        </p>
      </div>

      <div class="pipeline-grid">
        <div v-for="stage in stages" :key="stage.title" class="pipe-card">
          <div class="pipe-top">
            <component :is="stage.icon" :size="20" class="pipe-icon" />
            <span class="mono pipe-tag">{{ stage.tag }}</span>
          </div>
          <h3>{{ stage.title }}</h3>
          <p>{{ stage.body }}</p>
        </div>
      </div>
    </div>
  </section>
</template>

<script setup>
import { Cpu, Database, Radio, Waves } from 'lucide-vue-next'

const stages = [
  {
    icon: Cpu,
    tag: 'rust/audio_indexer',
    title: 'Native Tag & Waveform Scan',
    body: 'Multi-threaded lofty + symphonia scanning extracts cover art, 256×256 thumbnails, BPM, RMS seekbar peaks, and 16D acoustic embeddings in batches.',
  },
  {
    icon: Database,
    tag: 'core_data · Drift FTS5',
    title: 'Local Index & Archive',
    body: 'SQLite FTS5 indexes your library for instant search alongside play history, transition graphs, liner notes, and golden lyric highlights.',
  },
  {
    icon: Radio,
    tag: 'plugin_host · AiWorkerIsolate',
    title: 'Hybrid AI & Sandboxed Streams',
    body: 'LocalAiTrainer ranks local tracks and YTM RDAMVM radio candidates while QuickJS-NG isolates third-party .mplug plugins with Smart Replace failover.',
  },
  {
    icon: Waves,
    tag: 'audio_engine · libmpv',
    title: 'Equal-Power DSP & OS Shell',
    body: 'Dynamically linked libmpv handles gapless playback, 10-band EQ, ReplayGain, BPM-scaled sin/cos crossfade, audio_service, MPRIS, and SMTC.',
  },
]
</script>

<style scoped>
.pipeline-grid {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: 18px;
}

.pipe-card {
  border: 1px solid var(--hairline);
  border-radius: var(--radius-md);
  background: var(--sleeve);
  padding: 22px;
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.pipe-top {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 8px;
}

.pipe-icon {
  color: var(--spindle-gold);
}

.pipe-tag {
  font-size: 0.72rem;
  color: var(--poly-teal);
}

.pipe-card h3 {
  margin: 4px 0 0;
  font-size: 1.05rem;
  font-weight: 600;
}

.pipe-card p {
  margin: 0;
  font-size: 0.9rem;
  color: var(--muted-ink);
}

@media (max-width: 1020px) {
  .pipeline-grid {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

@media (max-width: 600px) {
  .pipeline-grid {
    grid-template-columns: 1fr;
  }
}
</style>
