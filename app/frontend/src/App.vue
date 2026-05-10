<template>
  <div class="desktop-shell" :class="themeState.theme">
    <div class="desktop-background"></div>

    <div v-if="auth.isAuthenticated" class="session-strip">
      <div class="session-meta">
        <strong>{{ sessionOrganizationName }}</strong>
        <span>{{ auth.user?.email }}</span>
      </div>
      <button class="session-exit" @click="handleLogout">{{ t('auth.logout') }}</button>
    </div>

    <header
      v-if="store.uiWindows.weather"
      class="top-weather-bar"
      :class="{
        'is-phone-weather': isPhoneShellViewport,
        'is-expanded': isPhoneShellViewport && mobileWeatherExpanded,
        'is-collapsed': isPhoneShellViewport && !mobileWeatherExpanded,
      }"
    >
      <div v-if="isPhoneShellViewport" class="mobile-weather-head">
        <button class="mobile-weather-summary" type="button" @click="toggleMobileWeather">
          <span>{{ t('weather.title') }}</span>
          <strong>{{ mobileWeatherSummary }}</strong>
          <small>{{ mobileWeatherExpanded ? 'Свернуть' : 'Развернуть' }}</small>
        </button>
        <button class="mobile-weather-close" type="button" @click.stop="store.hideWindow('weather')">Скрыть</button>
      </div>
      <WeatherPanel v-show="!isPhoneShellViewport || mobileWeatherExpanded" :overlay="true" />
    </header>

    <main class="workspace" :class="{ 'has-weather': weatherReservesLayout }">
      <MapView />

      <DraggableWindow
        v-if="store.uiWindows.control"
        window-id="control"
        :initial-x="14"
        :initial-y="14"
        :width="360"
        @close="store.hideWindow('control')"
      >
        <SidePanel />
      </DraggableWindow>

      <DraggableWindow
        v-if="store.uiWindows.status"
        window-id="status"
        :initial-x="-314"
        :initial-y="14"
        :width="300"
        @close="store.hideWindow('status')"
      >
        <StatusPanel />
      </DraggableWindow>

      <DraggableWindow
        v-if="store.uiWindows.fieldActions"
        window-id="fieldActions"
        :initial-x="-574"
        :initial-y="162"
        :width="560"
        @close="store.hideWindow('fieldActions')"
      >
        <FieldActionsPanel />
      </DraggableWindow>

      <DraggableWindow
        v-if="store.uiWindows.legend"
        window-id="legend"
        :initial-x="-334"
        :initial-y="-200"
        :width="320"
        @close="store.hideWindow('legend')"
      >
        <LegendPanel />
      </DraggableWindow>

      <DraggableWindow
        v-if="store.uiWindows.logs"
        window-id="logs"
        :initial-x="390"
        :initial-y="-200"
        :width="700"
        @close="store.hideWindow('logs')"
      >
        <LogPanel />
      </DraggableWindow>

      <DraggableWindow
        v-if="store.uiWindows.help"
        window-id="help"
        :initial-x="48"
        :initial-y="92"
        :width="640"
        @close="store.hideWindow('help')"
      >
        <HelpPanel />
      </DraggableWindow>

      <ProgressBar v-if="store.isDetecting" />
    </main>
    <Taskbar />

    <BootShell
      v-if="auth.restored && !auth.isAuthenticated && !bootCompleted"
      :key="bootSequenceKey"
      @ready="handleBootReady"
    />
    <AuthOverlay
      v-else-if="auth.restored && !auth.isAuthenticated"
      :initial-email="bootstrapHints?.auth?.bootstrap_admin_email || ''"
      :initial-organization-slug="bootstrapHints?.auth?.bootstrap_org_slug || ''"
      :initial-organization-name="bootstrapHints?.auth?.bootstrap_org_name || ''"
    />
  </div>
</template>

<script setup>
import { computed, defineAsyncComponent, onBeforeUnmount, onMounted, ref, watch, watchEffect } from 'vue'
import AuthOverlay from './components/AuthOverlay.vue'
import BootShell from './components/BootShell.vue'
import DraggableWindow from './components/DraggableWindow.vue'
import MapView from './components/MapView.vue'
import ProgressBar from './components/ProgressBar.vue'
import Taskbar from './components/Taskbar.vue'
import { useAuthStore } from './store/auth'
import { useMapStore } from './store/map'
import { t } from './utils/i18n'
import { initTheme, themeState } from './utils/theme'

