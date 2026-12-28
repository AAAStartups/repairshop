import test from "node:test";
import assert from "node:assert/strict";
import {
  dispatchOtp,
  getTwilioConfig,
  hasExternalOtpProvider,
  isTwilioVerifyCodeHash,
  OtpProviderUnavailableError,
  verifyTwilioVerifyChallenge,
} from "../dist/lib/otp.js";

const ENV_KEYS = [
  "NODE_ENV",
  "ALLOW_DEV_OTP",
  "DISABLE_DEV_OTP",
  "OTP_PROVIDER",
  "DISABLE_WHATSAPP_OTP",
  "WHATSAPP_ACCESS_TOKEN",
  "WHATSAPP_PHONE_NUMBER_ID",
  "DISABLE_TWILIO_OTP",
  "TWILIO_ACCOUNT_SID",
  "TWILIO_AUTH_TOKEN",
  "TWILIO_API_KEY",
  "TWILIO_API_SECRET",
  "TWILIO_FROM_NUMBER",
  "TWILIO_PHONE_NUMBER",
  "TWILIO_MESSAGING_SERVICE_SID",
  "TWILIO_VERIFY_SERVICE_SID",
  "TWILIO_VERIFY_CHANNEL",
  "TWILIO_MODE",
  "MSG91_AUTH_KEY",
  "MSG91_TEMPLATE_ID",
];

function withCleanEnv(overrides, fn) {
  const saved = new Map(ENV_KEYS.map((k) => [k, process.env[k]]));
  for (const k of ENV_KEYS) delete process.env[k];
  Object.assign(process.env, overrides);
  return Promise.resolve()
    .then(fn)
    .finally(() => {
      for (const k of ENV_KEYS) {
        const prev = saved.get(k);
        if (prev === undefined) delete process.env[k];
        else process.env[k] = prev;
      }
    });
}

test("getTwilioConfig supports Messages API with From number, MessagingServiceSid, and Verify v2", async () => {
  await withCleanEnv(
    {
      TWILIO_ACCOUNT_SID: "AC123",
      TWILIO_AUTH_TOKEN: "tok_secret",
      TWILIO_FROM_NUMBER: "+15005550006",
    },
    () => {
      const cfg = getTwilioConfig();
      assert.equal(cfg?.mode, "messages");
      assert.equal(cfg?.channel, "sms");
      assert.equal(cfg?.fromNumber, "+15005550006");
      assert.equal(hasExternalOtpProvider(), true);
    }
  );

  await withCleanEnv(
    {
      TWILIO_ACCOUNT_SID: "AC123",
      TWILIO_AUTH_TOKEN: "tok_secret",
      TWILIO_FROM_NUMBER: "whatsapp:+14155238886",
    },
    () => {
      const cfg = getTwilioConfig();
      assert.equal(cfg?.mode, "messages");
      assert.equal(cfg?.channel, "whatsapp");
    }
  );

  await withCleanEnv(
    {
      TWILIO_ACCOUNT_SID: "AC123",
      TWILIO_AUTH_TOKEN: "tok_secret",
      TWILIO_VERIFY_SERVICE_SID: "VA999",
    },
    () => {
      const cfg = getTwilioConfig();
      assert.equal(cfg?.mode, "verify");
      assert.equal(cfg?.channel, "sms");
      assert.equal(cfg?.verifyServiceSid, "VA999");
      assert.equal(hasExternalOtpProvider(), true);
    }
  );

  await withCleanEnv(
    {
      NODE_ENV: "production",
      TWILIO_ACCOUNT_SID: "AC123",
      TWILIO_AUTH_TOKEN: "tok_secret",
    },
    () => {
      assert.equal(getTwilioConfig(), null);
      assert.equal(hasExternalOtpProvider(), false);
    }
  );
});

