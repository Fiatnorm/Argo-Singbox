// Run with playwright-cli run-code --filename=tests/subscription-browser-smoke.js
// against a generated fixture served at the UUID path (not a production account).
async (page) => {
  await page.emulateMedia({ reducedMotion: 'reduce' });
  const root = new URL('.', page.url()).href;
  const project = await page.locator('.brand span').textContent();
  if (!['AGS', 'AGX'].includes(project)) throw Error('unexpected project brand');
  const results = [];
  const foreignRequests=[];page.on('request',r=>{if(r.url().includes('www.w3.org'))foreignRequests.push(r.url())});
  for (const language of ['zh', 'en']) {
    for (const [width, height] of [[1366, 768], [1280, 720], [1920, 1080], [820, 900], [800, 733], [800, 700], [800, 699], [800, 650], [800, 649], [1101, 649], [1366, 649], [1366, 650], [1366, 680], [700, 700], [699, 700], [620, 700], [390, 844], [390, 715], [360, 640], [320, 568], [375, 420]]) {
      for (const theme of ['light', 'dark']) {
        await page.setViewportSize({ width, height });
        await page.goto(root + 'index.' + language + '.html');
        if (await page.locator('#theme-toggle').getAttribute('aria-pressed') !== String(theme === 'dark')) {
          await page.locator('#theme-toggle').click();
        }
        const layout = await page.evaluate(({ width, height }) => {
          const mobile = width < 700 || height < 650;
          const compact = mobile || width <= 1100;
          const buttonSize = mobile ? (width <= 350 ? 36 : 40) : 44;
          const header = document.querySelector('.files .head');
          const rows = [...document.querySelectorAll('.files .row:not(.head)')];
          const actionsFit = rows.every(row => {
            const rowBounds = row.getBoundingClientRect();
            const actions = [...row.querySelectorAll('.download')];
            const buttons = actions.map(action => action.getBoundingClientRect());
            const size = row.querySelector('.size').getBoundingClientRect();
            return actions.length === 4 && size.right <= buttons[0].left &&
              buttons.every((box, index) => {
                const label = actions[index].querySelector('.download-label');
                return box.height === buttonSize && (!compact || box.width === buttonSize) &&
                  box.right <= rowBounds.right && (index === 0 || buttons[index - 1].right <= box.left) &&
                  (getComputedStyle(label).display === 'none') === compact;
              });
          });
          window.scrollTo(0, document.documentElement.scrollHeight);
          const last = rows.at(-1).getBoundingClientRect();
          const rail = document.querySelector('.rail').getBoundingClientRect();
          const fitsRail = !mobile || last.bottom <= rail.top;
          window.scrollTo(0, 0);
          return {
            actionsFit, fitsRail, rows: rows.length,
            pageWidth: document.documentElement.scrollWidth,
            panelHeight: document.documentElement.scrollHeight,
            headers: [...header.children].map(cell => cell.textContent.trim()).join(','),
            headerHidden: getComputedStyle(header).display === 'none',
            palette: getComputedStyle(document.documentElement).getPropertyValue('--surface').trim(),
            font: getComputedStyle(document.documentElement).fontFamily,
          };
        }, { width, height });
        const mobile = width < 700 || height < 650;
        if (!layout.actionsFit || !layout.fitsRail || layout.rows !== 5 || layout.pageWidth > width ||
            (!mobile && layout.panelHeight > height) || layout.headerHidden !== mobile ||
            layout.headers !== 'File,Format,Size,QR,Copy,Open,Download' ||
            layout.palette !== (theme === 'dark' ? '#121218' : '#fef7ff') ||
            !layout.font.startsWith('"Roboto Flex"')) throw Error(JSON.stringify({width, height, theme, layout}));
        if (await page.title() !== project + ' Subscription' ||
            await page.locator('#subscriptions h1').textContent() !== 'Subscription' ||
            await page.locator('#subscriptions .eyebrow').textContent() !== project ||
            await page.locator('#subscriptions time').count() !== 1 ||
            await page.locator('.hero').count()) throw Error('subscription heading or timestamp mismatch');
        results.push(language + ' ' + theme + ' ' + width + 'x' + height);
      }
    }
    await page.setViewportSize({width:1366,height:768});
    await page.reload();
    await page.context().grantPermissions(['clipboard-read','clipboard-write']);
    await page.locator('.file-copy[data-file="raw"]').click();
    if(await page.evaluate(()=>navigator.clipboard.readText())!==root+'raw')throw Error('actual clipboard copy mismatch');
    if(await page.evaluate(()=>document.documentElement.dataset.theme)!=='dark')throw Error('theme not persisted');
    for (const name of ['raw', 'auto', 'base64', 'clash', 'sing-box']) {
      const button = page.locator('.file-qr[data-file="' + name + '"]');
      await button.click();
      await page.locator('#qr-modal[open]').waitFor();
      await page.waitForFunction(() => document.getElementById('qr-modal-img').naturalWidth > 0);
      if (await page.locator('#qr-modal-url').textContent() !== root + name ||
          await page.locator('#qr-modal-img').getAttribute('src') !== name + '-qr.svg') {
        throw Error('incorrect QR for ' + name);
      }
      await page.locator('#qr-modal-copy').click();
      await page.locator('#qr-copy-feedback').waitFor();
      if (await page.evaluate(() => navigator.clipboard.readText()) !== root + name) {
        throw Error('QR copy mismatch for ' + name);
      }
      await page.keyboard.press('Escape');
      await page.locator('#qr-modal').waitFor({ state: 'hidden' });
      if (!await button.evaluate(e => e === document.activeElement)) throw Error('QR focus lost');
    }
    await page.evaluate(()=>Object.defineProperty(navigator,'clipboard',{configurable:true,value:{writeText:async text=>window.copiedLink=text}}));
    for(const name of ['raw','auto','base64','clash','sing-box']){
      await page.locator(`.file-copy[data-file="${name}"]`).click();
      await page.waitForFunction(expected=>window.copiedLink===expected,root+name);
      if(await page.locator('#copy-feedback').textContent()!==`Copied · ${name}`)throw Error('copy feedback mismatch');
    }
    await page.evaluate(()=>Object.defineProperty(navigator,'clipboard',{configurable:true,value:{writeText:async()=>{throw Error('Denied')}}}));
    await page.locator('.file-copy').first().click();
    await page.locator('#copy-feedback.error').waitFor();
    if(await page.locator('#copy-feedback').textContent()!=='Copy failed')throw Error('clipboard rejection not reported');
    await page.evaluate(()=>{Object.defineProperty(navigator,'clipboard',{configurable:true,value:undefined});document.execCommand=()=>{window.fallbackLink=document.querySelector('textarea').value;return true}});
    await page.locator('.file-copy').first().click();
    if(await page.evaluate(()=>window.fallbackLink)!==root+'raw')throw Error('fallback copied wrong URL');
    await page.evaluate(()=>document.execCommand=()=>false);
    await page.locator('.file-copy').first().click();
    await page.locator('#copy-feedback.error').waitFor();
    if(await page.locator('textarea').count())throw Error('fallback textarea leaked');
    await page.reload();
    await page.locator('[data-view="status"]').click();
    await page.locator('#status-card.ok').waitFor();
    if(await page.evaluate(()=>getComputedStyle(document.documentElement).colorScheme)!=='dark')throw Error('Status theme differs');
    if (!page.url().includes(`index.${language}.html#status`)) throw Error('language lost during navigation');
    const statusReload = await page.reload();
    const initialHtml = await statusReload.text();
    const subscriptionsInitiallyHidden = await page.evaluate(html => {
      const initialDocument = new DOMParser().parseFromString(html, 'text/html');
      return initialDocument.querySelector('#subscriptions').hidden;
    }, initialHtml);
    if (!subscriptionsInitiallyHidden) throw Error('Subscriptions can appear before status routing');
    await page.locator('#status-card.ok').waitFor();
    if (new URL(page.url()).hash !== '#status' || await page.locator('#subscriptions').isVisible()) throw Error('Status view lost on refresh');
    if (await page.locator('.check').count() !== 8) throw Error('missing real checks');
    await page.route('**/raw', route => route.fulfill({ status: 404, body: 'missing' }));
    await page.locator('#recheck').click();
    await page.locator('#status-card.error').waitFor();
    if (!(await page.locator('.check.error').textContent()).includes('HTTP 404')) throw Error('missing HTTP error reason');
    await page.unroute('**/raw');
    await page.route('**/sing-box',route=>route.fulfill({status:200,body:'{invalid'}));
    await page.locator('#recheck').click();
    await page.locator('#status-card.error').waitFor();
    if (!(await page.locator('.check.error').textContent()).includes('sing-box')) throw Error('invalid JSON not detected');
    await page.unroute('**/sing-box');
    await page.route('**/raw',route=>route.fulfill({status:200,body:''}));
    await page.locator('#recheck').click();
    await page.locator('#status-card.error').waitFor();
    await page.unroute('**/raw');
    await page.locator('#recheck').click();
    await page.locator('#status-card.ok').waitFor();
    if (!/^https:\/\/raw\.githubusercontent\.com\/Fiatnorm\/Argo-(?:Singbox|Xray)\/refs\/heads\/main\/LICENSE$/.test(await page.locator('.license').getAttribute('href'))) throw Error('license redirect mismatch');
    await page.locator('[data-view="subscriptions"]').click();
    if (await page.locator('a.file').count()) throw Error('filename still navigates');
    if (await page.locator('.file-open').count() !== 5) throw Error('missing open buttons');
    const [opened] = await Promise.all([
      page.waitForNavigation(), page.locator('.file-open[data-file="raw"]').click(),
    ]);
    if (opened.url() !== root + 'raw') throw Error('open link mismatch');
    await page.goBack();
    const downloadEvent = page.waitForEvent('download');
    await page.locator('.file-download[data-file="raw"]').click();
    const download = await downloadEvent;
    if (download.suggestedFilename() !== (project === 'AGS' ? (project === 'AGS' ? (project === 'AGS' ? (project === 'AGS' ? (project === 'AGS' ? (project === 'AGS' ? 'Argo-Singbox.txt' : 'Argo-Xray.txt') : 'Argo-Xray.txt') : 'Argo-Xray.txt') : 'Argo-Xray.txt') : 'Argo-Xray.txt') : 'Argo-Xray.txt')) throw Error('download filename mismatch');
    await download.delete();
  }
  if(foreignRequests.length)throw Error('unexpected external SVG request');
  return { result: 'SUBSCRIPTION_BROWSER_SMOKE_OK', viewports: results, checks: 'five QR dialogs, copy, open, healthy, missing-file, recovery, license redirect, raw download' };
}
