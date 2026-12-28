export type OtpChannel = "whatsapp" | "sms" | "dev";
export type ExternalOtpProvider = "twilio" | "whatsapp" | "msg91";

export class OtpProviderUnavailableError extends Error {}

export interface WhatsAppConfig {
  accessToken: string;
  phoneNumberId: string;
  graphVersion: string;
  templateName: string;
  templateLang: string;
  templateHasButton: boolean;
}

export type TwilioConfig =
  | {
      mode: "messages";
      accountSid: string;
      authUser: string;
      authSecret: string;
      fromNumber?: string;
      messagingServiceSid?: string;
      channel: "sms" | "whatsapp";
    }
  | {
      mode: "verify";
      accountSid: string;
      authUser: string;
      authSecret: string;
      verifyServiceSid: string;
      verifyChannel: "sms" | "whatsapp" | "call";
      channel: "sms" | "whatsapp";
    };

export interface Msg91Config {
  authKey: string;
  templateId: string;
}

export interface DispatchOtpResult {
  channel: OtpChannel;
  provider: ExternalOtpProvider | "dev";
  overrideCodeHash?: string;
}

const PROVIDER_TIMEOUT_MS = 10_000;
const TWILIO_VERIFY_HASH_PREFIX = "twilio_verify:";

export function allowDevOtp(): boolean {
  const env = process.env.NODE_ENV;
  return (
    (env === "development" || env === "test") &&
    process.env.ALLOW_DEV_OTP === "true" &&
    process.env.DISABLE_DEV_OTP !== "true"
  );
}

export function getWhatsAppConfig(): WhatsAppConfig | null {
  if (process.env.DISABLE_WHATSAPP_OTP === "true") return null;
  const accessToken = (process.env.WHATSAPP_ACCESS_TOKEN || "").trim();
  const phoneNumberId = (process.env.WHATSAPP_PHONE_NUMBER_ID || "").trim();
  if (!accessToken || !phoneNumberId) return null;
  return {
    accessToken,
    phoneNumberId,
    graphVersion: (process.env.WHATSAPP_GRAPH_VERSION || "v22.0").trim(),
    templateName: (process.env.WHATSAPP_AUTH_TEMPLATE_NAME || "").trim(),
    templateLang: (process.env.WHATSAPP_AUTH_TEMPLATE_LANG || "en_US").trim(),
    templateHasButton: process.env.WHATSAPP_TEMPLATE_HAS_BUTTON !== "false",
  };
}

export function getTwilioConfig(): TwilioConfig | null {
  if (process.env.DISABLE_TWILIO_OTP === "true") return null;
  const accountSid = (process.env.TWILIO_ACCOUNT_SID || "").trim();
  const authToken = (process.env.TWILIO_AUTH_TOKEN || "").trim();
  const apiKey = (process.env.TWILIO_API_KEY || "").trim();
  const apiSecret = (process.env.TWILIO_API_SECRET || "").trim();

  const authUser = apiKey && apiSecret ? apiKey : accountSid;
  const authSecret = apiKey && apiSecret ? apiSecret : authToken;
  if (!accountSid || !authUser || !authSecret) return null;

  const fromNumber = (
    process.env.TWILIO_FROM_NUMBER ||
    process.env.TWILIO_PHONE_NUMBER ||
    ""
  ).trim();
  const messagingServiceSid = (process.env.TWILIO_MESSAGING_SERVICE_SID || "").trim();
  const verifyServiceSid = (process.env.TWILIO_VERIFY_SERVICE_SID || "").trim();
  const explicitMode = (process.env.TWILIO_MODE || "").trim().toLowerCase();

  const hasMessaging = Boolean(fromNumber || messagingServiceSid);
  const useVerify =
    Boolean(verifyServiceSid) && (explicitMode === "verify" || !hasMessaging);

  if (useVerify && verifyServiceSid) {
    const rawVerifyChannel = (process.env.TWILIO_VERIFY_CHANNEL || "sms")
      .trim()
      .toLowerCase();
    const verifyChannel =
      rawVerifyChannel === "whatsapp" || rawVerifyChannel === "call"
        ? rawVerifyChannel
        : "sms";
    return {
      mode: "verify",
      accountSid,
      authUser,
      authSecret,
      verifyServiceSid,
      verifyChannel,
      channel: verifyChannel === "whatsapp" ? "whatsapp" : "sms",
    };
  }

  if (!hasMessaging) return null;

  return {
    mode: "messages",
    accountSid,
    authUser,
    authSecret,
    fromNumber: fromNumber || undefined,
    messagingServiceSid: messagingServiceSid || undefined,
    channel: fromNumber.toLowerCase().startsWith("whatsapp:") ? "whatsapp" : "sms",
  };
}

function getMsg91Config(): Msg91Config | null {
  const authKey = (process.env.MSG91_AUTH_KEY || "").trim();
  const templateId = (process.env.MSG91_TEMPLATE_ID || "").trim();
  if (!authKey || !templateId) return null;
  return { authKey, templateId };
}

