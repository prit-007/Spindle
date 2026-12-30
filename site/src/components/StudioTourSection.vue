<template>
  <section id="studio-tour" class="section-block">
    <div class="wrap">
      <div class="section-header">
        <h2>Explore the player surfaces.</h2>
        <p>
          Switch between Spindle's core views below — drag the 10-band EQ sliders, inspect the
          on-device AI queue ranker, or test the lyrical stage controls.
        </p>
      </div>

      <div class="tour-tabs" role="tablist" aria-label="Spindle player tour">
        <button
          v-for="tab in tabs"
          :key="tab.id"
          type="button"
          role="tab"
          class="tour-tab"
          :class="{ active: activeTab === tab.id }"
          :aria-selected="activeTab === tab.id"
          @click="activeTab = tab.id"
        >
          {{ tab.label }}
        </button>
      </div>

      <div class="tour-panel">
        <!-- 1. 10-Band EQ & DSP -->
        <div v-if="activeTab === 'eq'" class="tour-grid">
          <div class="dsp-console">
            <div class="console-head">
              <div>
                <strong>10-Band Parametric Equalizer</strong>
                <span class="mono">libmpv • Equal-power BPM crossfade</span>
              </div>
              <div class="preset-row">
                <button
                  v-for="p in eqPresets"
                  :key="p.name"
                  type="button"
                  class="preset-chip"
                  :class="{ active: activePreset === p.name }"
                  @click="applyPreset(p)"
                >
                  {{ p.name }}
                </button>
              </div>
            </div>

            <svg class="eq-curve-svg" viewBox="0 0 500 120" aria-hidden="true">
              <line x1="0" y1="60" x2="500" y2="60" stroke="rgba(242,239,233,0.12)" stroke-dasharray="4 4" />
              <path :d="eqAreaPath" fill="rgba(232, 184, 109, 0.16)" />
              <path :d="eqLinePath" fill="none" stroke="#E8B86D" stroke-width="2.5" stroke-linecap="round" />
            </svg>

            <div class="eq-sliders">
              <div v-for="(band, idx) in eqBands" :key="band.freq" class="eq-band">
                <span class="mono gain-val">{{ band.gain > 0 ? `+${band.gain}` : band.gain }}</span>
                <input
                  type="range"
                  min="-12"
                  max="12"
                  step="1"
                  :value="band.gain"
                  :aria-label="`${band.freq} band gain`"
                  @input="setBand(idx, Number($event.target.value))"
                />
                <span class="mono freq-val">{{ band.freq }}</span>
              </div>
            </div>
          </div>

          <div class="tour-notes">
            <h3>Zero-rebuild EQ &amp; bit-perfect DSP</h3>
            <p>
              Sliding any band updates a local <code>ValueNotifier</code> inside <code>EqPanel</code> and repaints
              the frequency-response curve at 120 FPS without rebuilding the Settings tree.
            </p>
            <ul>
              <li>Equal-power <code>sin</code>/<code>cos</code> crossfade scaled by track BPM</li>
              <li>ReplayGain / EBU R128 loudness normalization &amp; peak limiter</li>
              <li>Next-track stream pre-resolution 15s before track end</li>
            </ul>
          </div>
        </div>

        <!-- 2. Lyrical Stage -->
        <div v-else-if="activeTab === 'lyrics'" class="tour-grid">
          <div class="poster-preview">
            <div class="poster-head mono">
              <span>CINEMA LYRIC STAGE</span>
              <span>LRCLIB + ELRC</span>
            </div>
            <div class="poster-lines">
              <p class="poster-prev">Every room holds a quieter echo</p>
              <p class="poster-active" :class="{ golden: goldenPinned }">
                Headlights sweep across the wet glass
              </p>
              <p class="poster-next">And the needle settles into warm silence</p>
            </div>
            <div class="poster-actions">
              <button type="button" class="preset-chip" :class="{ active: goldenPinned }" @click="goldenPinned = !goldenPinned">
                {{ goldenPinned ? 'Golden Line Pinned' : 'Pin Golden Line' }}
              </button>
              <span class="mono export-badge">Save Frame PNG → Pictures/Spindle</span>
            </div>
          </div>

          <div class="tour-notes">
            <h3>Draw-phase karaoke &amp; personal archive</h3>
            <p>
              Word-by-word highlights run inside <code>CustomPaint</code> with cached <code>TextPainter</code>
              layouts, so 120 Hz sweeps trigger zero widget rebuilds.
            </p>
            <ul>
              <li>Waterfall lookup: embedded tags → sidecar <code>.lrc</code> → LRCLIB</li>
              <li>Pin golden lines &amp; liner notes to Drift SQLite + <code>.mplaybackup</code></li>
              <li>Export clean poster frames without UI chrome via Android MediaStore</li>
            </ul>
          </div>
        </div>

        <!-- 3. AI Radio & Queue -->
        <div v-else-if="activeTab === 'ai'" class="tour-grid">
          <div class="ai-console">
            <div class="console-head">
              <strong>3-Signal Hybrid Queue Ranker</strong>
              <span class="mono">AiWorkerIsolate</span>
            </div>
            <div class="queue-list">
              <div v-for="item in queueSample" :key="item.title" class="queue-item">
                <div>
                  <strong>{{ item.title }}</strong>
                  <span>{{ item.artist }}</span>
                </div>
                <span class="mono score-pill">{{ item.source }} · {{ item.score }}</span>
              </div>
            </div>
          </div>

          <div class="tour-notes">
            <h3>Smart after 1 interaction — online or offline</h3>
            <p>
              <code>LocalAiTrainer</code> combines entity EWMA taste posteriors, session momentum, 16-dimensional
              LinUCB acoustic features, and YTM <code>RDAMVM</code> radio blending inside a background worker isolate.
            </p>
            <ul>
              <li>Immediate penalty on early skips (&lt;20s) and boost on completions</li>
              <li>Quick Picks, Time-of-Day shelves, and Forgotten Favorites offline</li>
              <li>No account history required — everything stays in local SQLite</li>
            </ul>
          </div>
        </div>

        <!-- 4. Plugins & Offline -->
        <div v-else class="tour-grid">
          <div class="plugin-console">
            <div class="console-head">
              <strong>Sandboxed Source Waterfall</strong>
              <span class="mono">QuickJS-NG • Smart Replace</span>
            </div>
            <div class="waterfall-steps">
              <div class="wf-step">
                <span class="mono">1. Local Library</span>
                <span>24-bit FLAC / MP3 / WAV via Rust <code>audio_indexer</code></span>
              </div>
              <div class="wf-step">
                <span class="mono">2. Wi-Fi Preload Cache</span>
                <span>Next 2 queued tracks pre-cached &amp; promoted on Download</span>
              </div>
              <div class="wf-step">
                <span class="mono">3. Mornye .mplug / YTM</span>
                <span><code>mornye_js</code> disk cipher cache + domain-allowlisted HTTP</span>
              </div>
            </div>
          </div>

          <div class="tour-notes">
            <h3>Thin line between online streaming and local files</h3>
            <p>
              Online sources run inside an isolated plugin host with explicit domain allowlists.
              Save any track, album, or radio discovery offline with embedded tags, art, and <code>.lrc</code>.
            </p>
            <ul>
              <li>Smart Replace automatic failover across healthy mirrors</li>
              <li>OpenSubsonic / Navidrome, WebDAV, Internet Archive, Radio Browser</li>
              <li>1-tap cache promotion avoids re-downloading already-buffered audio</li>
            </ul>
          </div>
        </div>
      </div>
    </div>
  </section>
