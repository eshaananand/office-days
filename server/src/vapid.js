// VAPID: the signed "who is sending this" header every Web Push request
// needs. Uses only WebCrypto, which Workers and node both provide.

const encoder = new TextEncoder();

export function base64url(bytes) {
  let binary = '';
  for (const b of new Uint8Array(bytes)) binary += String.fromCharCode(b);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

/**
 * Authorization header value for a push to `endpoint`.
 * `privateJwk` is the P-256 private key as a JWK string; `publicKey` is the
 * matching public key in base64url (the same one the browser subscribed with).
 */
export async function vapidAuthorization(endpoint, { privateJwk, publicKey, subject, now = Date.now() }) {
  const header = base64url(encoder.encode(JSON.stringify({ typ: 'JWT', alg: 'ES256' })));
  const claims = base64url(
    encoder.encode(
      JSON.stringify({
        aud: new URL(endpoint).origin,
        exp: Math.floor(now / 1000) + 12 * 60 * 60,
        sub: subject,
      }),
    ),
  );
  const key = await crypto.subtle.importKey(
    'jwk',
    JSON.parse(privateJwk),
    { name: 'ECDSA', namedCurve: 'P-256' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign(
    { name: 'ECDSA', hash: 'SHA-256' },
    key,
    encoder.encode(`${header}.${claims}`),
  );
  return `vapid t=${header}.${claims}.${base64url(signature)}, k=${publicKey}`;
}