const SidePanel = defineAsyncComponent(() => import('./components/SidePanel.vue'))
const StatusPanel = defineAsyncComponent(() => import('./components/StatusPanel.vue'))
const FieldActionsPanel = defineAsyncComponent(() => import('./components/FieldActionsPanel.vue'))
const LegendPanel = defineAsyncComponent(() => import('./components/LegendPanel.vue'))
const LogPanel = defineAsyncComponent(() => import('./components/LogPanel.vue'))
const WeatherPanel = defineAsyncComponent(() => import('./components/WeatherPanel.vue'))
const HelpPanel = defineAsyncComponent(() => import('./components/HelpPanel.vue'))

const store = useMapStore()
const auth = useAuthStore()
const bootCompleted = ref(false)
const bootSequenceKey = ref(0)
const bootstrapHints = ref(null)
const isPhoneShellViewport = ref(false)
const mobileWeatherExpanded = ref(false)
const sessionOrganizationName = computed(() => {
  const value = String(auth.user?.organization_name || '').trim()
  if (!value) {
    return t('auth.organizationFallback')
  }
  if (value === 'Default Organization') {
    return t('auth.defaultOrganizationName')
  }
  return value
})
const weatherReservesLayout = computed(() => store.uiWindows.weather && !isPhoneShellViewport.value)
const mobileWeatherSummary = computed(() => {
  const weather = store.weatherCurrent
  if (!weather) {
    return 'загрузка'
  }
  const temp = weather.temperature_c === null || weather.temperature_c === undefined
    ? '—'
    : `${Number(weather.temperature_c).toFixed(1)} °C`
  const wind = weather.wind_speed_m_s === null || weather.wind_speed_m_s === undefined
    ? ''
    : ` · ${Number(weather.wind_speed_m_s).toFixed(1)} м/с`
  return `${temp}${wind}`
})

function updatePhoneShellViewport() {
  if (typeof window === 'undefined') {
    return
  }
  const nextValue = window.matchMedia('(max-width: 640px), (max-width: 960px) and (max-height: 520px)').matches
  const enteredPhone = nextValue && !isPhoneShellViewport.value
  isPhoneShellViewport.value = nextValue
  if (enteredPhone) {
    mobileWeatherExpanded.value = false
  }
}

function toggleMobileWeather() {
  mobileWeatherExpanded.value = !mobileWeatherExpanded.value
}

onMounted(() => {
  initTheme()
  updatePhoneShellViewport()
  window.addEventListener('resize', updatePhoneShellViewport)
  window.visualViewport?.addEventListener('resize', updatePhoneShellViewport)
  if (auth.isAuthenticated) {
    bootCompleted.value = true
    store.initialize()
  }
})

onBeforeUnmount(() => {
  store.clearTimers()
  window.removeEventListener('resize', updatePhoneShellViewport)
  window.visualViewport?.removeEventListener('resize', updatePhoneShellViewport)
})

watch(
  () => store.uiWindows.weather,
  (isOpen) => {
    if (isOpen && isPhoneShellViewport.value) {
      mobileWeatherExpanded.value = false
    }
  }
)

watch(
  () => auth.isAuthenticated,
  (isAuthenticated, wasAuthenticated) => {
    if (isAuthenticated && !wasAuthenticated) {
      bootCompleted.value = true
      store.initialize()
      return
    }
    if (!isAuthenticated && wasAuthenticated) {
      bootCompleted.value = false
      bootSequenceKey.value += 1
      bootstrapHints.value = null
      store.clearTimers()
      store.clearFieldSelection()
    }
  }
)

function handleBootReady(payload) {
  bootstrapHints.value = payload || null
  bootCompleted.value = true
}

// Toggle body class for beginner-mode CSS tooltips
watchEffect(() => {
  document.body.classList.toggle('beginner-mode', !!store.beginnerMode)
})

async function handleLogout() {
  await auth.logout()
}
</script>

<style scoped>
.desktop-shell {
  position: relative;
  width: 100vw;
  height: 100vh;
  height: 100dvh;
  overflow: hidden;
  display: flex;
  flex-direction: column;
}

.desktop-background {
  position: absolute;
  inset: 0;
  background: var(--desktop-bg);
  z-index: 0;
}

.session-strip {
  position: absolute;
  top: 12px;
  right: 16px;
  z-index: 8;
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 8px 12px;
  border: 1px solid rgba(255, 255, 255, 0.24);
  background: rgba(15, 24, 28, 0.76);
  color: #f5f0e3;
  backdrop-filter: blur(6px);
}

.session-meta {
  display: grid;
  gap: 2px;
}

