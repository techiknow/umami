import { CURRENT_VERSION, TELEMETRY_PIXEL } from '@/lib/constants';

export async function GET() {
  const telemetryExplicitlyEnabled =
    process.env.DISABLE_TELEMETRY === '0' ||
    process.env.DISABLE_TELEMETRY?.toLowerCase() === 'false';
  const privateModeExplicitlyDisabled =
    process.env.PRIVATE_MODE === '0' || process.env.PRIVATE_MODE?.toLowerCase() === 'false';

  if (
    process.env.NODE_ENV !== 'production' ||
    !telemetryExplicitlyEnabled ||
    !privateModeExplicitlyDisabled
  ) {
    return new Response('/* telemetry disabled */', {
      headers: {
        'content-type': 'text/javascript',
      },
    });
  }

  const script = `
    (()=>{const i=document.createElement('img');
      i.setAttribute('src','${TELEMETRY_PIXEL}?v=${CURRENT_VERSION}');
      i.setAttribute('style','width:0;height:0;position:absolute;pointer-events:none;');
      document.body.appendChild(i);})();
  `;

  return new Response(script.replace(/\s\s+/g, ''), {
    headers: {
      'content-type': 'text/javascript',
    },
  });
}
