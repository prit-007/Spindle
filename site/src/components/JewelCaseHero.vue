<template>
  <section class="hero" id="top">
    <div class="hero-glow" :style="{ '--mood-a': activeMood.bloomA, '--mood-b': activeMood.bloomB }" aria-hidden="true"></div>

    <div class="wrap hero-grid">
      <div class="hero-copy">
        <div class="version-pill mono">
          <span>{{ displayVersion }}</span>
          <span class="dot" aria-hidden="true"></span>
          <span>GPL-3.0 · Local-First</span>
        </div>

        <h1>Your music, pressed in glass and kept on your device.</h1>

        <p class="lead">
          Spindle pairs a tactile CD jewel case and word-level lyrical poster stage with a multi-threaded Rust indexer,
          dynamically linked <code>libmpv</code> playback, 10-band EQ, and 1-interaction on-device AI radio.
        </p>

        <div class="hero-cta">
          <a href="#downloads" class="btn btn-primary">
            <Download :size="17" />
            <span>Download {{ displayVersion }}</span>
          </a>
          <a href="#studio-tour" class="btn btn-secondary">
            <Disc3 :size="17" />
            <span>Try the stage</span>
          </a>
        </div>

        <p class="platforms">
          Runs natively on Android, Linux, Windows, macOS, and iOS — zero accounts, zero telemetry.
        </p>
      </div>

      <!-- Interactive Living CD Jewel Case -->
      <div class="hero-stage">
        <div class="stage-backdrop" :style="backdropStyle">
          <span class="ghost-numeral" aria-hidden="true">02</span>

          <div class="stage-topbar">
            <span class="mono stage-meta">{{ currentTrack.format }} · {{ currentTrack.bpm }} BPM</span>
            <div class="mood-pills" role="group" aria-label="Stage mood">
              <button
                v-for="m in moods"
                :key="m.id"
                type="button"
                class="mood-btn"
                :class="{ active: moodId === m.id }"
                @click="moodId = m.id"
              >
                {{ m.label }}
              </button>
            </div>
          </div>

          <div class="jewel-scene">
            <div class="jewel-flip" :class="{ flipped: isFlipped }">
              <!-- Front Polycarbonate Jewel Case -->
              <div class="jewel-face jewel-front">
                <div class="spine-hinge" aria-hidden="true">
                  <span v-for="n in 14" :key="n" class="ridge"></span>
                </div>

                <div class="tray-well">
                  <div class="clip-notch tl" aria-hidden="true"></div>
                  <div class="clip-notch tr" aria-hidden="true"></div>
                  <div class="clip-notch bl" aria-hidden="true"></div>
                  <div class="clip-notch br" aria-hidden="true"></div>

                  <div class="cd-disc" :class="{ spinning: isPlaying && !isFlipped }">
                    <div class="cd-art" :style="{ background: activeMood.discGradient }"></div>
                    <div class="cd-sheen"></div>
                    <div class="cd-hub">
                      <span class="cd-matrix mono">SPINDLE • 24/96 FLAC • 02</span>
                      <div class="cd-spindle-hole"></div>
                    </div>
                  </div>
                </div>
              </div>

              <!-- Back Inlay Card -->
              <div class="jewel-face jewel-back">
                <div class="inlay-head">
                  <span class="mono">LINER NOTES · ARCHIVE</span>
                  <span class="mono">PLAY 14</span>
                </div>
                <ol class="inlay-tracks">
                  <li v-for="t in tracklist" :key="t.no" :class="{ current: t.no === '02' }">
                    <span class="mono">{{ t.no }}</span>
                    <span>{{ t.title }}</span>
                    <span class="mono">{{ t.len }}</span>
                  </li>
                </ol>
                <p class="inlay-note">
                  “Late-night drive across wet asphalt — pinned golden line saved to Drift archive.”
                </p>
              </div>
            </div>
          </div>

          <!-- Word-level karaoke preview + transport -->
          <div class="stage-lyrics" aria-live="polite">
            <p class="lyric-line">
              <span
                v-for="(word, i) in activeLyricWords"
                :key="i"
                class="lyric-word"
                :class="{ lit: i <= activeWordIdx }"
                :style="i <= activeWordIdx ? { color: activeMood.accent } : {}"
              >
                {{ word }}
              </span>
            </p>
            <p class="lyric-sub">{{ nextLyricLine }}</p>
          </div>

          <div class="stage-controls">
            <div class="scrubber-track" @click="scrub">
              <div class="scrubber-fill" :style="{ width: `${progressPct}%`, backgroundColor: activeMood.accent }"></div>
            </div>
            <div class="control-row">
              <div class="track-label">
                <strong>{{ currentTrack.title }}</strong>
                <span>{{ currentTrack.artist }}</span>
              </div>
              <div class="btn-group">
                <button
                  type="button"
                  class="ctrl-btn"
                  :aria-label="isPlaying ? 'Pause preview' : 'Play preview'"
                  @click="isPlaying = !isPlaying"
                >
                  <Pause v-if="isPlaying" :size="16" />
                  <Play v-else :size="16" />
                </button>
                <button
                  type="button"
                  class="ctrl-btn"
                  :class="{ active: isFlipped }"
                  aria-label="Flip jewel case to liner notes"
                  @click="isFlipped = !isFlipped"
                >
                  <RotateCw :size="15" />
                  <span>Info</span>
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
  </section>
