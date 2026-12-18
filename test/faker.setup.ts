// Seeds faker before each test of both Vitest projects, so generated test data is the same on every run.
// The reference date fixes `faker.date.recent()` and its siblings, which otherwise follow the wall clock.
import { faker } from '@faker-js/faker/locale/en';
import { beforeEach } from 'vitest';

beforeEach(() => {
  faker.seed(20261218);
  faker.setDefaultRefDate(new Date('2026-01-01T00:00:00.000Z'));
});
