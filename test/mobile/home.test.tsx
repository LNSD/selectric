import { expect, test } from '@jest/globals';
import { renderRouter } from 'expo-router/testing-library';

test('opening the root route displays the Selectrica home screen', async () => {
  const app = await renderRouter('./src/app', { initialUrl: '/' });
  expect(app.getPathname()).toBe('/');
  expect(await app.findByText('selectrica')).toBeDefined();
});
