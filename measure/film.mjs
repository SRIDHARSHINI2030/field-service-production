// Films two windows at the same time, one picture of each every second or two: the board of a dispatcher, loaded anew each
// time, and the dashboard. Beside each picture of the board stands which version of the website has answered.
//   node film.mjs <folder with playwright> <website> <dashboard> <folder for the pictures>     ends with SIGTERM
import { appendFileSync, mkdirSync } from "node:fs";
import { createRequire } from "node:module";

const [folder, website, dashboard, out] = process.argv.slice(2);
const { chromium } = createRequire(`${folder}/package.json`)("@playwright/test");
let goes = true;
process.on("SIGTERM", () => { goes = false; });
for (const kind of ["board", "dashboard"]) mkdirSync(`${out}/${kind}`, { recursive: true });

const browser = await chromium.launch({ handleSIGTERM: false, ...(process.env.CHROME_PATH && { executablePath: process.env.CHROME_PATH }) });
const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
const picture = async (page, kind, number, more) => {
  const at = Date.now();
  await page.screenshot({ path: `${out}/${kind}/${String(number).padStart(5, "0")}.jpg`, type: "jpeg", quality: 90 });
  appendFileSync(`${out}/${kind}.jsonl`, `${JSON.stringify({ number, at, ...more })}\n`);
};

async function board() {
  const context = await browser.newContext({ baseURL: website, viewport: { width: 1280, height: 860 } });
  const signIn = () => context.request.post("/api/sign-in", { data: { email: "dispatcher1.louisville@example.com", password: process.env.DEMO_PASSWORD }, headers: { Origin: website } });
  await signIn();
  const page = await context.newPage();
  for (let number = 0; goes; number++) {
    const begin = Date.now();
    const answer = await page.goto("/board", { waitUntil: "load", timeout: 15_000 }).catch(() => null);
    // After a restore a sign-in from the last seconds is gone.
    if (page.url().includes("sign-in")) await signIn().catch(() => {});
    await picture(page, "board", number, { status: answer?.status() ?? 0, version: answer?.headers()["x-version"] ?? "", took: Date.now() - begin });
    await wait(Math.max(0, 1500 - (Date.now() - begin)));
  }
}

async function look() {
  const page = await browser.newPage({ viewport: { width: 1600, height: 1000 }, deviceScaleFactor: 1.5, colorScheme: "light" });
  await page.goto(`${dashboard}&theme=light`);
  await page.getByText("Failed requests").first().waitFor({ timeout: 60_000 });
  for (let number = 0; goes; number++) {
    await picture(page, "dashboard", number, {});
    await wait(2000);
  }
}

await Promise.all([board(), look()]);
await browser.close();