function getConfiguredExternalProviders(): ExternalOtpProvider[] {
  const configured = new Map<ExternalOtpProvider, boolean>([
    ["twilio", Boolean(getTwilioConfig())],
    ["whatsapp", Boolean(getWhatsAppConfig())],
    ["msg91", Boolean(getMsg91Config())],
  ]);

  const rawPreference = (process.env.OTP_PROVIDER || "auto").trim().toLowerCase();
  if (
    rawPreference === "twilio" ||
    rawPreference === "whatsapp" ||
    rawPreference === "msg91"
  ) {
    return configured.get(rawPreference) ? [rawPreference] : [];
  }

  // Default "auto" order keeps Meta WhatsApp primary when configured, falling back
  // seamlessly to Twilio SMS / MSG91 if Meta fails or is disabled.
  const order: ExternalOtpProvider[] = ["whatsapp", "twilio", "msg91"];
  return order.filter((provider) => configured.get(provider));
}

export function hasExternalOtpProvider(): boolean {
  return getConfiguredExternalProviders().length > 0;
}

export function isTwilioVerifyCodeHash(codeHash: string): boolean {
  return codeHash.startsWith(TWILIO_VERIFY_HASH_PREFIX);
}

function twilioBasicAuthHeader(authUser: string, authSecret: string): string {
  const encoded = Buffer.from(`${authUser}:${authSecret}`, "utf8").toString("base64");
  return `Basic ${encoded}`;
}

async function fetchWithTimeout(url: string, init: RequestInit): Promise<globalThis.Response> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), PROVIDER_TIMEOUT_MS);
  try {
    return await fetch(url, { ...init, signal: controller.signal });
  } finally {
    clearTimeout(timer);
  }
}

async function readSafeTwilioErrorTag(resp: globalThis.Response): Promise<string> {
  try {
    const data = (await resp.json()) as { code?: number | string };
    if (data?.code !== undefined) {
      return `HTTP ${resp.status} code=${String(data.code)}`;
    }
  } catch {
    // Ignore unparseable bodies; never echo provider response text that may hold phone numbers.
  }
  return `HTTP ${resp.status}`;
}

async function sendWhatsAppOtp(
  cfg: WhatsAppConfig,
  phoneNumber: string,
  code: string
): Promise<void> {
  const recipient = phoneNumber.replace(/\D/g, "");
  const endpoint = `https://graph.facebook.com/${cfg.graphVersion}/${cfg.phoneNumberId}/messages`;

  const payload = cfg.templateName
    ? {
        messaging_product: "whatsapp",
        to: recipient,
        type: "template",
        template: {
          name: cfg.templateName,
          language: { code: cfg.templateLang },
          components: [
            {
              type: "body",
              parameters: [{ type: "text", text: code }],
            },
            ...(cfg.templateHasButton
              ? [
                  {
                    type: "button",
                    sub_type: "url",
                    index: "0",
                    parameters: [{ type: "text", text: code }],
                  },
                ]
              : []),
          ],
        },
      }
    : {
        messaging_product: "whatsapp",
        recipient_type: "individual",
        to: recipient,
        type: "text",
        text: {
          preview_url: false,
          body: `Your Fixilex verification OTP is *${code}*. Valid for 5 minutes. Do not share this code with anyone.`,
        },
      };

  const resp = await fetchWithTimeout(endpoint, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${cfg.accessToken}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(payload),
  });

  if (!resp.ok) {
    let metaCode: number | undefined;
    try {
      const errJson = (await resp.json()) as { error?: { code?: number } };
      metaCode = errJson?.error?.code;
    } catch {}
    throw new Error(
      metaCode !== undefined
        ? `WhatsApp OTP failed (HTTP ${resp.status} code=${metaCode})`
        : `WhatsApp OTP failed (HTTP ${resp.status})`
    );
  }
}