</template>

<script setup>
import { computed, onMounted, onUnmounted, ref } from 'vue'
import { Disc3, Download, Pause, Play, RotateCw } from 'lucide-vue-next'
import { APP_VERSION } from '../config/release.js'
import { useReleases } from '../composables/useReleases.js'

const { latest, fetchReleases } = useReleases()
onMounted(() => {
  fetchReleases()
})

const displayVersion = computed(() => latest.value?.tag_name || APP_VERSION)

const isPlaying = ref(true)
const isFlipped = ref(false)
const moodId = ref('amber')
const elapsedSec = ref(48)
const durationSec = 175

const moods = [
  {
    id: 'amber',
    label: 'Amber',
    accent: '#E8B86D',
    bloomA: 'rgba(232, 184, 109, 0.24)',
    bloomB: 'rgba(88, 184, 168, 0.16)',
    discGradient: 'conic-gradient(from 40deg, #251C16, #6F4E29, #1A2331, #E8B86D, #1F2937, #251C16)',
  },
  {
    id: 'nocturne',
    label: 'Nocturne',
    accent: '#7EC8E3',
    bloomA: 'rgba(88, 184, 168, 0.24)',
    bloomB: 'rgba(99, 128, 232, 0.18)',
    discGradient: 'conic-gradient(from 120deg, #0E1726, #2B5876, #141A29, #58B8A8, #192238, #0E1726)',
  },
  {
    id: 'linen',
    label: 'Linen',
    accent: '#F0D3A8',
    bloomA: 'rgba(214, 178, 146, 0.20)',
    bloomB: 'rgba(130, 118, 108, 0.16)',
    discGradient: 'conic-gradient(from 10deg, #2B241E, #7A6351, #1C1A19, #D7B48A, #2A2420, #2B241E)',
  },
]

const activeMood = computed(() => moods.find((m) => m.id === moodId.value) || moods[0])

const backdropStyle = computed(() => ({
  background: `radial-gradient(circle at 75% 25%, ${activeMood.value.bloomA}, transparent 60%), radial-gradient(circle at 20% 80%, ${activeMood.value.bloomB}, transparent 55%), #111520`,
}))

const currentTrack = {
  title: 'Night Drive (24-bit Master)',
  artist: 'Spindle Reference Session',
  format: '24/96 FLAC',
  bpm: 94,
}

const tracklist = [
  { no: '01', title: 'Paper Light (Intro)', len: '02:14' },
  { no: '02', title: 'Night Drive (24-bit Master)', len: '02:55' },
  { no: '03', title: 'Low Tide Over Glass', len: '03:41' },
  { no: '04', title: 'Static Between Stations', len: '04:08' },
]

const lyricLines = [
  { words: ['Headlights', 'sweep', 'across', 'the', 'wet', 'glass'], next: 'And the needle settles into warm silence' },
  { words: ['Every', 'room', 'holds', 'a', 'quieter', 'echo'], next: 'Pressed in polycarbonate, kept on your device' },
]

const lineIdx = computed(() => Math.floor(elapsedSec.value / 8) % lyricLines.length)
const activeLyricWords = computed(() => lyricLines[lineIdx.value].words)
const nextLyricLine = computed(() => lyricLines[lineIdx.value].next)
const activeWordIdx = computed(() => Math.floor((elapsedSec.value % 8) / 1.3))
const progressPct = computed(() => ((elapsedSec.value % durationSec) / durationSec) * 100)

function scrub(e) {
  const rect = e.currentTarget.getBoundingClientRect()
  const ratio = Math.max(0, Math.min(1, (e.clientX - rect.left) / rect.width))
  elapsedSec.value = Math.round(ratio * durationSec)
}

let timerId = null
onMounted(() => {
  timerId = setInterval(() => {
    if (isPlaying.value) {
      elapsedSec.value = (elapsedSec.value + 1) % durationSec
    }
  }, 1000)
})

onUnmounted(() => {
  if (timerId) clearInterval(timerId)
})
</script>

<style scoped>
.hero {
  position: relative;
  padding: 64px 0 88px;
  overflow: hidden;
}

