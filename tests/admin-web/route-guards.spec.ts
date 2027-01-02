import { expect, test } from "@playwright/test";

const adminRoutes = [
  "/admin/dashboard",
  "/admin/pengguna",
  "/admin/soal",
  "/admin/materi",
  "/admin/analitik",
  "/admin/transaksi",
];

test.beforeEach(async ({ page }) => {
  await page.route("**/auth/v1/user**", async (route) => {
    await route.fulfill({
      status: 401,
      contentType: "application/json",
      body: JSON.stringify({ code: 401, message: "Invalid or missing JWT" }),
    });
  });
});

test("admin index redirects to the dashboard and remains behind login", async ({ page }) => {
  await page.goto("/admin");
  await expect(page).toHaveURL(/\/admin\/dashboard$/);
  await expect(page.getByRole("heading", { name: "Admin Console" })).toBeVisible();
  await expect(page.locator('input[type="email"]')).toBeVisible();
  await expect(page.locator('input[type="password"]')).toBeVisible();
});

test("legacy participant route redirects to the protected participant directory", async ({ page }) => {
  await page.goto("/admin/peserta");
  await expect(page).toHaveURL(/\/admin\/pengguna$/);
  await expect(page.getByRole("heading", { name: "Admin Console" })).toBeVisible();
});

test("legacy reports route redirects to the protected analytics page", async ({ page }) => {
  await page.goto("/admin/laporan");
  await expect(page).toHaveURL(/\/admin\/analitik$/);
  await expect(page.getByRole("heading", { name: "Admin Console" })).toBeVisible();
});

for (const route of adminRoutes) {
  test(route + " requires an authenticated admin session", async ({ page }) => {
    await page.goto(route);
    await expect(page.getByRole("heading", { name: "Admin Console" })).toBeVisible();
    await expect(page.getByLabel("Email")).toBeVisible();
    await expect(page.getByLabel("Password")).toBeVisible();
  });
}
