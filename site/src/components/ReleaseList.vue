<template>
  <section id="releases" class="section-block">
    <div class="wrap">
      <div class="section-header">
        <h2>Recent releases</h2>
        <p>
          Fetched live from GitHub Releases for <code>prit-007/Spindle</code>.
        </p>
      </div>

      <div v-if="loading && !releases.length" class="release-status">
        Loading releases from GitHub...
      </div>

      <div v-else class="release-list">
        <article v-for="rel in visibleReleases" :key="rel.tag_name" class="release-card">
          <div class="rel-head">
            <div>
              <strong class="mono rel-tag">{{ rel.tag_name }}</strong>
              <span class="rel-date">{{ formatDate(rel.published_at) }}</span>
            </div>
            <a :href="rel.html_url" target="_blank" rel="noopener noreferrer" class="btn btn-secondary rel-btn">
              View on GitHub
            </a>
          </div>
          <p class="rel-notes">{{ summarizeBody(rel.body) }}</p>
        </article>
      </div>
    </div>
  </section>
</template>

<script setup>
import { computed, onMounted } from 'vue'
import { APP_VERSION, LATEST_RELEASE_URL } from '../config/release.js'
import { useReleases } from '../composables/useReleases.js'

const { releases, loading, fetchReleases } = useReleases()
onMounted(() => {
  fetchReleases()
})

const fallbackRelease = [
  {
    tag_name: APP_VERSION,
    published_at: '2026-12-30T08:00:00Z',
    html_url: LATEST_RELEASE_URL,
    body: 'In-app GitHub Releases updater with SHA-256 verification and F-Droid build gating, single-surface bounds-morphing PlayerSheetContainer, draw-phase karaoke lyrics, Impeller ambient_mesh.frag shader, fast-learning hybrid LocalAiTrainer, YTM RDAMVM radio, equal-power BPM crossfade, and Wi-Fi preload cache.',
  },
]

const visibleReleases = computed(() =>
  releases.value.length ? releases.value.slice(0, 4) : fallbackRelease
)

function formatDate(iso) {
  if (!iso) return ''
  try {
    return new Date(iso).toLocaleDateString('en-US', {
      year: 'numeric',
      month: 'short',
      day: 'numeric',
    })
  } catch {
    return iso
  }
}

function summarizeBody(body) {
  if (!body) return 'Release artifacts and SHA-256 checksums published on GitHub.'
  return body.replace(/[#*`]/g, '').replace(/\s+/g, ' ').trim().slice(0, 260) + (body.length > 260 ? '...' : '')
}
</script>

<style scoped>
.release-status {
  color: var(--muted-ink);
  font-size: 0.94rem;
}

.release-list {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 18px;
}

.release-card {
  border: 1px solid var(--hairline);
  border-radius: var(--radius-md);
  background: var(--sleeve);
  padding: 20px;
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.rel-head {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 12px;
}

.rel-tag {
  color: var(--spindle-gold);
  font-size: 1rem;
  margin-right: 10px;
}

.rel-date {
  font-size: 0.82rem;
  color: var(--muted-ink);
}

.rel-btn {
  padding: 6px 12px;
  font-size: 0.8rem;
}

.rel-notes {
  margin: 0;
  font-size: 0.9rem;
  color: var(--muted-ink);
}

@media (max-width: 780px) {
  .release-list {
    grid-template-columns: 1fr;
  }
}
</style>
