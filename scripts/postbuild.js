import 'dotenv/config';
import { sendTelemetry } from './telemetry.js';

async function run() {
  if (
    process.env.DISABLE_TELEMETRY === '0' ||
    process.env.DISABLE_TELEMETRY?.toLowerCase() === 'false'
  ) {
    await sendTelemetry('build');
  }
}

run();
