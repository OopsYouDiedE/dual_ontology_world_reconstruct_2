/* Capture the original typeset pages at four pixels per CSS pixel for the film. */
const { chromium } = require('../publish/node_modules/playwright-core');
const fs = require('fs');
const path = require('path');
const { pathToFileURL } = require('url');

(async () => {
    const dir = 'docs/newspaper/铁道与山水游览报';
    const issue = fs.readdirSync(dir).find(f => f.startsWith('1922_0319_第') && f.endsWith('.html'));
    fs.mkdirSync('artifacts', { recursive: true });
    const browser = await chromium.launch({ channel: 'chrome', headless: true,
        args: ['--disable-gpu', '--disable-background-networking'] });
    try {
        const page = await browser.newPage({ viewport: { width: 1180, height: 1580 }, deviceScaleFactor: 4 });
        await page.goto(pathToFileURL(path.resolve(dir, issue)).href);
        await page.waitForSelector('html[data-press-ink="ready"]');
        await page.addStyleTag({ content: '.press-read-toggle{display:none!important}' });
        const sheets = await page.locator('.sheet').all();
        if (sheets.length !== 4) throw Error('Expected four pages');
        for (const [i, sheet] of sheets.entries()) {
            await sheet.screenshot({ path: 'artifacts/np19_print' + i + '.png' });
        }
    } finally {
        await browser.close();
    }
})().catch(error => { console.error(error.message.slice(0, 400)); process.exitCode = 1; });
