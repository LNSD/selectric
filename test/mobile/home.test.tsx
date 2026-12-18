import { screen } from '@testing-library/react-native';
import { expect, test } from 'vitest';
import { renderApp } from './render-app';

test('opening the root route displays the Selectrica home screen', async () => {
  const app = await renderApp({ initialUrl: '/' });
  expect(app.getPathname()).toBe('/');
  expect(await screen.findByText('selectrica')).toBeOnTheScreen();
});
