// People with real browsers during a release. A load test only asks for pages and answers. A browser also loads the
// scripts that belong to a page, and those must come from the version the page came from.
//
//   node browsers.mjs <folder with playwright> <address> <minutes> <file for the result>
//
// It ends earlier when it is asked to (SIGTERM), after the visits that have begun.
//
// Each round is a new visitor with an empty cache: opens the board, finds a customer, writes down a new phone number,
// goes back and looks whether the number is still there. The password of the made-up staff is read from DEMO_PASSWORD.

import { writeFileSync } from "node:fs";
import { createRequire } from "node:module";

const [folder, address, minutes, file] = process.argv.slice(2);
const { chromium } = createRequire(`${folder}/package.json`)("@playwright/test");
const VISITORS = Number(process.env.VISITORS ?? 3);
const WORDS = ["laurel", "maple", "oak", "cole", "hughes", "garza", "singh", "webb", "reed", "abbott", "linden", "vega"];
const BRANCHES = ["louisville", "nashville", "lexington", "evansville", "bowlinggreen"];
let end = Date.now() + Number(minutes) * 60_000;
process.on("SIGTERM", () => { end = 0; });
const sum = { rounds: 0, "rounds that went wrong": 0, requests: 0, "requests that failed": 0, "numbers written down": 0, "numbers lost": 0, "saved numbers missing at the end": 0, "saved although the answer was an error": 0, "had to click again": 0, "pages by version": {}, "what went wrong": {} };
const wrong = (what) => { sum["what went wrong"][what] = (sum["what went wrong"][what] ?? 0) + 1; };
const short = (url) => new URL(url).pathname.replace(/\d+/g, "N").replace(/\/_next\/static\/.*(\.\w+)$/, "/_next/static/*$1");

// The last number of each customer that the website has confirmed, and the numbers after it that it has not confirmed.
const saved = new Map();
const unsure = new Map();

const browser = await chromium.launch({ handleSIGTERM: false, ...(process.env.CHROME_PATH && { executablePath: process.env.CHROME_PATH }) });

async function visit(visitor, round, signedIn) {
  const context = await browser.newContext({ baseURL: address, storageState: signedIn });
  const page = await context.newPage();
  page.setDefaultTimeout(20_000);
  let fine = true;
  const note = (what) => { fine = false; wrong(what); };
  page.on("response", (response) => {
    sum.requests++;
    const version = response.headers()["x-version"] ?? "?";
    if (response.request().isNavigationRequest()) sum["pages by version"][version] = (sum["pages by version"][version] ?? 0) + 1;
    if (response.status() >= 400) { sum["requests that failed"]++; note(`${response.status()} ${short(response.url())} from ${version}`); }
  });
  page.on("requestfailed", (request) => {
    // A browser drops what it does not need any more when the next page is opened.
    if (request.failure()?.errorText !== "net::ERR_ABORTED") { sum["requests that failed"]++; note(`${request.failure()?.errorText} ${short(request.url())}`); }
  });
  page.on("pageerror", (error) => note(`script: ${error.message.slice(0, 80)}`));
  try {
    await page.goto("/board");
    await page.getByRole("searchbox").fill(WORDS[(round + visitor) % WORDS.length]);
    await page.getByRole("button", { name: "Find" }).click();
    await page.getByRole("heading", { name: /^Results for/ }).waitFor();
    const people = page.locator("main strong a");
    if (await people.count()) {
      await people.nth(round % (await people.count())).click();
      // The button is there a moment before its script. Somebody that quick has to click again.
      const phone = page.getByLabel("Phone", { exact: true });
      for (let tries = 1; !(await phone.isVisible()); tries++) {
        if (tries > 1) sum["had to click again"]++;
        if (tries > 5) throw new Error("the form does not open");
        await page.getByRole("button", { name: "Change" }).click();
        await phone.waitFor({ timeout: 2000 }).catch(() => {});
      }
      const number = `502 555 ${String(1000 + ((round * VISITORS + visitor) % 9000))}`;
      await phone.fill(number);
      const customer = new URL(page.url()).pathname;
      unsure.set(customer, [...(unsure.get(customer) ?? []), number]);
      await page.getByRole("button", { name: "Save" }).click();
      await page.getByRole("button", { name: "Change" }).waitFor();
      sum["numbers written down"]++;
      saved.set(customer, { number, signedIn });
      unsure.delete(customer);
      // A page that is older than its server opens itself anew, and then it is quicker than this.
      await page.reload().catch(() => page.waitForLoadState());
      if (!(await page.locator("main").innerText()).includes(number)) { sum["numbers lost"]++; note("a number was lost"); }
      await page.getByRole("link", { name: "New job" }).click();
      await page.getByRole("button", { name: "Save job" }).waitFor();
    }
  } catch (error) {
    note(`stuck: ${error.message.split("\n")[0].slice(0, 120)}`);
  }
  sum.rounds++;
  if (!fine) sum["rounds that went wrong"]++;
  await context.close();
}

async function person(visitor) {
  const context = await browser.newContext({ baseURL: address });
  const email = `dispatcher${1 + (visitor % 2)}.${BRANCHES[visitor % 5]}@example.com`;
  for (;;) {
    const answer = await context.request.post("/api/sign-in", { data: { email, password: process.env.DEMO_PASSWORD }, headers: { Origin: address } });
    if (answer.ok()) break;
    sum["requests that failed"]++;
    wrong(`cannot sign in: ${answer.status()}`);
    if (Date.now() > end) return;
    await new Promise((resolve) => setTimeout(resolve, 2000));
  }
  const signedIn = await context.storageState();
  await context.close();
  for (let round = 0; Date.now() < end; round++) await visit(visitor, round, signedIn);
}

await Promise.all(Array.from({ length: VISITORS }, (_, visitor) => person(visitor)));
// Everything that was saved has to be there at the end too, whatever happened to the database in the meantime. When a
// later change got an error or no answer, it may have been saved all the same. Then the later number is right.
for (const [path, { number, signedIn }] of saved) {
  const context = await browser.newContext({ baseURL: address, storageState: signedIn });
  const text = await context.request.get(path).then((answer) => answer.text()).catch((error) => error.message);
  if (!text.includes(number)) {
    const later = (unsure.get(path) ?? []).find((other) => text.includes(other));
    sum[later ? "saved although the answer was an error" : "saved numbers missing at the end"]++;
    console.error(`${path}: ${number} was confirmed, ${later ? `the unconfirmed ${later}` : (text.match(/502 555 \d{4}/)?.[0] ?? text.slice(0, 80))} is there`);
  }
  await context.close();
}
sum["customers looked at again at the end"] = saved.size;
await browser.close();
console.log(JSON.stringify(sum, null, 2));
if (file) writeFileSync(file, JSON.stringify(sum, null, 2));
