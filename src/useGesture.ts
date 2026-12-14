import { ref } from "vue";
import type { Gesture } from "./gallery";

// Only pointer gestures cross the JS boundary. The GPU clock advances waves
// and the sticker's spring after release without per-frame style writes.
export function useGesture() {
  const gesture = ref<Gesture>();
  let drag: { id: number; x: number; y: number; unit: number; start: number } | undefined;

  function wave(event: MouseEvent) {
    if (!(event.currentTarget instanceof HTMLElement)) return;
    gesture.value = {
      x: event.offsetX / event.currentTarget.clientWidth,
      y: event.offsetY / event.currentTarget.clientHeight,
      time: performance.now() / 1000,
    };
  }

  function grab(event: PointerEvent, scale: number) {
    if (!(event.currentTarget instanceof HTMLElement) || event.button !== 0) return;
    const { clientWidth, clientHeight } = event.currentTarget;
    const unit = 2 / Math.min(clientWidth, clientHeight);
    const x = (event.offsetX - clientWidth / 2) * unit;
    const y = (event.offsetY - clientHeight / 2) * unit;
    if (Math.hypot(x, y) > scale) return;
    event.currentTarget.setPointerCapture(event.pointerId);
    drag = { id: event.pointerId, x: event.clientX, y: event.clientY, unit, start: performance.now() };
    gesture.value = { x, y, time: -1 };
  }

  function release(event: PointerEvent) {
    if (!drag || drag.id !== event.pointerId) return;
    const now = performance.now();
    const x = (event.clientX - drag.x) * drag.unit;
    const y = (event.clientY - drag.y) * drag.unit;
    const rate = Math.min(7, 1000 / Math.max(1, now - drag.start));
    gesture.value = { x, y, vx: x * rate, vy: y * rate, time: now / 1000 };
    drag = undefined;
  }

  function clearGesture() {
    drag = undefined;
    gesture.value = undefined;
  }

  return { gesture, wave, grab, release, clearGesture };
}
