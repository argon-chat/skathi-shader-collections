<script setup lang="ts">
const paths = {
  book: "M12 6c-3-2-6-2-10-1v14c4-1 7-1 10 1 3-2 6-2 10-1V5c-4-1-7-1-10 1Zm0 0v14",
  external: "M5 19 19 5M6 5h13v13",
  expand: "M4 9V4h5m6 0h5v5m0 6v5h-5m-6 0H4v-5",
  collapse: "M9 4v5H4m16 0h-5V4m0 16v-5h5M4 15h5v5",
  play: "M6 4.5q0-1.6 1.5-.8L20 11.2q1.2.8 0 1.6L7.5 20.3Q6 21 6 19.5Z",
  pause: "M6 4h3v16H6zM15 4h3v16h-3z",
  previous: "M5 5v14M19 5 7 12l12 7z",
  next: "M19 5v14M5 5l12 7-12 7z",
  components: "m12 2 4 4-4 4-4-4zM6 8l4 4-4 4-4-4zm12 0 4 4-4 4-4-4zm-6 6 4 4-4 4-4-4z",
  code: "m7 7-5 5 5 5m10-10 5 5-5 5M14 4l-4 16",
  copy: "M9 9h12v12H9zM15 5V3H3v12h2",
  check: "m4 12 5 5L20 6",
  grid: "M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z",
  back: "M20 12H4m7-7-7 7 7 7",
  reset: "M3 11a9 9 0 1 1 2.4 7.1M3 4v7h7",
  sliders: "M3 7h3m5 0h10M3 17h10m5 0h3M11 7a2.5 2.5 0 1 1-5 0 2.5 2.5 0 1 1 5 0Zm7 10a2.5 2.5 0 1 1-5 0 2.5 2.5 0 1 1 5 0Z",
  plus: "M5 12h14M12 5v14",
  minus: "M5 12h14",
  down: "m6 9 6 6 6-6",
};

defineProps<{ name: keyof typeof paths }>();
</script>

<template>
  <svg
    viewBox="0 0 24 24" class="icon" aria-hidden="true"
    :fill="['pause', 'play', 'previous', 'next'].includes(name) ? 'currentColor' : 'none'"
    stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"
  >
    <path :d="paths[name]" />
  </svg>
</template>

<style>
.icon {
  width: 16px;
  height: 16px;
  flex-shrink: 0;
  pointer-events: none;
}
</style>
