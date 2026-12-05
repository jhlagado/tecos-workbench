import { options } from "preact";

// Preact runs effects after the next paint; React runs them as soon as a click
// or key has rendered. Radix attaches its Escape and arrow-key handlers in
// effects, so under Preact's default a key pressed in the frame a menu opens
// is lost. Running effects in a microtask after rendering gives React's
// timing. Remove this file and its import when switching to React.
options.requestAnimationFrame = (flush) => queueMicrotask(flush);
