// node picture.mjs <folder with playwright> <address> <file.png>
import { createRequire } from "node:module";

const [folder, address, file] = process.argv.slice(2);
const { chromium } = createRequire(`${folder}/package.json`)("@playwright/test");
const browser = await chromium.launch(process.env.CHROME_PATH && { executablePath: process.env.CHROME_PATH });
const page = await browser.newPage({ viewport: { width: 1600, height: 1000 }, deviceScaleFactor: 2, colorScheme: "light" });
await page.goto(`${address}&theme=light`);
await page.getByText("Failed requests").first().waitFor({ timeout: 60_000 });
await page.waitForLoadState("networkidle").catch(() => {});
await page.waitForTimeout(3000);
await page.screenshot({ path: file });
await browser.close();
