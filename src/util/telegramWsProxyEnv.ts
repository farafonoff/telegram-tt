/**
 * Build-time env for MTProto WebSocket/HTTP fallback via a self-hosted proxy (see getDC in gramjs Utils).
 * Kept in one module so webpack CSP and the runtime bundle stay aligned.
 */

export function getTelegramWsProxyHost(): string {
  return process.env.TELEGRAM_WS_PROXY_HOST?.trim() ?? '';
}

export function telegramWsProxyPortNumber(): number {
  const raw = Number(process.env.TELEGRAM_WS_PROXY_PORT);
  return Number.isFinite(raw) && raw > 0 ? Math.floor(raw) : 443;
}

/**
 * wss/https vs ws/http for proxy URLs. If TELEGRAM_WS_PROXY_TLS is unset, defaults to TLS when port is 443.
 */
export function telegramWsProxyUsesTls(): boolean {
  const raw = process.env.TELEGRAM_WS_PROXY_TLS?.trim().toLowerCase() ?? '';
  if (raw === '0' || raw === 'false' || raw === 'off') {
    return false;
  }
  if (raw === '1' || raw === 'true' || raw === 'on') {
    return true;
  }
  return telegramWsProxyPortNumber() === 443;
}

/** Use the GramJS worker script URL as proxy host/port/TLS (fixes localhost vs 127.0.0.1 CSP mismatches). */
export function useTelegramWsProxyPageOrigin(): boolean {
  return process.env.TELEGRAM_WS_PROXY_USE_PAGE_ORIGIN === '1';
}

/**
 * Extra connect-src tokens for CSP (webpack). Empty when using page origin (`'self'` is enough).
 */
export function buildTelegramWsProxyCspConnect(): string {
  if (useTelegramWsProxyPageOrigin()) {
    return '';
  }
  const host = getTelegramWsProxyHost();
  if (!host) {
    return '';
  }
  const port = telegramWsProxyPortNumber();
  const tls = telegramWsProxyUsesTls();
  const altHost = host === '127.0.0.1' ? 'localhost' : host === 'localhost' ? '127.0.0.1' : undefined;

  const origins = new Set<string>();
  const addForHost = (h: string) => {
    if (tls) {
      const auth = port === 443 ? h : `${h}:${port}`;
      origins.add(`wss://${auth}`);
      origins.add(`https://${auth}`);
    } else {
      const auth = port === 80 ? h : `${h}:${port}`;
      origins.add(`ws://${auth}`);
      origins.add(`http://${auth}`);
    }
  };

  addForHost(host);
  if (altHost) {
    addForHost(altHost);
  }

  return [...origins].join(' ');
}