</template>

<script setup>
import { computed, ref } from 'vue'

const activeTab = ref('eq')
const goldenPinned = ref(true)
const activePreset = ref('Warm Studio')

const tabs = [
  { id: 'eq', label: '10-Band EQ & DSP' },
  { id: 'lyrics', label: 'Lyrical Stage' },
  { id: 'ai', label: 'AI Radio & Queue' },
  { id: 'plugins', label: 'Plugins & Offline' },
]

const eqBands = ref([
  { freq: '31', gain: 3 },
  { freq: '62', gain: 4 },
  { freq: '125', gain: 2 },
  { freq: '250', gain: 0 },
  { freq: '500', gain: -1 },
  { freq: '1k', gain: 1 },
  { freq: '2k', gain: 3 },
  { freq: '4k', gain: 4 },
  { freq: '8k', gain: 3 },
  { freq: '16k', gain: 2 },
])

const eqPresets = [
  { name: 'Flat', gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] },
  { name: 'Warm Studio', gains: [3, 4, 2, 0, -1, 1, 3, 4, 3, 2] },
  { name: 'Bass Boost', gains: [7, 6, 4, 2, 0, 0, 1, 1, 0, 0] },
  { name: 'Vocal Clarity', gains: [-2, -1, 0, 2, 4, 5, 4, 2, 1, 0] },
]

