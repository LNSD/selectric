// Runs the gates and both test suites, once with --once or again on every save.
// The latest result is written to .expo/mobile-loop/latest.json.
import { spawn } from 'node:child_process';
import { mkdirSync, watch, writeFileSync } from 'node:fs';

type Status = 'running' | 'passed' | 'failed' | 'superseded';

interface Step {
  step: string;
  exitCode: number;
  durationMs: number;
}

// The contract of .expo/mobile-loop/latest.json.
interface Report {
  status: Status;
  started: number;
  steps: Step[];
  // The screen tests run in the React Native test renderer; nothing here touches a device.
  renderer: Status | 'pending' | 'not run';
  device: 'unverified';
  durationMs?: number;
  firstFailure?: Step;
}

const STEPS = ['fmt-check', 'check', 'lint', 'test', 'test-mobile'];
const OUTPUT = '.expo/mobile-loop';
const once = process.argv.includes('--once');

let running = false;
let pending = false;
let timer: ReturnType<typeof setTimeout> | undefined;

function runStep(step: string): Promise<number> {
  return new Promise((resolve) => {
    const child = spawn('just', [step], { stdio: 'inherit' });
    child.on('error', (error) => {
      console.error(error);
      // The shell's exit code for a command that could not be started.
      resolve(127);
    });
    // A step killed by a signal has no exit code; report it as a failure.
    child.on('close', (code, signal) => resolve(code ?? (signal ? 128 : 1)));
  });
}

function report(result: Report): void {
  writeFileSync(`${OUTPUT}/latest.json`, `${JSON.stringify(result, null, 2)}\n`);
}

async function iterate(): Promise<number> {
  const started = Date.now();
  const steps: Step[] = [];
  const result: Report = {
    status: 'running',
    started,
    steps,
    renderer: 'pending',
    device: 'unverified',
  };
  report(result);
  for (const step of STEPS) {
    const before = Date.now();
    const exitCode = await runStep(step);
    steps.push({ step, exitCode, durationMs: Date.now() - before });
    if (exitCode !== 0 || pending) break;
  }
  const failed = steps.find((s) => s.exitCode !== 0);
  result.status = failed ? 'failed' : pending ? 'superseded' : 'passed';
  result.renderer = steps.some((s) => s.step === 'test-mobile') ? result.status : 'not run';
  result.durationMs = Date.now() - started;
  if (failed) result.firstFailure = failed;
  report(result);
  const where = failed
    ? ` at ${failed.step} (exit ${failed.exitCode}, ${failed.durationMs} ms)`
    : '';
  console.log(
    `mobile-loop: ${result.status}${where} in ${result.durationMs} ms. Renderer ${result.renderer}; device unverified.`,
  );
  return failed ? failed.exitCode : 0;
}

async function run(): Promise<void> {
  // A save during a pass sets `pending`: the pass stops as superseded at its next step,
  // and the loop below starts one fresh pass rather than a second run in parallel.
  pending = true;
  if (running) return;
  running = true;
  let exitCode = 0;
  while (pending) {
    pending = false;
    exitCode = await iterate();
  }
  running = false;
  if (once) process.exit(exitCode);
}

function schedule(): void {
  clearTimeout(timer);
  timer = setTimeout(run, 250);
}

mkdirSync(OUTPUT, { recursive: true });
if (!once) {
  for (const directory of ['src', 'test', 'assets']) {
    watch(directory, { recursive: true }, schedule);
  }
  const inputs = new Set([
    'app.json',
    'package.json',
    'tsconfig.json',
    'vitest.config.ts',
    'biome.json',
    'justfile',
  ]);
  watch('.', (_, name) => {
    if (name && inputs.has(name)) schedule();
  });
}
run();
