import puppeteer from "puppeteer-core";
const b = await puppeteer.launch({ executablePath: "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", headless: "new" });
const p = await b.newPage();
await p.setViewport({ width: 1440, height: 900, deviceScaleFactor: 2 });
const S = "https://successaje.github.io/forkclub/?v=7";
for (const [n, h, y] of [["home", "#/", 0], ["hidden", "#/c/gno-builders/t/3", 0], ["fork", "#/c/builders-unfiltered/t/3", 0]]) {
  await p.goto(S + h, { waitUntil: "networkidle0", timeout: 60000 });
  await p.evaluate(() => document.fonts.ready);
  await new Promise(r => setTimeout(r, 2500));
  if (y) await p.evaluate(y => scrollTo(0, y), y);
  await p.screenshot({ path: `../docs/screenshot-${n}.png` });
  console.log("ok", n);
}
await b.close();
