import { expect, test, type Page } from "@playwright/test";

type MockOptions = {
  role?: "admin" | "user";
  verifyStatus?: number;
  verifyError?: string;
};

async function mockAdminAuth(page: Page, options: MockOptions = {}) {
  const role = options.role ?? "admin";
  const user = {
    id: "00000000-0000-4000-8000-000000000123",
    aud: "authenticated",
    role: "authenticated",
    email: role === "admin" ? "admin@example.test" : "participant@example.test",
    email_confirmed_at: "2027-01-01T00:00:00.000Z",
    app_metadata: { provider: "email", providers: ["email"], role },
    user_metadata: {},
    identities: [],
    created_at: "2027-01-01T00:00:00.000Z",
  };
  const payload = Buffer.from(JSON.stringify({
    sub: user.id,
    exp: Math.floor(Date.now() / 1000) + 3600,
    role: "authenticated",
    session_id: "00000000-0000-4000-8000-000000000456",
  })).toString("base64url");
  const accessToken = `eyJhbGciOiJub25lIiwidHlwIjoiSldUIn0.${payload}.test-signature`;
  let loggedIn = false;
  const actions: string[] = [];

  await page.route("**/auth/v1/token*", async (route) => {
    loggedIn = true;
    await route.fulfill({
      status: 200,
      contentType: "application/json",
      body: JSON.stringify({
        access_token: accessToken,
        token_type: "bearer",
        expires_in: 3600,
        expires_at: Math.floor(Date.now() / 1000) + 3600,
        refresh_token: "playwright-refresh-token",
        user,
      }),
    });
  });

  await page.route("**/auth/v1/user*", async (route) => {
    if (!loggedIn) {
      await route.fulfill({
        status: 401,
        contentType: "application/json",
        body: JSON.stringify({ code: 401, message: "Invalid or missing JWT" }),
      });
      return;
    }
    await route.fulfill({ status: 200, contentType: "application/json", body: JSON.stringify(user) });
  });

  await page.route("**/auth/v1/logout*", async (route) => {
    loggedIn = false;
    await route.fulfill({ status: 204, body: "" });
  });

  await page.route("**/functions/v1/admin-email-otp*", async (route) => {
    const body = route.request().postDataJSON() as { action?: string };
    actions.push(body.action ?? "unknown");
    if (body.action === "status") {
      await route.fulfill({
        status: 200,
        contentType: "application/json",
        body: JSON.stringify({ verified: false }),
      });
      return;
    }
    if (body.action === "send") {
      await route.fulfill({
        status: 200,
        contentType: "application/json",
        body: JSON.stringify({ success: true, message: "Kode verifikasi telah dikirim." }),
      });
      return;
    }
    if (body.action === "verify") {
      const status = options.verifyStatus ?? 200;
      await route.fulfill({
        status,
        contentType: "application/json",
        body: JSON.stringify(
          status >= 200 && status < 300
            ? { success: true, message: "Verifikasi berhasil." }
            : { error: options.verifyError ?? "Kode OTP sudah kedaluwarsa atau sudah digunakan." },
        ),
      });
      return;
    }
    await route.fulfill({
      status: 200,
      contentType: "application/json",
      body: JSON.stringify({ success: true, revoked: true }),
    });
  });

  await page.route("**/rest/v1/**", async (route) => {
    await route.fulfill({
      status: 200,
      contentType: "application/json",
      headers: { "content-range": "0-0/0" },
      body: "[]",
    });
  });

  return actions;
}

async function loginAsAdmin(page: Page, options: MockOptions = {}) {
  const actions = await mockAdminAuth(page, options);
  await page.goto("/admin/dashboard");
  await page.getByLabel("Email").fill(options.role === "user" ? "participant@example.test" : "admin@example.test");
  await page.getByLabel("Password").fill("playwright-only-password");
  await page.getByRole("button", { name: "Masuk" }).click();
  return actions;
}

test("admin login requests OTP and successful verification opens the console", async ({ page }) => {
  const actions = await loginAsAdmin(page);
  await expect(page.getByLabel("Kode OTP")).toBeVisible();
  await expect(page.getByRole("status")).toContainText("Kode verifikasi telah dikirim");
  expect(actions).toEqual(["status", "send"]);

  await page.getByLabel("Kode OTP").fill("123456");
  await page.getByRole("button", { name: "Verifikasi OTP" }).click();

  await expect(page.getByText("Menu MVP")).toBeVisible();
  await expect(page.getByRole("link", { name: /Ringkasan/ })).toBeVisible();
  expect(actions).toEqual(["status", "send", "verify"]);
});

test("expired or replayed OTP is rejected in the login interface", async ({ page }) => {
  await loginAsAdmin(page, {
    verifyStatus: 409,
    verifyError: "Kode OTP sudah kedaluwarsa atau sudah digunakan. Minta kode baru.",
  });
  await expect(page.getByLabel("Kode OTP")).toBeVisible();
  await page.getByLabel("Kode OTP").fill("123456");
  await page.getByRole("button", { name: "Verifikasi OTP" }).click();
  await expect(page.getByRole("status")).toContainText("Kode OTP sudah kedaluwarsa atau sudah digunakan");
  await expect(page.getByLabel("Kode OTP")).toBeVisible();
});

test("a non-admin account is signed out and denied the admin console", async ({ page }) => {
  await loginAsAdmin(page, { role: "user" });
  await expect(page.getByRole("status")).toContainText("Akun ini belum memiliki hak akses administrator");
  await expect(page.getByLabel("Password")).toBeVisible();
  await expect(page.getByLabel("Kode OTP")).toHaveCount(0);
});
