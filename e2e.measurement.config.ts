import type { E2EConfig } from 'e2e';
import base from './e2e.config';

export default {
  ...base,
  tests: ['tools/measurement/**/*.e2e.ts'],
  workers: 1,
  actionTimeout: 20_000,
  assertionTimeout: 20_000,
} satisfies E2EConfig;
