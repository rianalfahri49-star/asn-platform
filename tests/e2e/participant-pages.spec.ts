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


test("free sample question flow reveals explanation and advances category", async ({ page }) => {
  await page.goto("/contoh-soal");
  await page.getByRole("tab", { name: "TIU" }).click();
  await expect(page.getByRole("heading", { name: /Kompas : arah = termometer/i })).toBeVisible();
  await page.getByRole("button", { name: /Suhu/ }).click();
  await page.getByRole("button", { name: "Periksa jawaban" }).click();
  await expect(page.getByText("Pembahasan", { exact: true })).toBeVisible();
  await expect(page.getByText(/Tepat! Jawabanmu benar/)).toBeVisible();
  await page.getByRole("button", { name: /Contoh berikutnya/ }).click();
  await expect(page.getByRole("heading", { name: /Anda menerima tugas mendadak/i })).toBeVisible();
});

test("website package remains Paket Reguler free with no checkout flow", async ({ page }) => {
  await page.goto("/paket");
  await expect(page.getByRole("heading", { name: "Paket Reguler" })).toBeVisible();
  await expect(page.getByText("Gratis", { exact: true })).toBeVisible();
  await expect(page.getByText("Rp0", { exact: true })).toBeVisible();
  await expect(page.getByRole("link", { name: "Mulai belajar gratis" })).toHaveAttribute("href", "/masuk");
});
