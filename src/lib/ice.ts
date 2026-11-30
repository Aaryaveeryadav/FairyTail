/**
 * WebRTC ICE server configuration.
 *
 * By default we use Google's public STUN servers, which work for most
 * home/mobile networks. For calls behind strict firewalls / corporate NATs
 * you need a TURN server — configure it via the VITE_RTC_ICE_SERVERS env var
 * (a JSON array) in your .env.local, e.g.:
 *
 *   VITE_RTC_ICE_SERVERS=[{"urls":"stun:stun.l.google.com:19302"},{"urls":"turn:turn.example.com:3478","username":"user","credential":"pass"}]
 *
 * Running your own TURN server is the only reliable way to punch through
 * NATs that block direct peer connections.
 */
export function getIceServers(): RTCIceServer[] {
  const raw = import.meta.env.VITE_RTC_ICE_SERVERS as string | undefined;

  if (raw) {
    try {
      const parsed = JSON.parse(raw);
      if (Array.isArray(parsed) && parsed.length > 0) {
        return parsed as RTCIceServer[];
      }
      console.warn('VITE_RTC_ICE_SERVERS is set but not a non-empty JSON array.');
    } catch {
      console.warn('VITE_RTC_ICE_SERVERS is not valid JSON. Falling back to STUN.');
    }
  }

  return [
    { urls: 'stun:stun.l.google.com:19302' },
    { urls: 'stun:stun1.l.google.com:19302' },
  ];
}
