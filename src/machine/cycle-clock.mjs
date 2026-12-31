/**
 * @file Simple cycle-based scheduler for platform runtimes.
 */
/**
 * Schedules callbacks to run at specific cycle counts.
 */
export class CycleClock {
  nowCycles = 0;
  nextId = 1;
  queue = [];
  now() {
    return this.nowCycles;
  }
  reset() {
    this.nowCycles = 0;
    this.nextId = 1;
    this.queue = [];
  }
  scheduleAt(at, callback) {
    const event = {
      id: this.nextId++,
      at: Math.max(0, at),
      callback,
    };
    this.insertEvent(event);
    return event.id;
  }
  scheduleIn(delta, callback) {
    return this.scheduleAt(this.nowCycles + Math.max(0, delta), callback);
  }
  scheduleEvery(interval, callback) {
    const safeInterval = Math.max(1, interval);
    const event = {
      id: this.nextId++,
      at: this.nowCycles + safeInterval,
      interval: safeInterval,
      callback,
    };
    this.insertEvent(event);
    return event.id;
  }
  cancel(id) {
    const index = this.queue.findIndex((event) => event.id === id);
    if (index === -1) {
      return false;
    }
    this.queue.splice(index, 1);
    return true;
  }
  advance(cycles) {
    if (cycles <= 0) {
      return;
    }
    this.nowCycles += cycles;
    while (this.queue.length > 0) {
      const next = this.queue[0];
      if (!next) {
        break;
      }
      if (next.at > this.nowCycles) {
        break;
      }
      this.queue.shift();
      next.callback();
      if (next.interval !== undefined && next.interval > 0) {
        next.at += next.interval;
        this.insertEvent(next);
      }
    }
  }
  insertEvent(event) {
    if (this.queue.length === 0) {
      this.queue.push(event);
      return;
    }
    const index = this.queue.findIndex((item) => item.at > event.at);
    if (index === -1) {
      this.queue.push(event);
    } else {
      this.queue.splice(index, 0, event);
    }
  }
}
