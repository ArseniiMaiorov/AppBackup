<template>
  <div
    ref="windowEl"
    class="draggable-window"
    :data-window-id="windowId"
    :style="windowStyle"
    @pointerdown="bringToFront"
  >
    <slot />
  </div>
</template>

<script setup>
import { computed, onBeforeUnmount, onMounted, ref } from 'vue'

const props = defineProps({
  windowId: { type: String, required: true },
  initialX: { type: Number, default: 100 },
  initialY: { type: Number, default: 100 },
  width: { type: Number, default: 360 },
})

const emit = defineEmits(['close'])

const windowEl = ref(null)
const posX = ref(null)
const posY = ref(null)
const zIndex = ref(10)
const containerHeight = ref(null)

let dragging = false
let activePointerId = null
let startPointerX = 0
let startPointerY = 0
let startPosX = 0
let startPosY = 0

// Global z-index counter for stacking (capped well below taskbar at 9000)
const WINDOW_Z_MAX = 800
if (typeof window !== 'undefined') {
  window.__dragWindowZ = window.__dragWindowZ || 10
}

function bringToFront() {
  if (typeof window !== 'undefined') {
    window.__dragWindowZ = Math.min((window.__dragWindowZ || 10) + 1, WINDOW_Z_MAX)
    zIndex.value = window.__dragWindowZ
  }
}

function resolveInitialPosition() {
  if (posX.value !== null) return
  const parent = windowEl.value?.parentElement
  if (!parent) return
  const rect = parent.getBoundingClientRect()
  posX.value = props.initialX >= 0 ? props.initialX : rect.width + props.initialX
  posY.value = props.initialY >= 0 ? props.initialY : rect.height + props.initialY
  clampPosition()
}

const windowStyle = computed(() => {
  const style = {
    width: `${props.width}px`,
    zIndex: zIndex.value,
  }
  if (containerHeight.value !== null && posY.value !== null && !compactPhoneLayoutActive()) {
    const maxHeight = Math.max(180, containerHeight.value - posY.value - 8)
    style.maxHeight = `${maxHeight}px`
    style['--window-max-height'] = `${maxHeight}px`
  }
  if (posX.value !== null) {
    style.left = `${posX.value}px`
    style.top = `${posY.value}px`
  }
  return style
})

function clampPosition() {
  if (posX.value === null || posY.value === null) {
    return
  }
  const parent = windowEl.value?.parentElement
  const parentRect = parent?.getBoundingClientRect()
  const windowRect = windowEl.value?.getBoundingClientRect()
  const viewportWidth = parentRect?.width || window.innerWidth
  const viewportHeight = parentRect?.height || window.innerHeight
  containerHeight.value = viewportHeight
  const maxX = Math.max(0, viewportWidth - (windowRect?.width || props.width) - 8)
  const maxY = Math.max(0, viewportHeight - (windowRect?.height || 240) - 8)
  posX.value = Math.min(maxX, Math.max(0, posX.value))
  posY.value = Math.min(maxY, Math.max(0, posY.value))
}

function compactPhoneLayoutActive() {
  return typeof window !== 'undefined' && window.matchMedia('(max-width: 640px), (max-width: 960px) and (max-height: 520px)').matches
}

function onPointerDown(event) {
  if (!(event.target instanceof Element)) return
  const title = event.target.closest('.window-title')
  if (!title) return
  if (event.target.closest('button, input, select, textarea, a')) return
  bringToFront()
  if (compactPhoneLayoutActive()) {
    return
  }
  dragging = true
  activePointerId = event.pointerId
  startPointerX = event.clientX
  startPointerY = event.clientY
  startPosX = posX.value ?? 0
  startPosY = posY.value ?? 0
  windowEl.value?.setPointerCapture?.(event.pointerId)
  document.addEventListener('pointermove', onPointerMove)
  document.addEventListener('pointerup', onPointerUp)
  document.addEventListener('pointercancel', onPointerUp)
  event.preventDefault()
}

function onPointerMove(event) {
  if (!dragging) return
  if (activePointerId !== null && event.pointerId !== activePointerId) return
  const dx = event.clientX - startPointerX
  const dy = event.clientY - startPointerY
  posX.value = startPosX + dx
  posY.value = startPosY + dy
  clampPosition()
}

function onPointerUp(event) {
  if (activePointerId !== null && event.pointerId !== activePointerId) return
  dragging = false
  activePointerId = null
  document.removeEventListener('pointermove', onPointerMove)
  document.removeEventListener('pointerup', onPointerUp)
  document.removeEventListener('pointercancel', onPointerUp)
}

function onResize() {
  clampPosition()
}

onMounted(() => {
  resolveInitialPosition()
  if (windowEl.value) {
    windowEl.value.addEventListener('pointerdown', onPointerDown)
  }
  window.addEventListener('resize', onResize)
  window.visualViewport?.addEventListener('resize', onResize)
})

onBeforeUnmount(() => {
  if (windowEl.value) {
    windowEl.value.removeEventListener('pointerdown', onPointerDown)
  }
  document.removeEventListener('pointermove', onPointerMove)
  document.removeEventListener('pointerup', onPointerUp)
  document.removeEventListener('pointercancel', onPointerUp)
  window.removeEventListener('resize', onResize)
  window.visualViewport?.removeEventListener('resize', onResize)
})
</script>

<style scoped>
.draggable-window {
  position: absolute;
  pointer-events: auto;
  max-width: calc(100vw - 28px);
  max-height: var(--window-max-height, calc(100vh - 110px));
  max-height: var(--window-max-height, calc(100dvh - 110px));
}

.draggable-window :deep(.window-title) {
  touch-action: none;
}

.draggable-window :deep(.window-shell) {
  max-height: var(--window-max-height, calc(100vh - 110px));
  max-height: var(--window-max-height, calc(100dvh - 110px));
  overflow: hidden;
}

.draggable-window :deep(.window-body) {
  overflow-y: auto;
  max-height: calc(var(--window-max-height, calc(100vh - 110px)) - 40px);
  max-height: calc(var(--window-max-height, calc(100dvh - 110px)) - 40px);
  -webkit-overflow-scrolling: touch;
  overscroll-behavior: contain;
}

@media (max-width: 1180px) {
  .draggable-window {
    max-width: calc(100vw - 18px);
  }
}

@media (max-width: 640px), (max-width: 960px) and (max-height: 520px) {
  .draggable-window {
    position: fixed;
    left: max(8px, env(safe-area-inset-left)) !important;
    right: max(8px, env(safe-area-inset-right)) !important;
    top: calc(54px + env(safe-area-inset-top)) !important;
    bottom: calc(var(--mobile-taskbar-height, 92px) + env(safe-area-inset-bottom) + 8px) !important;
    width: auto !important;
    max-width: none;
  }

  .draggable-window :deep(.window-shell) {
    display: flex;
    flex-direction: column;
    height: 100%;
    max-height: none;
  }

  .draggable-window :deep(.window-title) {
    min-height: 36px;
    cursor: default;
  }

  .draggable-window :deep(.window-body) {
    flex: 1;
    min-height: 0;
    max-height: none;
  }
}

@media (max-width: 960px) and (max-height: 520px) {
  .draggable-window {
    top: calc(8px + env(safe-area-inset-top)) !important;
    bottom: calc(var(--mobile-taskbar-height, 46px) + env(safe-area-inset-bottom) + 8px) !important;
  }
}
</style>
