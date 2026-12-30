<template>
  <div class="shell">
    <header class="top-nav">
      <div class="wrap nav-inner">
        <a href="#top" class="brand" aria-label="Spindle home">
          <svg class="brand-mark" width="28" height="28" viewBox="0 0 64 64" fill="none" aria-hidden="true">
            <rect width="64" height="64" rx="16" fill="#131722" stroke="rgba(232,184,109,0.4)" stroke-width="2" />
            <circle cx="32" cy="32" r="21" stroke="#E8B86D" stroke-opacity="0.7" stroke-width="2" />
            <circle cx="32" cy="32" r="12" stroke="#58B8A8" stroke-opacity="0.55" stroke-width="1.5" />
            <circle cx="32" cy="32" r="6" fill="#0B0D12" stroke="#E8B86D" stroke-width="2" />
            <circle cx="32" cy="32" r="2" fill="#E8B86D" />
          </svg>
          <span class="brand-name">Spindle</span>
        </a>

        <nav class="nav-links" aria-label="Primary">
          <a href="#studio-tour">Stage</a>
          <a href="#pipeline">Architecture</a>
          <a href="#features">Features</a>
          <a href="#downloads">Download</a>
          <a href="#releases">Releases</a>
        </nav>

        <div class="nav-actions">
          <a :href="REPO_URL" target="_blank" rel="noopener noreferrer" class="btn btn-secondary nav-repo">
            GitHub
          </a>
          <button
            type="button"
            class="mobile-toggle"
            :aria-expanded="menuOpen"
            aria-label="Toggle navigation menu"
            @click="menuOpen = !menuOpen"
          >
            <Menu v-if="!menuOpen" :size="20" />
            <X v-else :size="20" />
          </button>
        </div>
      </div>

      <div v-if="menuOpen" class="mobile-drawer">
        <a href="#studio-tour" @click="menuOpen = false">Stage</a>
        <a href="#pipeline" @click="menuOpen = false">Architecture</a>
        <a href="#features" @click="menuOpen = false">Features</a>
        <a href="#downloads" @click="menuOpen = false">Download</a>
        <a href="#releases" @click="menuOpen = false">Releases</a>
        <a :href="REPO_URL" target="_blank" rel="noopener noreferrer" @click="menuOpen = false">Source on GitHub</a>
      </div>
    </header>

    <slot />

    <footer class="site-footer">
      <div class="wrap footer-inner">
        <div class="footer-brand">
          <strong>Spindle</strong>
          <p>
            Local-first music player by Prit Vasani (Developer's Paradise).
            Licensed under GPL-3.0 with dynamically linked libmpv (LGPL-3.0+).
          </p>
        </div>
        <div class="footer-links">
          <a :href="REPO_URL" target="_blank" rel="noopener noreferrer">Source Code</a>
          <a :href="RELEASES_URL" target="_blank" rel="noopener noreferrer">Releases &amp; SHA-256</a>
          <a :href="`${REPO_URL}/blob/main/docs/releasing.md`" target="_blank" rel="noopener noreferrer">F-Droid &amp; Reproducibility</a>
          <a :href="`${REPO_URL}/blob/main/LICENSE`" target="_blank" rel="noopener noreferrer">GPL-3.0 License</a>
        </div>
      </div>
    </footer>
  </div>
</template>

<script setup>
import { ref } from 'vue'
import { Menu, X } from 'lucide-vue-next'
import { REPO_URL, RELEASES_URL } from '../config/release.js'

const menuOpen = ref(false)
</script>

<style scoped>
.shell {
  min-height: 100vh;
  display: flex;
  flex-direction: column;
}

.top-nav {
  position: sticky;
  top: 0;
  z-index: 100;
  background: rgba(11, 13, 18, 0.86);
  backdrop-filter: blur(14px);
  -webkit-backdrop-filter: blur(14px);
  border-bottom: 1px solid var(--hairline);
}

.nav-inner {
  height: 66px;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 24px;
}

.brand {
  display: inline-flex;
  align-items: center;
  gap: 10px;
}

.brand-name {
  font-family: var(--font-display);
  font-size: 1.3rem;
  font-weight: 600;
  letter-spacing: -0.01em;
}

.nav-links {
  display: flex;
  align-items: center;
  gap: 26px;
  font-size: 0.92rem;
  color: var(--muted-ink);
}

.nav-links a:hover {
  color: var(--paper-ink);
}

.nav-actions {
  display: flex;
  align-items: center;
  gap: 10px;
}

.nav-repo {
  padding: 8px 16px;
  font-size: 0.86rem;
}

.mobile-toggle {
  display: none;
  background: transparent;
  border: 1px solid var(--hairline-strong);
  border-radius: 10px;
  padding: 7px;
  cursor: pointer;
}

.mobile-drawer {
  display: none;
}

.site-footer {
  margin-top: auto;
  border-top: 1px solid var(--hairline);
  padding: 44px 0;
  background: #080A0E;
}

.footer-inner {
  display: flex;
  flex-wrap: wrap;
  justify-content: space-between;
  gap: 24px;
  align-items: flex-start;
}

.footer-brand strong {
  font-family: var(--font-display);
  font-size: 1.15rem;
}

.footer-brand p {
  margin: 6px 0 0;
  max-width: 48ch;
  font-size: 0.9rem;
  color: var(--muted-ink);
}

.footer-links {
  display: flex;
  flex-wrap: wrap;
  gap: 18px;
  font-size: 0.9rem;
  color: var(--muted-ink);
}

.footer-links a:hover {
  color: var(--spindle-gold);
}

@media (max-width: 820px) {
  .nav-links,
  .nav-repo {
    display: none;
  }

  .mobile-toggle {
    display: inline-flex;
    align-items: center;
    justify-content: center;
  }

  .mobile-drawer {
    display: flex;
    flex-direction: column;
    padding: 12px 18px 20px;
    border-top: 1px solid var(--hairline);
    background: var(--void);
  }

  .mobile-drawer a {
    padding: 10px 4px;
    color: var(--muted-ink);
    border-bottom: 1px solid var(--hairline);
  }

  .mobile-drawer a:last-child {
    border-bottom: none;
  }
}
</style>
