import { test, expect } from "@playwright/test";

const routes = [
  "/",
  "/masuk",
  "/lupa-password",
  "/reset-password",
  "/akun",
  "/materi",
  "/latihan",
  "/simulasi",
  "/peringkat",
  "/paket",
  "/contoh-soal",
];

for (const route of routes) {
  test(`participant route ${route} renders at mobile, tablet, and desktop widths`, async ({ page }) => {
    for (const width of [375, 768, 1440]) {
      await page.setViewportSize({ width, height: 900 });
      await page.goto(route);
      await expect(page.locator("body")).not.toBeEmpty();
      await expect(page.locator("body")).toContainText(/SuksesCPNS|Sukses|CPNS|Materi|Latihan|Simulasi|Peringkat|Password/i);
      const hasHorizontalOverflow = await page.evaluate(
        () => document.documentElement.scrollWidth > document.documentElement.clientWidth + 1
      );
      expect(hasHorizontalOverflow, `horizontal overflow at ${width}px on ${route}`).toBe(false);
    }
  });
}

test("login form exposes accessible labels and password recovery navigation", async ({ page }) => {
  await page.goto("/masuk");
  await expect(page.getByLabel("Email")).toBeVisible();
  await expect(page.getByLabel("Password")).toBeVisible();
  await expect(page.getByRole("link", { name: /lupa password/i })).toBeVisible();
});
