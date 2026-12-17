"use strict";

const { randomBytes, createHash, createPublicKey, verify, timingSafeEqual } = require("node:crypto");

const SESSION_COOKIE = "__Host-devops-session";
const LOGIN_COOKIE = "__Host-devops-login";
const LOGIN_TTL = 300;

class InvalidSession extends Error {}
class InvalidCallback extends Error {}

function response(status, body, extraHeaders = {}) {
  return {
    status: String(status),
    headers: {
      "cache-control": [{ key: "Cache-Control", value: "no-store" }],
      "content-type": [{ key: "Content-Type", value: "text/plain; charset=utf-8" }],
      ...extraHeaders,
    },
    body,
  };
}

function cookie(name, value, maxAge) {
  return {
    key: "Set-Cookie",
    value: `${name}=${value}; Path=/; Max-Age=${maxAge}; Secure; HttpOnly; SameSite=Lax`,
  };
}

function redirect(url, cookies = []) {
  return response(302, "", {
    location: [{ key: "Location", value: url }],
    "set-cookie": cookies,
  });
}

function apiError(status, message) {
  return response(status, JSON.stringify({ error: message }), {
    "content-type": [{ key: "Content-Type", value: "application/json; charset=utf-8" }],
  });
}

function readCookies(request) {
  const cookies = new Map();
  for (const header of request.headers.cookie || []) {
    for (const pair of header.value.split(";")) {
      const separator = pair.indexOf("=");
      if (separator > 0) {
        const name = pair.slice(0, separator).trim();
        if (name !== SESSION_COOKIE && name !== LOGIN_COOKIE) {
          continue;
        }
        if (cookies.has(name)) {
          throw new InvalidSession("Duplicate cookie");
        }
        cookies.set(name, pair.slice(separator + 1).trim());
      }
    }
  }
  return cookies;
}

function safePath(path) {
  // Restrict post-login redirects to paths on the configured site.
  return typeof path === "string" && path.startsWith("/") && !path.startsWith("//") && !/[\\\r\n]/.test(path);
}

function sameValue(left, right) {
  if (typeof left !== "string" || typeof right !== "string") {
    return false;
  }
  const a = Buffer.from(left);
  const b = Buffer.from(right);
  return a.length === b.length && timingSafeEqual(a, b);
}

function decodeJson(value, ErrorType) {
  try {
    return JSON.parse(Buffer.from(value, "base64url").toString("utf8"));
  } catch {
    throw new ErrorType("Invalid authentication encoding");
  }
}