async function sendTwilioOtp(
  cfg: TwilioConfig,
  phoneNumber: string,
  code: string
): Promise<{ channel: "sms" | "whatsapp"; overrideCodeHash?: string }> {
  const authHeader = twilioBasicAuthHeader(cfg.authUser, cfg.authSecret);

  if (cfg.mode === "verify") {
    const endpoint = `https://verify.twilio.com/v2/Services/${encodeURIComponent(
      cfg.verifyServiceSid
    )}/Verifications`;
    const body = new URLSearchParams({
      To: phoneNumber,
      Channel: cfg.verifyChannel,
    });
    const resp = await fetchWithTimeout(endpoint, {
      method: "POST",
      headers: {
        Authorization: authHeader,
        "Content-Type": "application/x-www-form-urlencoded",
      },
      body: body.toString(),
    });
    if (!resp.ok) {
      const tag = await readSafeTwilioErrorTag(resp);
      throw new Error(`Twilio Verify send failed (${tag})`);
    }
    const payload = (await resp.json()) as { sid?: string };
    if (!payload?.sid) {
      throw new Error("Twilio Verify response missing verification sid");
    }
    return {
      channel: cfg.channel,
      overrideCodeHash: `${TWILIO_VERIFY_HASH_PREFIX}${payload.sid}`,
    };
  }

  const endpoint = `https://api.twilio.com/2010-04-01/Accounts/${encodeURIComponent(
    cfg.accountSid
  )}/Messages.json`;
  const to =
    cfg.channel === "whatsapp" && !phoneNumber.toLowerCase().startsWith("whatsapp:")
      ? `whatsapp:${phoneNumber}`
      : phoneNumber;

  const params = new URLSearchParams({
    To: to,
    Body: `Your Fixilex verification code is ${code}. Valid for 5 minutes. Do not share this code with anyone.`,
  });
  if (cfg.fromNumber) {
    params.set("From", cfg.fromNumber);
  } else if (cfg.messagingServiceSid) {
    params.set("MessagingServiceSid", cfg.messagingServiceSid);
  }

  const resp = await fetchWithTimeout(endpoint, {
    method: "POST",
    headers: {
      Authorization: authHeader,
      "Content-Type": "application/x-www-form-urlencoded",
    },
    body: params.toString(),
  });
  if (!resp.ok) {
    const tag = await readSafeTwilioErrorTag(resp);
    throw new Error(`Twilio SMS send failed (${tag})`);
  }

  return { channel: cfg.channel };
}

async function sendMsg91Otp(
  cfg: Msg91Config,
  phoneNumber: string,
  code: string
): Promise<void> {
  const resp = await fetchWithTimeout("https://control.msg91.com/api/v5/otp", {
    method: "POST",
    headers: {
      authkey: cfg.authKey,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      template_id: cfg.templateId,
      mobile: phoneNumber.replace(/\D/g, ""),
      otp: code,
    }),
  });
  if (!resp.ok) {
    throw new Error(`MSG91 OTP failed (HTTP ${resp.status})`);
  }
}

export async function dispatchOtp(
  phoneNumber: string,
  code: string
): Promise<DispatchOtpResult> {
  const providers = getConfiguredExternalProviders();

  if (providers.length === 0) {
    if (allowDevOtp()) {
      console.log("[DEV OTP] Issued dev OTP challenge (development/test only)");
      return { channel: "dev", provider: "dev" };
    }
    throw new OtpProviderUnavailableError("No OTP provider configured");
  }

  let lastErrorTag = "unknown";
  for (const provider of providers) {
    try {
      if (provider === "twilio") {
        const cfg = getTwilioConfig();
        if (!cfg) continue;
        const result = await sendTwilioOtp(cfg, phoneNumber, code);
        return {
          channel: result.channel,
          provider: "twilio",
          overrideCodeHash: result.overrideCodeHash,
        };
      }
      if (provider === "whatsapp") {
        const cfg = getWhatsAppConfig();
        if (!cfg) continue;
        await sendWhatsAppOtp(cfg, phoneNumber, code);
        return { channel: "whatsapp", provider: "whatsapp" };
      }
      if (provider === "msg91") {
        const cfg = getMsg91Config();
        if (!cfg) continue;
        await sendMsg91Otp(cfg, phoneNumber, code);
        return { channel: "sms", provider: "msg91" };
      }
    } catch (err: any) {
      lastErrorTag = err instanceof Error ? err.message : "provider error";
      console.error(`OTP dispatch failed via ${provider}: ${lastErrorTag}`);
    }
  }

  // Never fall back to dev OTP when external dispatch fails.
  throw new OtpProviderUnavailableError(lastErrorTag);
}

export async function verifyTwilioVerifyChallenge(
  codeHash: string,
  otp: string
): Promise<boolean> {
  if (!isTwilioVerifyCodeHash(codeHash)) return false;
  const cfg = getTwilioConfig();
  if (!cfg || cfg.mode !== "verify") return false;

  const verificationSid = codeHash.slice(TWILIO_VERIFY_HASH_PREFIX.length).trim();
  if (!verificationSid) return false;

  const endpoint = `https://verify.twilio.com/v2/Services/${encodeURIComponent(
    cfg.verifyServiceSid
  )}/VerificationCheck`;
  const params = new URLSearchParams({
    VerificationSid: verificationSid,
    Code: otp,
  });

  let resp: globalThis.Response;
  try {
    resp = await fetchWithTimeout(endpoint, {
      method: "POST",
      headers: {
        Authorization: twilioBasicAuthHeader(cfg.authUser, cfg.authSecret),
        "Content-Type": "application/x-www-form-urlencoded",
      },
      body: params.toString(),
    });
  } catch {
    throw new OtpProviderUnavailableError("Twilio Verify check unreachable");
  }

  if (resp.status === 404 || resp.status === 400 || resp.status === 429) {
    return false;
  }
  if (!resp.ok) {
    const tag = await readSafeTwilioErrorTag(resp);
    throw new OtpProviderUnavailableError(`Twilio Verify check failed (${tag})`);
  }

  const data = (await resp.json()) as { status?: string; valid?: boolean };
  return data?.status === "approved" && data?.valid === true;
}