.session-meta span {
  font-size: 12px;
  opacity: 0.78;
}

.session-exit {
  border: 0;
  padding: 8px 12px;
  font: inherit;
  font-weight: 700;
  color: #10221b;
  background: #d7c473;
  cursor: pointer;
}

.workspace {
  position: relative;
  flex: 1;
  min-height: 0;
  overflow: hidden;
}

.workspace.has-weather {
  margin-top: 72px;
}

.top-weather-bar {
  position: absolute;
  top: 8px;
  left: 8px;
  right: 8px;
  z-index: 7;
}

.mobile-weather-head {
  display: none;
}

@media (max-width: 900px) {
  .session-strip {
    left: 12px;
    right: 12px;
    top: auto;
    bottom: 58px;
    justify-content: space-between;
  }

  .workspace.has-weather {
    margin-top: 112px;
  }
}

@media (max-width: 640px) {
  .session-strip {
    top: 8px;
    bottom: auto;
    left: max(8px, env(safe-area-inset-left));
    right: max(8px, env(safe-area-inset-right));
    padding: 6px 8px;
    gap: 8px;
  }

  .session-meta span {
    display: none;
  }

  .session-exit {
    min-height: 30px;
    padding: 5px 10px;
  }

  .workspace.has-weather {
    margin-top: 0;
  }

  .top-weather-bar {
    top: calc(48px + env(safe-area-inset-top));
    left: max(8px, env(safe-area-inset-left));
    right: max(8px, env(safe-area-inset-right));
  }
}

@media (max-width: 640px), (max-width: 960px) and (max-height: 520px) {
  .session-strip {
    top: calc(6px + env(safe-area-inset-top));
    bottom: auto;
    left: max(8px, env(safe-area-inset-left));
    right: max(8px, env(safe-area-inset-right));
    min-height: 34px;
    padding: 4px 8px;
    gap: 8px;
  }

  .session-meta {
    min-width: 0;
  }

  .session-meta strong {
    display: block;
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  .session-meta span {
    display: none;
  }

  .session-exit {
    min-height: 28px;
    padding: 4px 8px;
    font-size: 12px;
  }

  .top-weather-bar.is-phone-weather {
    top: calc(48px + env(safe-area-inset-top));
    left: max(8px, env(safe-area-inset-left));
    right: max(8px, env(safe-area-inset-right));
    z-index: 850;
    display: flex;
    flex-direction: column;
    gap: 4px;
  }

  .mobile-weather-head {
    display: flex;
    align-items: stretch;
    gap: 4px;
    min-width: 0;
  }

  .mobile-weather-summary,
  .mobile-weather-close {
    border: 2px solid;
    border-color: var(--win-shadow-light) var(--win-shadow-dark) var(--win-shadow-dark) var(--win-shadow-light);
    background: var(--taskbar-btn-bg);
    color: var(--text-main);
    font: inherit;
    font-weight: 700;
    cursor: pointer;
  }

  .mobile-weather-summary {
    flex: 1;
    min-width: 0;
    min-height: 34px;
    display: grid;
    grid-template-columns: auto minmax(0, 1fr) auto;
    align-items: center;
    gap: 8px;
    padding: 0 8px;
    text-align: left;
  }

  .mobile-weather-summary strong {
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  .mobile-weather-summary small {
    color: var(--text-muted);
    font-size: 11px;
  }

  .mobile-weather-close {
    min-width: 62px;
    padding: 0 8px;
    font-size: 12px;
  }

  .top-weather-bar.is-expanded {
    max-height: min(46dvh, 360px);
  }

  .top-weather-bar.is-expanded :deep(.weather-panel) {
    display: flex;
    flex-direction: column;
    min-height: 0;
    max-height: calc(min(46dvh, 360px) - 38px);
  }

  .top-weather-bar.is-expanded :deep(.window-body) {
    min-height: 0;
    overflow-y: auto;
    -webkit-overflow-scrolling: touch;
  }
}

@media (max-width: 960px) and (max-height: 520px) {
  .session-strip {
    display: none;
  }

  .top-weather-bar.is-phone-weather {
    top: calc(6px + env(safe-area-inset-top));
    left: auto;
    width: min(360px, calc(100vw - 16px));
  }

  .top-weather-bar.is-expanded {
    max-height: calc(100dvh - var(--mobile-taskbar-height, 46px) - 20px);
  }

  .top-weather-bar.is-expanded :deep(.weather-panel) {
    max-height: calc(100dvh - var(--mobile-taskbar-height, 46px) - 62px);
  }
}
</style>