function createHandler(
  config,
  { fetch: fetchJson = globalThis.fetch, now = () => Date.now(), logger = console, readServices } = {},
) {
  const site = new URL(config.site_url);
  const callbackUri = `${site.origin}/oauth2/callback`;
  const issuer = `https://cognito-idp.${config.region}.amazonaws.com/${config.user_pool_id}`;
  const cognito = `https://${config.domain}.auth.${config.region}.amazoncognito.com`;
  let cachedKeys;
  let keysFetchedAt = 0;

  async function requestJson(url, options = {}) {
    const result = await fetchJson(url, {
      ...options,
      redirect: "error",
      signal: AbortSignal.timeout(1500),
    });
    if (!result.ok) {
      // Do not log Cognito response bodies: they can contain credentials.
      throw new Error(`Cognito HTTP ${result.status}`);
    }
    return result.json();
  }

  async function validateToken(token, nonce) {
    if (typeof token !== "string" || token.length > 3800) {
      throw new InvalidSession("Invalid session size");
    }
    const parts = token.split(".");
    if (parts.length !== 3 || parts.some((part) => !/^[A-Za-z0-9_-]+$/.test(part))) {
      throw new InvalidSession("Invalid token format");
    }
    const header = decodeJson(parts[0], InvalidSession);
    const claims = decodeJson(parts[1], InvalidSession);
    const seconds = Math.floor(now() / 1000);
    if (
      !header ||
      header.alg !== "RS256" ||
      typeof header.kid !== "string" ||
      !claims ||
      claims.iss !== issuer ||
      claims.aud !== config.client_id ||
      claims.token_use !== "id" ||
      typeof claims.sub !== "string" ||
      !claims.sub ||
      !Number.isFinite(claims.exp) ||
      claims.exp <= seconds ||
      !Number.isFinite(claims.iat) ||
      claims.iat > seconds + 60 ||
      (claims.nbf !== undefined && (!Number.isFinite(claims.nbf) || claims.nbf > seconds)) ||
      (nonce !== undefined && !sameValue(claims.nonce, nonce))
    ) {
      throw new InvalidSession("Invalid token claims");
    }

    const findKey = () =>
      cachedKeys?.find(
        (key) => key.kid === header.kid && key.kty === "RSA" && key.alg === "RS256" && key.use === "sig",
      );
    // Refresh on rotation, but don't let arbitrary key IDs force an HTTPS call on every request.
    if (!cachedKeys || now() - keysFetchedAt >= 3600000 || (!findKey() && now() - keysFetchedAt >= 60000)) {
      const jwks = await requestJson(`${issuer}/.well-known/jwks.json`);
      if (!Array.isArray(jwks.keys)) {
        throw new Error("Invalid Cognito signing key response");
      }
      cachedKeys = jwks.keys;
      keysFetchedAt = now();
    }
    const jwk = findKey();
    if (
      !jwk ||
      !verify(
        "RSA-SHA256",
        Buffer.from(`${parts[0]}.${parts[1]}`),
        createPublicKey({ key: jwk, format: "jwk" }),
        Buffer.from(parts[2], "base64url"),
      )
    ) {
      throw new InvalidSession("Invalid token signature");
    }
    return claims;
  }

  function startLogin(request) {
    const state = randomBytes(32).toString("base64url");
    const verifier = randomBytes(32).toString("base64url");
    const nonce = randomBytes(32).toString("base64url");
    const path = request.uri + (request.querystring ? `?${request.querystring}` : "");
    // Keep the transaction cookie comfortably below the browser's 4 KiB limit.
    const returnTo = safePath(path) && path.length <= 1024 ? path : "/";
    const transaction = Buffer.from(
      JSON.stringify({
        state,
        verifier,
        nonce,
        returnTo,
        createdAt: Math.floor(now() / 1000),
      }),
    ).toString("base64url");
    const url = new URL(`${cognito}/oauth2/authorize`);
    url.search = new URLSearchParams({
      client_id: config.client_id,
      response_type: "code",
      scope: "openid email profile",
      redirect_uri: callbackUri,
      state,
      nonce,
      code_challenge_method: "S256",
      code_challenge: createHash("sha256").update(verifier).digest("base64url"),
    }).toString();
    return redirect(url.href, [cookie(SESSION_COOKIE, "", 0), cookie(LOGIN_COOKIE, transaction, LOGIN_TTL)]);
  }

  async function callback(request, cookies) {
    const query = new URLSearchParams(request.querystring);
    const encoded = cookies.get(LOGIN_COOKIE);
    if (!encoded || encoded.length > 3800) {
      throw new InvalidCallback("Missing login transaction");
    }
    const transaction = decodeJson(encoded, InvalidCallback);
    const seconds = Math.floor(now() / 1000);
    if (
      !transaction ||
      !sameValue(query.get("state"), transaction.state) ||
      !Number.isFinite(transaction.createdAt) ||
      transaction.createdAt > seconds ||
      seconds - transaction.createdAt >= LOGIN_TTL ||
      !/^[A-Za-z0-9_-]{43}$/.test(transaction.verifier) ||
      !/^[A-Za-z0-9_-]{43}$/.test(transaction.nonce) ||
      !safePath(transaction.returnTo)
    ) {
      throw new InvalidCallback("Invalid login transaction");
    }
    if (
      query.has("error") ||
      query.getAll("code").length !== 1 ||
      query.getAll("state").length !== 1 ||
      !query.get("code")
    ) {
      throw new InvalidCallback("Cognito did not return an authorization code");
    }
    const tokens = await requestJson(`${cognito}/oauth2/token`, {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({
        grant_type: "authorization_code",
        client_id: config.client_id,
        redirect_uri: callbackUri,
        code: query.get("code"),
        code_verifier: transaction.verifier,
      }).toString(),
    });
    const claims = await validateToken(tokens.id_token, transaction.nonce);
    return redirect(`${site.origin}${transaction.returnTo}`, [
      cookie(SESSION_COOKIE, tokens.id_token, Math.floor(claims.exp - seconds)),
      cookie(LOGIN_COOKIE, "", 0),
    ]);
  }

  return async function handler(event) {
    const request = event.Records[0].cf.request;
    const isApi = request.uri === "/api" || request.uri.startsWith("/api/");
    const isServices = request.uri === "/services.json";
    try {
      // Always use the registered hostname, including for CloudFront-domain requests.
      if (request.headers.host?.[0]?.value !== site.host) {
        if (isApi) {
          return apiError(403, "Use the website hostname for API requests.");
        }
        return redirect(site.origin);
      }
      if (request.uri === "/api") {
        return redirect(`${site.origin}/api/${request.querystring ? `?${request.querystring}` : ""}`);
      }
      if (isApi) {
        // SameSite alone does not prevent CSRF from sibling subdomains.
        if (
          !["GET", "HEAD", "OPTIONS"].includes(request.method) &&
          (request.headers.origin?.length !== 1 || request.headers.origin[0].value !== site.origin)
        ) {
          logger.warn("Rejected cross-origin API mutation");
          return apiError(403, "API mutations require the website Origin.");
        }
      }
      const cookies = readCookies(request);
      if (request.uri === "/oauth2/callback") {
        return await callback(request, cookies);
      }
      if (request.uri === "/logout") {
        const url = new URL(`${cognito}/logout`);
        url.search = new URLSearchParams({
          client_id: config.client_id,
          logout_uri: `${site.origin}/`,
        }).toString();
        return redirect(url.href, [cookie(SESSION_COOKIE, "", 0), cookie(LOGIN_COOKIE, "", 0)]);
      }
      const session = cookies.get(SESSION_COOKIE);
      if (session) {
        try {
          await validateToken(session);
          if (isServices) {
            if (request.method !== "GET") {
              return apiError(405, "Service navigation only supports GET.");
            }
            return response(200, JSON.stringify(await readServices()), {
              "content-type": [{ key: "Content-Type", value: "application/json; charset=utf-8" }],
            });
          }
          if (isApi) {
            // Replace any caller-supplied identity with the verified web session.
            request.headers.authorization = [{ key: "Authorization", value: session }];
            delete request.headers.cookie;
            request.uri = request.uri.slice("/api".length) || "/";
          }
          return request;
        } catch (error) {
          if (!(error instanceof InvalidSession)) {
            throw error;
          }
          logger.warn("Rejected invalid or expired web session");
        }
      }
      if (isApi || isServices) {
        return apiError(401, "Sign in on the website before calling the API.");
      }
      return startLogin(request);
    } catch (error) {
      if (error instanceof InvalidCallback || error instanceof InvalidSession) {
        logger.warn("Rejected invalid authentication callback or cookies");
        return response(400, "Invalid or expired sign-in. Return to / to try again.", {
          "set-cookie": [cookie(SESSION_COOKIE, "", 0), cookie(LOGIN_COOKIE, "", 0)],
        });
      }
      logger.error("Web authentication failed", { name: error.name, message: error.message });
      if (isServices) {
        return apiError(503, "Service navigation is temporarily unavailable.");
      }
      return response(503, "Sign-in is temporarily unavailable. Please try again.", {
        "retry-after": [{ key: "Retry-After", value: "5" }],
      });
    }
  };
}

module.exports = { createHandler };