function applyPreset(preset) {
  activePreset.value = preset.name
  eqBands.value.forEach((b, idx) => {
    b.gain = preset.gains[idx]
  })
}

function setBand(index, val) {
  activePreset.value = 'Custom'
  eqBands.value[index].gain = val
}

const eqPoints = computed(() =>
  eqBands.value.map((b, i) => ({
    x: 20 + i * (460 / 9),
    y: 60 - b.gain * 3.6,
  }))
)

const eqLinePath = computed(() => {
  const pts = eqPoints.value
  let d = `M ${pts[0].x} ${pts[0].y}`
  for (let i = 1; i < pts.length; i++) {
    const prev = pts[i - 1]
    const curr = pts[i]
    const midX = (prev.x + curr.x) / 2
    d += ` C ${midX} ${prev.y}, ${midX} ${curr.y}, ${curr.x} ${curr.y}`
  }
  return d
})

const eqAreaPath = computed(() => `${eqLinePath.value} L 480 120 L 20 120 Z`)

const queueSample = [
  { title: 'Low Tide Over Glass', artist: 'Local FLAC Archive', source: 'Local 24/96', score: '0.96' },
  { title: 'Midnight Signal (YTM Mix)', artist: 'RDAMVM Continuation', source: 'YTM Radio', score: '0.91' },
  { title: 'Paper Light (Acoustic)', artist: 'Preloaded on Wi-Fi', source: 'Cached', score: '0.88' },
]
</script>

<style scoped>
.tour-tabs {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  margin-bottom: 24px;
}

.tour-tab {
  border: 1px solid var(--hairline-strong);
  background: rgba(19, 23, 34, 0.7);
  color: var(--muted-ink);
  padding: 10px 18px;
  border-radius: 999px;
  font-size: 0.9rem;
  font-weight: 500;
  cursor: pointer;
  transition: background-color 160ms ease, color 160ms ease, border-color 160ms ease;
}

.tour-tab.active {
  background: var(--spindle-gold-soft);
  border-color: var(--spindle-gold);
  color: var(--spindle-gold);
}

.tour-panel {
  border: 1px solid var(--hairline-strong);
  border-radius: var(--radius-lg);
  background: var(--sleeve);
  padding: 28px;
}

.tour-grid {
  display: grid;
  grid-template-columns: minmax(0, 1.15fr) minmax(0, 0.85fr);
  gap: 36px;
  align-items: center;
}

.dsp-console,
.poster-preview,
.ai-console,
.plugin-console {
  background: var(--void);
  border: 1px solid var(--hairline);
  border-radius: var(--radius-md);
  padding: 20px;
}

.console-head {
  display: flex;
  flex-wrap: wrap;
  justify-content: space-between;
  align-items: center;
  gap: 10px;
  margin-bottom: 16px;
}

