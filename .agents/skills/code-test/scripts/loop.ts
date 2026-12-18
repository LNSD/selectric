// What mobile-loop and android-loop share: the gates every pass starts with, and the driver that
// runs a pass once, or again on every save to a file the gates read.
import { watch } from 'node:fs';

export const GATES = ['fmt-check', 'check', 'lint', 'test', 'test-mobile'];

const WATCHED_DIRECTORIES = ['src', 'test', 'assets'];
const WATCHED_FILES = new Set([
  'app.json',
  'package.json',
  'tsconfig.json',
  'vitest.config.ts',
  'biome.json',
  'justfile',
]);

let pending = false;

// True when a save arrived during the current pass: the pass should stop at its next step.
export function superseded(): boolean {
  return pending;
}

// Runs `pass`. With `once`, calls `done` with its exit code; otherwise runs it again after each save.
export function watchAndRun(
  pass: () => Promise<number>,
  once: boolean,
  done: (exitCode: number) => void,
): void {
  let running = false;
  let timer: ReturnType<typeof setTimeout> | undefined;

  async function run(): Promise<void> {
    // A save during a pass sets `pending`: the pass stops as superseded at its next step,
    // and the loop below starts one fresh pass rather than a second run in parallel.
    pending = true;
    if (running) return;
    running = true;
    let exitCode = 0;
    while (pending) {
      pending = false;
      exitCode = await pass();
    }
    running = false;
    done(exitCode);
  }

  function schedule(): void {
    clearTimeout(timer);
    timer = setTimeout(run, 250);
  }

  if (!once) {
    for (const directory of WATCHED_DIRECTORIES) {
      watch(directory, { recursive: true }, schedule);
    }
    watch('.', (_, name) => {
      if (name && WATCHED_FILES.has(name)) schedule();
    });
  }
  run();
}
