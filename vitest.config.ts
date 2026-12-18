import { defineConfig } from 'vitest/config';
import { reactNative } from 'vitest-native';
import { jestCompatSetup, jestMockTransform } from 'vitest-native/jest-compat';

export default defineConfig({
  test: {
    projects: [
      {
        test: {
          name: 'logic',
          include: ['src/**/*.test.ts', 'test/**/*.test.ts'],
        },
      },
      {
        // expo-router/testing-library calls jest.mock and jest.useFakeTimers itself, so the
        // screen tests need the jest-compat layer until Expo supports Vitest (expo/expo#39654).
        plugins: [reactNative({ platform: 'android' }), jestMockTransform()],
        test: {
          name: 'mobile',
          include: ['test/mobile/**/*.test.tsx'],
          environment: 'node',
          setupFiles: [jestCompatSetup],
        },
      },
    ],
  },
});