test("dispatchOtp sends SMS via Twilio Messages API using Basic auth and urlencoded form", async () => {
  const originalFetch = globalThis.fetch;
  let capturedUrl = "";
  let capturedInit = null;

  globalThis.fetch = async (url, init) => {
    capturedUrl = String(url);
    capturedInit = init;
    return new Response(JSON.stringify({ sid: "SM_test_123" }), {
      status: 201,
      headers: { "content-type": "application/json" },
    });
  };

  try {
    await withCleanEnv(
      {
        NODE_ENV: "production",
        OTP_PROVIDER: "twilio",
        TWILIO_ACCOUNT_SID: "ACtest001",
        TWILIO_AUTH_TOKEN: "secret_token",
        TWILIO_FROM_NUMBER: "+15005550006",
        WHATSAPP_ACCESS_TOKEN: "stale_wa_token",
        WHATSAPP_PHONE_NUMBER_ID: "wa_123",
      },
      async () => {
        const result = await dispatchOtp("+919876543210", "482913");
        assert.equal(result.channel, "sms");
        assert.equal(result.provider, "twilio");
        assert.equal(result.overrideCodeHash, undefined);
      }
    );

    assert.equal(
      capturedUrl,
      "https://api.twilio.com/2010-04-01/Accounts/ACtest001/Messages.json"
    );
    assert.equal(capturedInit.method, "POST");
    assert.equal(
      capturedInit.headers.Authorization,
      `Basic ${Buffer.from("ACtest001:secret_token").toString("base64")}`
    );
    assert.equal(
      capturedInit.headers["Content-Type"],
      "application/x-www-form-urlencoded"
    );
    const bodyParams = new URLSearchParams(String(capturedInit.body));
    assert.equal(bodyParams.get("To"), "+919876543210");
    assert.equal(bodyParams.get("From"), "+15005550006");
    assert.match(bodyParams.get("Body"), /482913/);
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test("dispatchOtp supports TWILIO_API_KEY + TWILIO_API_SECRET authentication", async () => {
  const originalFetch = globalThis.fetch;
  let capturedUrl = "";
  let capturedInit = null;

  globalThis.fetch = async (url, init) => {
    capturedUrl = String(url);
    capturedInit = init;
    return new Response(JSON.stringify({ sid: "SM_apikey_123" }), {
      status: 201,
      headers: { "content-type": "application/json" },
    });
  };

  try {
    await withCleanEnv(
      {
        NODE_ENV: "production",
        OTP_PROVIDER: "twilio",
        TWILIO_ACCOUNT_SID: "ACtest001",
        TWILIO_API_KEY: "SK_key_001",
        TWILIO_API_SECRET: "api_secret_001",
        TWILIO_FROM_NUMBER: "+15005550006",
      },
      async () => {
        const result = await dispatchOtp("+919876543210", "987654");
        assert.equal(result.channel, "sms");
        assert.equal(result.provider, "twilio");
      }
    );

    assert.equal(
      capturedUrl,
      "https://api.twilio.com/2010-04-01/Accounts/ACtest001/Messages.json"
    );
    assert.equal(
      capturedInit.headers.Authorization,
      `Basic ${Buffer.from("SK_key_001:api_secret_001").toString("base64")}`
    );
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test("dispatchOtp auto mode falls back from failing WhatsApp to Twilio without falling back to dev", async () => {
  const originalFetch = globalThis.fetch;
  const calls = [];

  globalThis.fetch = async (url) => {
    calls.push(String(url));
    if (String(url).includes("graph.facebook.com")) {
      return new Response(JSON.stringify({ error: { code: 190 } }), {
        status: 401,
        headers: { "content-type": "application/json" },
      });
    }
    return new Response(JSON.stringify({ sid: "SM_fallback" }), {
      status: 201,
      headers: { "content-type": "application/json" },
    });
  };

  try {
    await withCleanEnv(
      {
        NODE_ENV: "development",
        ALLOW_DEV_OTP: "true",
        OTP_PROVIDER: "auto",
        WHATSAPP_ACCESS_TOKEN: "expired_wa",
        WHATSAPP_PHONE_NUMBER_ID: "wa_123",
        TWILIO_ACCOUNT_SID: "ACfallback",
        TWILIO_AUTH_TOKEN: "tok",
        TWILIO_MESSAGING_SERVICE_SID: "MG123",
      },
      async () => {
        const result = await dispatchOtp("+919876543210", "112233");
        assert.equal(result.provider, "twilio");
        assert.equal(result.channel, "sms");
      }
    );

    assert.equal(calls.length, 2);
    assert.match(calls[0], /graph\.facebook\.com/);
    assert.match(calls[1], /api\.twilio\.com/);

    globalThis.fetch = async () =>
      new Response(JSON.stringify({ code: 21608, message: "Unverified +919876543210" }), {
        status: 400,
        headers: { "content-type": "application/json" },
      });

    await withCleanEnv(
      {
        NODE_ENV: "development",
        ALLOW_DEV_OTP: "true",
        OTP_PROVIDER: "twilio",
        TWILIO_ACCOUNT_SID: "ACfail",
        TWILIO_AUTH_TOKEN: "tok",
        TWILIO_FROM_NUMBER: "+15005550006",
      },
      async () => {
        await assert.rejects(
          () => dispatchOtp("+919876543210", "112233"),
          (err) => {
            assert(err instanceof OtpProviderUnavailableError);
            assert.equal(err.message.includes("9876543210"), false);
            return true;
          }
        );
      }
    );
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test("Twilio Verify v2 stores VerificationSid and checks exact sid on verify", async () => {
  const originalFetch = globalThis.fetch;
  const requests = [];

  globalThis.fetch = async (url, init) => {
    requests.push({ url: String(url), body: String(init?.body || "") });
    if (String(url).endsWith("/Verifications")) {
      return new Response(JSON.stringify({ sid: "VE_challenge_abc" }), {
        status: 201,
        headers: { "content-type": "application/json" },
      });
    }
    const params = new URLSearchParams(String(init?.body || ""));
    const approved =
      params.get("VerificationSid") === "VE_challenge_abc" &&
      params.get("Code") === "654321";
    return new Response(
      JSON.stringify({ status: approved ? "approved" : "pending", valid: approved }),
      { status: 200, headers: { "content-type": "application/json" } }
    );
  };

  try {
    await withCleanEnv(
      {
        NODE_ENV: "production",
        OTP_PROVIDER: "twilio",
        TWILIO_ACCOUNT_SID: "ACverify",
        TWILIO_AUTH_TOKEN: "tok",
        TWILIO_VERIFY_SERVICE_SID: "VAservice123",
      },
      async () => {
        const sent = await dispatchOtp("+919876543210", "000000");
        assert.equal(sent.channel, "sms");
        assert.equal(sent.overrideCodeHash, "twilio_verify:VE_challenge_abc");
        assert.equal(isTwilioVerifyCodeHash(sent.overrideCodeHash), true);

        const ok = await verifyTwilioVerifyChallenge(sent.overrideCodeHash, "654321");
        assert.equal(ok, true);

        const wrong = await verifyTwilioVerifyChallenge(sent.overrideCodeHash, "000000");
        assert.equal(wrong, false);
      }
    );

    assert.equal(
      requests[0].url,
      "https://verify.twilio.com/v2/Services/VAservice123/Verifications"
    );
    assert.equal(
      requests[1].url,
      "https://verify.twilio.com/v2/Services/VAservice123/VerificationCheck"
    );
  } finally {
    globalThis.fetch = originalFetch;
  }
});
