import { renderRouter } from 'expo-router/testing-library';
import { expect, test } from 'vitest';

test('opening the root route displays the Selectrica home screen', async () => {
  const app = await renderRouter('./src/app', { initialUrl: '/' });
  expect(app.getPathname()).toBe('/');
  expect(await app.findByText('selectrica')).toBeDefined();
});

import { it as itFail, expect as expectFail } from 'vitest';
itFail('disposable failure', () => expectFail(1).toBe(2));
