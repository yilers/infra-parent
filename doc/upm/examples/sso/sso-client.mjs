// 这两个函数可用于内嵌 HTML，也可以在 Vue 登录页和回调页中导入。
const stateKey = 'upm:sso:state';

async function readResult(response) {
  const result = await response.json();
  if (!response.ok || result.code !== 200) {
    throw new Error(result.msg || '单点登录失败，请重新发起登录');
  }
  return result.data;
}

export async function startSso(apiBase = '') {
  const config = await readResult(await fetch(`${apiBase}/sso/config`));
  const state = crypto.randomUUID();
  sessionStorage.setItem(stateKey, state);
  const target = new URL(config.authorizeUrl);
  const route = target.hash.slice(1).split('?')[0];
  const params = new URLSearchParams({ client: config.client, redirect: config.callbackUrl, state });
  target.hash = `${route}?${params}`;
  location.assign(target.toString());
}

export async function finishSso(apiBase = '') {
  const url = new URL(location.href);
  const ticket = url.searchParams.get('ticket');
  const state = url.searchParams.get('state');
  url.searchParams.delete('ticket');
  url.searchParams.delete('state');
  history.replaceState(history.state, '', url.pathname + url.search + url.hash);

  if (!ticket || !state || state !== sessionStorage.getItem(stateKey)) {
    throw new Error('登录回调校验失败，请重新发起登录');
  }
  sessionStorage.removeItem(stateKey);
  const token = await readResult(await fetch(`${apiBase}/sso/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ ticket }),
  }));
  if (!token?.tokenName || !token.tokenValue) {
    throw new Error('业务服务未返回登录凭证');
  }
  return token;
}

export function tokenHeaders(token) {
  return {
    [token.tokenName]: token.tokenPrefix
      ? `${token.tokenPrefix} ${token.tokenValue}`
      : token.tokenValue,
  };
}
