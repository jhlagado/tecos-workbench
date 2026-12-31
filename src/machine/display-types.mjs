// Adapted from debug80-runtime platforms/tec-common/index.js (GPL).
export function microsecondsToClocks(clockHz, microseconds) {
  return Math.max(1, Math.round((clockHz * microseconds) / 1000000));
}

export function millisecondsToClocks(clockHz, milliseconds) {
  return Math.max(1, Math.round((clockHz * milliseconds) / 1000));
}