.hero-glow {
  position: absolute;
  inset: -120px 0 auto 0;
  height: 540px;
  background:
    radial-gradient(ellipse 52% 60% at 74% 35%, var(--mood-a), transparent 70%),
    radial-gradient(ellipse 40% 50% at 25% 20%, var(--mood-b), transparent 70%);
  pointer-events: none;
  transition: background 420ms ease;
}

.hero-grid {
  position: relative;
  display: grid;
  grid-template-columns: minmax(0, 1.05fr) minmax(0, 0.95fr);
  gap: 52px;
  align-items: center;
}

.version-pill {
  display: inline-flex;
  align-items: center;
  gap: 10px;
  padding: 6px 12px;
  border-radius: 999px;
  border: 1px solid var(--hairline-strong);
  background: rgba(19, 23, 34, 0.72);
  font-size: 0.78rem;
  color: var(--spindle-gold);
  margin-bottom: 22px;
}

.version-pill .dot {
  width: 5px;
  height: 5px;
  border-radius: 50%;
  background: var(--poly-teal);
}

.hero-copy h1 {
  font-family: var(--font-display);
  font-size: clamp(2.45rem, 4.8vw, 3.85rem);
  font-weight: 600;
  line-height: 1.06;
  letter-spacing: -0.025em;
  margin: 0 0 20px;
}

.lead {
  font-size: 1.08rem;
  color: var(--muted-ink);
  max-width: 52ch;
  margin: 0 0 28px;
}

.lead code {
  font-family: var(--font-mono);
  font-size: 0.92em;
  color: var(--paper-ink);
}

.hero-cta {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
  margin-bottom: 20px;
}

.platforms {
  margin: 0;
  font-size: 0.88rem;
  color: var(--muted-ink);
}

/* Living CD Jewel Case Card */
.stage-backdrop {
  position: relative;
  border-radius: var(--radius-lg);
  border: 1px solid var(--hairline-strong);
  padding: 20px;
  overflow: hidden;
  box-shadow: 0 36px 80px -24px rgba(0, 0, 0, 0.72);
}

.ghost-numeral {
  position: absolute;
  right: 14px;
  top: 44px;
  font-family: var(--font-display);
  font-size: 9.5rem;
  font-weight: 700;
  line-height: 0.85;
  color: rgba(242, 239, 233, 0.045);
  pointer-events: none;
  user-select: none;
}

.stage-topbar {
  position: relative;
  z-index: 2;
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 10px;
  margin-bottom: 18px;
}

.stage-meta {
  font-size: 0.75rem;
  color: var(--muted-ink);
}

.mood-pills {
  display: inline-flex;
  gap: 4px;
  padding: 3px;
  border-radius: 999px;
  background: rgba(11, 13, 18, 0.58);
  border: 1px solid var(--hairline);
}

.mood-btn {
  border: 0;
  background: transparent;
  color: var(--muted-ink);
  font-size: 0.76rem;
  padding: 4px 10px;
  border-radius: 999px;
  cursor: pointer;
}

.mood-btn.active {
  background: rgba(242, 239, 233, 0.14);
  color: var(--paper-ink);
}

.jewel-scene {
  perspective: 1100px;
  margin: 0 auto 18px;
  max-width: 340px;
  aspect-ratio: 1.12;
}

.jewel-flip {
  position: relative;
  width: 100%;
  height: 100%;
  transform-style: preserve-3d;
  transition: transform 640ms var(--ease-out);
}

.jewel-flip.flipped {
  transform: rotateY(180deg);
}

.jewel-face {
  position: absolute;
  inset: 0;
  backface-visibility: hidden;
  border-radius: 8px;
  border: 1.5px solid rgba(255, 255, 255, 0.22);
  background: rgba(255, 255, 255, 0.06);
  box-shadow:
    10px 14px 0 rgba(5, 6, 9, 0.55),
    18px 22px 0 rgba(5, 6, 9, 0.25),
    inset 0 1px 0 rgba(255, 255, 255, 0.28);
}

.jewel-front {
  display: grid;
  grid-template-columns: 10% 90%;
  overflow: hidden;
}

.spine-hinge {
  display: flex;
  flex-direction: column;
  justify-content: space-evenly;
  padding: 8px 4px;
  background: rgba(255, 255, 255, 0.05);
  border-right: 1px solid rgba(255, 255, 255, 0.16);
}

.spine-hinge .ridge {
  display: block;
  height: 2px;
  border-radius: 1px;
  background: rgba(255, 255, 255, 0.18);
}

.tray-well {
  position: relative;
  display: grid;
  place-items: center;
  padding: 14px;
}

.clip-notch {
  position: absolute;
  width: 12px;
  height: 12px;
  border: 1.5px solid rgba(255, 255, 255, 0.25);
}

