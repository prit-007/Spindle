<template>
  <div class="spindle-site">
    <a href="#content" class="skip-link">Skip to content</a>

    <Layout>
      <main id="content">
        <JewelCaseHero />
        <StudioTourSection />
        <PipelineSection />
        <FeaturesSection />
        <DownloadSection />
        <ReleaseList />
        <DevelopersSection />
      </main>
    </Layout>
  </div>
</template>

<script setup>
import Layout from './components/Layout.vue'
import JewelCaseHero from './components/JewelCaseHero.vue'
import StudioTourSection from './components/StudioTourSection.vue'
import PipelineSection from './components/PipelineSection.vue'
import FeaturesSection from './components/FeaturesSection.vue'
import DownloadSection from './components/DownloadSection.vue'
import ReleaseList from './components/ReleaseList.vue'
import DevelopersSection from './components/DevelopersSection.vue'
</script>
