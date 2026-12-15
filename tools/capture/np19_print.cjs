/* Capture the original typeset pages at four pixels per CSS pixel for the film. */
const { chromium } = require('../publish/node_modules/playwright-core');
const fs = require('fs');
const path = require('path');
const { pathToFileURL } = require('url');

(async () => {
    const dir = 'docs/newspaper/铁道与山水游览报';
    const en = process.argv.includes('--en');
    const issue = fs.readdirSync(dir).find(f => f.startsWith(en ? '1922_0319_The_' : '1922_0319_第') && f.endsWith('.html'));
    fs.mkdirSync('artifacts', { recursive: true });
    const browser = await chromium.launch({ channel: 'chrome', headless: true,
        args: ['--disable-gpu', '--disable-background-networking'] });
    try {
        const page = await browser.newPage({ viewport: { width: 1180, height: 1580 }, deviceScaleFactor: 4 });
        await page.goto(pathToFileURL(path.resolve(dir, issue)).href);
        await page.waitForSelector('html[data-press-ink="ready"]');
        await page.addStyleTag({ content: '.press-read-toggle{display:none!important}' });
        await page.evaluate(() => document.fonts.ready);
        const sheets = await page.locator('.sheet').all();
        if (sheets.length !== 4) throw Error('Expected four pages');
        for (const [i, sheet] of sheets.entries()) {
            if (en) console.log(i, await sheet.evaluate(el => {
                const box = el.getBoundingClientRect();
                const inner = el.querySelector('.sheet-inner');
                const foot = inner.lastElementChild.getBoundingClientRect().bottom;
                const gap = inner.getBoundingClientRect().bottom - foot;
                if (gap < 0 || gap > 22) throw Error('Check English footer clearance: ' + gap);
                for (const cell of inner.querySelectorAll('td, .ads, .display-ad, .classified')) {
                    if (cell.scrollWidth > cell.clientWidth + 2) throw Error('Overflow: ' + cell.innerText.slice(0, 50));
                    if (cell.matches('td') && cell.lastElementChild && cell.clientHeight > 100 &&
                        cell.getBoundingClientRect().bottom - cell.lastElementChild.getBoundingClientRect().bottom > 32)
                        throw Error('Unfilled column: ' + cell.innerText.slice(0, 50));
                }
                return [box.width, box.height, 'footer gap', Math.round(gap), ...Array.from(el.querySelectorAll('img,.index-list,.travel-letter,.sec-bar-en,.wire,.focus,.coupon-box'), n => {
                    const r = n.getBoundingClientRect();
                    return [n.innerText.slice(0,14), ...[r.x-box.x,r.y-box.y,r.width,r.height].map(Math.round)];
                })];
            }));
            await sheet.screenshot({ path: 'artifacts/np19_print' + (en ? 'en' : '') + i + '.png' });
        }
    } finally {
        await browser.close();
    }
})().catch(error => { console.error(error.message.slice(0, 400)); process.exitCode = 1; });