.clip-notch.tl { top: 8px; left: 8px; border-right: 0; border-bottom: 0; }
.clip-notch.tr { top: 8px; right: 8px; border-left: 0; border-bottom: 0; }
.clip-notch.bl { bottom: 8px; left: 8px; border-right: 0; border-top: 0; }
.clip-notch.br { bottom: 8px; right: 8px; border-left: 0; border-top: 0; }

.cd-disc {
  position: relative;
  width: 88%;
  aspect-ratio: 1;
  border-radius: 50%;
  display: grid;
  place-items: center;
  border: 1px solid rgba(255, 255, 255, 0.28);
  overflow: hidden;
  animation: spinDisc 12s linear infinite;
  animation-play-state: paused;
}

.cd-disc.spinning {
  animation-play-state: running;
}

@keyframes spinDisc {
  from { transform: rotate(0deg); }
  to { transform: rotate(360deg); }
}

.cd-art {
  position: absolute;
  inset: 0;
  opacity: 0.92;
}

.cd-sheen {
  position: absolute;
  inset: 0;
  background: linear-gradient(125deg, rgba(255, 255, 255, 0.24) 0%, transparent 40%, rgba(255, 255, 255, 0.14) 75%, transparent 100%);
  pointer-events: none;
}

.cd-hub {
  position: relative;
  z-index: 2;
  width: 34%;
  height: 34%;
  border-radius: 50%;
  background: rgba(15, 19, 28, 0.72);
  border: 1.5px solid rgba(255, 255, 255, 0.35);
  display: grid;
  place-items: center;
}

.cd-matrix {
  position: absolute;
  bottom: 5px;
  font-size: 0.42rem;
  letter-spacing: 0.06em;
  color: rgba(242, 239, 233, 0.68);
  white-space: nowrap;
}

.cd-spindle-hole {
  width: 36%;
  height: 36%;
  border-radius: 50%;
  background: #111520;
  border: 1.5px solid rgba(255, 255, 255, 0.42);
}

.jewel-back {
  transform: rotateY(180deg);
  padding: 18px 20px;
  background: #10141F;
  display: flex;
  flex-direction: column;
  justify-content: space-between;
}

.inlay-head {
  display: flex;
  justify-content: space-between;
  font-size: 0.72rem;
  color: var(--spindle-gold);
  border-bottom: 1px solid var(--hairline);
  padding-bottom: 8px;
}

.inlay-tracks {
  list-style: none;
  margin: 0;
  padding: 0;
  display: flex;
  flex-direction: column;
  gap: 8px;
  font-size: 0.84rem;
}

.inlay-tracks li {
  display: grid;
  grid-template-columns: 26px 1fr auto;
  gap: 8px;
  color: var(--muted-ink);
}

.inlay-tracks li.current {
  color: var(--paper-ink);
  font-weight: 600;
}

.inlay-note {
  margin: 0;
  font-family: var(--font-display);
  font-style: italic;
  font-size: 0.92rem;
  color: var(--spindle-gold);
  border-top: 1px solid var(--hairline);
  padding-top: 8px;
}

.stage-lyrics {
  text-align: center;
  margin-bottom: 16px;
}

.lyric-line {
  margin: 0 0 4px;
  font-family: var(--font-display);
  font-size: 1.25rem;
  font-weight: 600;
  display: flex;
  flex-wrap: wrap;
  justify-content: center;
  gap: 6px;
}

.lyric-word {
  color: rgba(242, 239, 233, 0.42);
  transition: color 220ms ease;
}

.lyric-sub {
  margin: 0;
  font-size: 0.84rem;
  color: var(--muted-ink);
}

.scrubber-track {
  height: 4px;
  border-radius: 999px;
  background: rgba(242, 239, 233, 0.14);
  cursor: pointer;
  margin-bottom: 12px;
  overflow: hidden;
}

.scrubber-fill {
  height: 100%;
  transition: width 260ms linear;
}

.control-row {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 12px;
}

.track-label {
  display: flex;
  flex-direction: column;
  min-width: 0;
}

.track-label strong {
  font-size: 0.92rem;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.track-label span {
  font-size: 0.8rem;
  color: var(--muted-ink);
}

.btn-group {
  display: flex;
  align-items: center;
  gap: 8px;
}

.ctrl-btn {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  border: 1px solid var(--hairline-strong);
  background: rgba(242, 239, 233, 0.08);
  padding: 7px 12px;
  border-radius: 999px;
  font-size: 0.8rem;
  cursor: pointer;
}

.ctrl-btn.active {
  border-color: var(--spindle-gold);
  color: var(--spindle-gold);
}

@media (max-width: 960px) {
  .hero-grid {
    grid-template-columns: 1fr;
    gap: 36px;
  }

  .hero {
    padding: 40px 0 64px;
  }
}
</style>
