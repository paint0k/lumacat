// the renamed and re-signed app starts on a Mac
const { _electron } = require('playwright'), path = require('path');
(async () => { const app = await _electron.launch({ executablePath: path.resolve('w/WrapTest.app/Contents/MacOS/WrapTest'), timeout: 90000, env: { ...process.env } }); const w = await app.firstWindow();
  await w.waitForFunction(() => /준비 완료|Ready/i.test((document.querySelector('#spSt') || {}).textContent || ''), null, { timeout: 120000 }); await w.evaluate(() => hideSplash()); await w.waitForTimeout(25000);
  const fs = require('fs'), d = require('os').homedir() + '/Desktop'; console.log('desktop', fs.readdirSync(d).map(f => { try { return f + ' -> ' + fs.readlinkSync(d + '/' + f); } catch (e) { return f; } }));
  console.log('WRAP PASS', await w.title()); await app.evaluate(({ app }) => app.exit(0)).catch(() => {}); process.exit(0); })().catch(e => { console.log('WRAP FAIL', e.message); process.exit(1); });
