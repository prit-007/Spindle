<template>
  <section id="downloads" class="section-block">
    <div class="wrap">
      <div class="section-header">
        <h2>Download Spindle {{ displayVersion }}.</h2>
        <p>
          Every binary is built in GitHub Actions from tagged commits on <code>main</code> with
          published SHA-256 checksums. F-Droid builds disable the self-updater at compile time.
        </p>
      </div>

      <div class="download-grid">
        <div class="dl-card featured">
          <div class="dl-top">
            <Smartphone :size="22" class="dl-icon" />
            <span class="mono dl-tag">Android 8.0+</span>
          </div>
          <h3>Android APK</h3>
          <p>
            Supports split-per-ABI APKs, MediaStore poster export, Android Auto, and background
            playback via <code>audio_service</code>.
          </p>
          <div class="dl-actions">
            <a :href="androidAssetUrl" target="_blank" rel="noopener noreferrer" class="btn btn-primary">
              <Download :size="16" />
              <span>{{ androidLabel }}</span>
            </a>
            <a :href="releasePageUrl" target="_blank" rel="noopener noreferrer" class="btn btn-secondary">
              All ABIs &amp; Checksums
            </a>
          </div>
        </div>

        <div class="dl-card">
          <div class="dl-top">
            <Monitor :size="22" class="dl-icon" />
            <span class="mono dl-tag">x86_64 · AppImage / Tarball</span>
          </div>
          <h3>Linux Desktop</h3>
          <p>Native GTK shell with MPRIS D-Bus media keys and local folder scanning.</p>
          <a :href="linuxAssetUrl" target="_blank" rel="noopener noreferrer" class="btn btn-secondary">
            <Download :size="16" />
            <span>Download Linux</span>
          </a>
        </div>

        <div class="dl-card">
          <div class="dl-top">
            <Laptop :size="22" class="dl-icon" />
            <span class="mono dl-tag">x64 · ZIP</span>
          </div>
          <h3>Windows &amp; macOS</h3>
          <p>Windows SMTC transport integration and universal macOS builds from GitHub Releases.</p>
          <div class="dl-row-links">
            <a :href="windowsAssetUrl" target="_blank" rel="noopener noreferrer" class="btn btn-secondary">
              Windows
            </a>
            <a :href="macosAssetUrl" target="_blank" rel="noopener noreferrer" class="btn btn-secondary">
              macOS
            </a>
          </div>
        </div>
      </div>
    </div>
  </section>
</template>

<script setup>
import { computed, onMounted } from 'vue'
import { Download, Laptop, Monitor, Smartphone } from 'lucide-vue-next'
import { APP_VERSION, LATEST_RELEASE_URL } from '../config/release.js'
import { useReleases } from '../composables/useReleases.js'

const { latest, fetchReleases } = useReleases()
onMounted(() => {
  fetchReleases()
})

const displayVersion = computed(() => latest.value?.tag_name || APP_VERSION)
const releasePageUrl = computed(() => latest.value?.html_url || LATEST_RELEASE_URL)

function findAsset(patterns) {
  const assets = latest.value?.assets || []
  for (const p of patterns) {
    const match = assets.find((a) => p.test(a.name.toLowerCase()))
    if (match) return match
  }
  return null
}

const androidAsset = computed(() => findAsset([/arm64.*\.apk$/, /\.apk$/]))
const androidAssetUrl = computed(() => androidAsset.value?.browser_download_url || releasePageUrl.value)
const androidLabel = computed(() =>
  androidAsset.value ? `Download ${androidAsset.value.name}` : `Get ${displayVersion.value} APK`
)

const linuxAssetUrl = computed(
  () => findAsset([/appimage$/, /linux.*\.tar\.gz$/, /linux/])?.browser_download_url || releasePageUrl.value
)
const windowsAssetUrl = computed(
  () => findAsset([/windows.*\.zip$/, /\.exe$/])?.browser_download_url || releasePageUrl.value
)
const macosAssetUrl = computed(
  () => findAsset([/\.dmg$/, /macos/])?.browser_download_url || releasePageUrl.value
)
</script>

<style scoped>
.download-grid {
  display: grid;
  grid-template-columns: 1.35fr 1fr 1fr;
  gap: 20px;
}

.dl-card {
  border: 1px solid var(--hairline);
  border-radius: var(--radius-md);
  background: var(--sleeve);
  padding: 24px;
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.dl-card.featured {
  border-color: rgba(232, 184, 109, 0.36);
  background: linear-gradient(155deg, rgba(232, 184, 109, 0.08), var(--sleeve) 55%);
}

.dl-top {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.dl-icon {
  color: var(--spindle-gold);
}

.dl-tag {
  font-size: 0.74rem;
  color: var(--muted-ink);
}

.dl-card h3 {
  margin: 0;
  font-family: var(--font-display);
  font-size: 1.4rem;
}

.dl-card p {
  margin: 0 0 auto;
  font-size: 0.92rem;
  color: var(--muted-ink);
}

.dl-card code {
  font-family: var(--font-mono);
  font-size: 0.88em;
  color: var(--paper-ink);
}

.dl-actions,
.dl-row-links {
  display: flex;
  flex-wrap: wrap;
  gap: 10px;
  margin-top: 8px;
}

@media (max-width: 960px) {
  .download-grid {
    grid-template-columns: 1fr;
  }
}
</style>