.console-head strong {
  display: block;
  font-size: 0.98rem;
}

.console-head span.mono {
  font-size: 0.74rem;
  color: var(--muted-ink);
}

.preset-row {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
}

.preset-chip {
  border: 1px solid var(--hairline-strong);
  background: rgba(242, 239, 233, 0.05);
  color: var(--muted-ink);
  font-size: 0.76rem;
  padding: 5px 10px;
  border-radius: 999px;
  cursor: pointer;
}

.preset-chip.active {
  border-color: var(--spindle-gold);
  background: var(--spindle-gold-soft);
  color: var(--spindle-gold);
}

.eq-curve-svg {
  width: 100%;
  height: 110px;
  display: block;
  margin-bottom: 10px;
}

.eq-sliders {
  display: grid;
  grid-template-columns: repeat(10, minmax(0, 1fr));
  gap: 6px;
  text-align: center;
}

.eq-band {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 6px;
}

.eq-band input[type='range'] {
  writing-mode: vertical-lr;
  direction: rtl;
  height: 92px;
  width: 18px;
  accent-color: var(--spindle-gold);
  cursor: pointer;
}

.gain-val,
.freq-val {
  font-size: 0.68rem;
  color: var(--muted-ink);
}

.poster-head {
  display: flex;
  justify-content: space-between;
  font-size: 0.72rem;
  color: var(--muted-ink);
  margin-bottom: 24px;
}

.poster-lines {
  padding: 18px 8px;
  text-align: center;
  font-family: var(--font-display);
}

.poster-prev,
.poster-next {
  margin: 0;
  color: rgba(242, 239, 233, 0.36);
  font-size: 1.05rem;
}

.poster-active {
  margin: 10px 0;
  font-size: 1.45rem;
  font-weight: 600;
  color: var(--paper-ink);
  padding-bottom: 8px;
  border-bottom: 1px solid transparent;
  transition: color 200ms ease, border-color 200ms ease;
}

.poster-active.golden {
  color: var(--spindle-gold);
  border-bottom-color: rgba(232, 184, 109, 0.5);
}

.poster-actions {
  display: flex;
  flex-wrap: wrap;
  justify-content: space-between;
  align-items: center;
  gap: 10px;
  margin-top: 18px;
  padding-top: 14px;
  border-top: 1px solid var(--hairline);
}

.export-badge {
  font-size: 0.74rem;
  color: var(--poly-teal);
}

.queue-list,
.waterfall-steps {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.queue-item,
.wf-step {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 12px;
  padding: 12px 14px;
  border-radius: var(--radius-sm);
  border: 1px solid var(--hairline);
  background: var(--sleeve);
}

.queue-item strong {
  display: block;
  font-size: 0.92rem;
}

.queue-item span,
.wf-step span {
  font-size: 0.82rem;
  color: var(--muted-ink);
}

.wf-step {
  flex-direction: column;
  align-items: flex-start;
  gap: 4px;
}

.wf-step .mono {
  color: var(--spindle-gold);
  font-size: 0.78rem;
}

.score-pill {
  font-size: 0.74rem;
  color: var(--poly-teal);
  white-space: nowrap;
}

.tour-notes h3 {
  font-family: var(--font-display);
  font-size: 1.55rem;
  margin: 0 0 12px;
}

.tour-notes p {
  margin: 0 0 16px;
  color: var(--muted-ink);
}

.tour-notes ul {
  margin: 0;
  padding-left: 18px;
  color: var(--paper-ink);
  display: flex;
  flex-direction: column;
  gap: 8px;
  font-size: 0.94rem;
}

.tour-notes code {
  font-family: var(--font-mono);
  font-size: 0.88em;
  color: var(--spindle-gold);
}

@media (max-width: 900px) {
  .tour-grid {
    grid-template-columns: 1fr;
  }

  .tour-panel {
    padding: 18px;
  }
}
</style>
