<template>
  <section id="features" class="section-block">
    <div class="wrap">
      <div class="section-header">
        <h2>Built for listeners who care how music feels and where it lives.</h2>
        <p>
          Every surface in Spindle is engineered to stay responsive on large libraries,
          respect reduced-motion preferences, and keep your data portable.
        </p>
      </div>

      <div class="features-grid">
        <article v-for="item in items" :key="item.title" class="feature-item">
          <div class="feature-head">
            <component :is="item.icon" :size="19" class="feature-icon" />
            <h3>{{ item.title }}</h3>
          </div>
          <p>{{ item.description }}</p>
        </article>
      </div>
    </div>
  </section>
</template>

<script setup>
import {
  Archive,
  Disc3,
  DownloadCloud,
  RefreshCw,
  ShieldCheck,
  Sparkles,
} from 'lucide-vue-next'

const items = [
  {
    icon: Disc3,
    title: 'Single-Surface Bounds Morphing',
    description:
      'Now Playing expands straight from the Mini Player’s exact bounds using spring physics and split-phase crossfades, with interactive drag-to-collapse.',
  },
  {
    icon: Sparkles,
    title: 'Impeller Ambient Shader & Lyrics',
    description:
      'A GPU fragment shader breathes subtly to your track’s BPM behind raw Playfair Display lyrics, while word-level karaoke paints with zero widget rebuilds.',
  },
  {
    icon: DownloadCloud,
    title: 'Wi-Fi Preload & Cache Promotion',
    description:
      'Automatically pre-caches the next two remote tracks on Wi-Fi and promotes cached audio, embedded art, and .lrc files into your permanent local library.',
  },
  {
    icon: RefreshCw,
    title: 'SHA-256 Verified In-App Updater',
    description:
      'GitHub Releases checks run quietly in the background, verify SHA-256 digests before installation, and compile out completely on F-Droid builds.',
  },
  {
    icon: Archive,
    title: 'Portable .mplaybackup Archives',
    description:
      'Export and restore playlists, personal liner notes, golden lyric pins, mood overrides, and settings across Android and desktop in one archive.',
  },
  {
    icon: ShieldCheck,
    title: 'Strict Privacy & Open Licensing',
    description:
      'No accounts, no trackers, and no proprietary blobs. GPL-3.0 application source with dynamically linked LGPL-3.0+ libmpv and SIL OFL typography.',
  },
]
</script>

<style scoped>
.features-grid {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 20px;
}

.feature-item {
  padding: 24px;
  border-radius: var(--radius-md);
  border: 1px solid var(--hairline);
  background: rgba(19, 23, 34, 0.55);
}

.feature-head {
  display: flex;
  align-items: center;
  gap: 10px;
  margin-bottom: 10px;
}

.feature-icon {
  color: var(--spindle-gold);
  flex-shrink: 0;
}

.feature-head h3 {
  margin: 0;
  font-size: 1.04rem;
  font-weight: 600;
}

.feature-item p {
  margin: 0;
  font-size: 0.92rem;
  color: var(--muted-ink);
}

@media (max-width: 960px) {
  .features-grid {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

@media (max-width: 600px) {
  .features-grid {
    grid-template-columns: 1fr;
  }
}
</style>
