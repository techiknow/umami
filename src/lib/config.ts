import { isRelationalOnly } from '@/lib/db';

export type Config = {
  cloudMode: boolean;
  faviconUrl?: string;
  linksUrl?: string;
  pixelsUrl?: string;
  privateMode: boolean;
  sessionDeletionEnabled: boolean;
  telemetryDisabled: boolean;
  trackerScriptName?: string;
  updatesDisabled: boolean;
};

/**
 * Server-side only. Reads runtime environment values that the client needs.
 * Must be called at request time (not build time) so Docker/runtime env is honored.
 */
function isEnabledByDefault(value: string | undefined): boolean {
  if (value === undefined || value === '') {
    return true;
  }

  return value !== '0' && value.toLowerCase() !== 'false';
}

export function getConfig(): Config {
  return {
    cloudMode: !!process.env.CLOUD_MODE,
    faviconUrl: process.env.FAVICON_URL,
    linksUrl: process.env.LINKS_URL,
    pixelsUrl: process.env.PIXELS_URL,
    privateMode: isEnabledByDefault(process.env.PRIVATE_MODE),
    sessionDeletionEnabled: isRelationalOnly(),
    telemetryDisabled: isEnabledByDefault(process.env.DISABLE_TELEMETRY),
    trackerScriptName: process.env.TRACKER_SCRIPT_NAME,
    updatesDisabled: isEnabledByDefault(process.env.DISABLE_UPDATES),
  };
}
