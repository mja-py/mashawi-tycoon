// Online saves behind sign-in, in Safari's engine, against the test provider (`--cloud-fake`:
// a signed-in player and their stored save live in localStorage; no Google account is used).
// Also the new morning flow: Maryam's first story page on a new game.
//   node tools/web_cloud_test.mjs http://localhost:8080/ /tmp/cloud
import { devices } from 'playwright';
import { launchWebKit, watchConsole, armReady, waitReady, waitPhase, state, check, finish, outDir } from './web_test_lib.mjs';

const url = process.argv[2] || 'http://localhost:8080/';
const out = outDir(process.argv[3] || '/tmp/cloud');
const W = 844, H = 390;
const browser = await launchWebKit();
try {
  const ctx = await browser.newContext({ ...devices['iPhone 14'], viewport: { width: W, height: H }, locale: 'en', ignoreHTTPSErrors: true });
  let page = await ctx.newPage();
  const con = watchConsole(page);
  await armReady(page);
  const boot = async (flags = '') => {
    await page.goto(url + '?dev=' + encodeURIComponent(('--uitest --lang=en --cloud-fake ' + flags).trim()), { waitUntil: 'load' });
    await page.waitForSelector('#play', { state: 'visible', timeout: 180000 });
    await page.tap('#play');
    await waitReady(page, 180000);
    await waitPhase(page, 'title');
  };
  const hit = async id => {
    await page.waitForFunction(() => !window.godotPresentation?.curtain);
    await page.waitForFunction(id => window.godotMenuTargets?.[id] && !window.godotMenuTargets[id].disabled, id, { timeout: 20000 });
    const p = await page.evaluate(id => window.godotMenuTargets[id], id);
    await page.touchscreen.tap(p.x * W, p.y * H);
    await page.waitForTimeout(500);
  };
  const cloud = () => page.evaluate(() => JSON.parse(window.godotCloud.snapshot()));
  const stored = () => page.evaluate(() => JSON.parse(localStorage.getItem('mashawi_cloud_fake_save') || 'null'));
  const local = () => page.evaluate(() => JSON.parse(localStorage.getItem('mashawi_save') || 'null'));
  const wipeLocal = () => page.evaluate(async () => {
    localStorage.removeItem('mashawi_save');
    await new Promise(r => { const q = indexedDB.deleteDatabase('/userfs'); q.onsuccess = q.onerror = q.onblocked = () => r(); });
  });

  // 1. a new game opens on Maryam's first page; signed out, nothing is sent anywhere
  await boot();
  check((await cloud()).available && (await cloud()).status === 'signed_out', 'a provider is configured and nobody is signed in');
  await page.waitForFunction(() => window.godotMenuTargets?.cloud_title);
  await hit('new_game');
  await waitPhase(page, 'prep');
  await page.waitForFunction(() => window.godotMenuTargets?.dialog_ok);
  await page.screenshot({ path: `${out}/1_story.png` });
  await hit('dialog_ok');
  check((await local())?.story?.[0] === 'cart', 'the first page of the story is told and saved');
  check((await stored()) === null, 'signed out: no save leaves the device');

  // 2. sign in from Settings: the real DOM button, then this device's save is stored online
  await hit('coach_close');
  await hit('graphics_hud');
  await hit('cloud_settings');
  await page.waitForSelector('#cloud-go', { state: 'visible' });
  await page.screenshot({ path: `${out}/2_sign_in.png` });
  await page.tap('#cloud-go');
  await page.waitForFunction(() => JSON.parse(window.godotCloud.snapshot()).status === 'signed_in' && JSON.parse(window.godotCloud.snapshot()).loaded);
  await page.waitForFunction(() => localStorage.getItem('mashawi_cloud_fake_save') !== null, null, { timeout: 10000 });
  // the stored text is this device's save text, byte for byte (uploads are batched: wait for the newest)
  await page.waitForFunction(() => JSON.parse(localStorage.getItem('mashawi_cloud_fake_save')).text === localStorage.getItem('mashawi_save'), null, { timeout: 10000 }).catch(() => {});
  const first = await stored();
  check(first.day === 1 && first.text === await page.evaluate(() => localStorage.getItem('mashawi_save')), 'signing in stores this device\'s save online, unchanged');
  check(first.saved_at === JSON.parse(first.text).saved_at, `the stored copy carries the save's own time, to the millisecond (${first.saved_at})`);
  await page.waitForFunction(() => window.godotMenuTargets?.cloud_settings);
  await page.screenshot({ path: `${out}/3_signed_in.png` });
  await hit('graphics_close');

  // 3. playing on: a traded day reaches the online copy
  await hit('tab_supplies'); await hit('stock_today'); await hit('close_panel'); await hit('open_shop');
  await waitPhase(page, 'day');
  await page.evaluate(() => window.godotSkipDay());
  await waitPhase(page, 'report', 120000);
  await page.waitForFunction(() => JSON.parse(localStorage.getItem('mashawi_cloud_fake_save')).day === 2, null, { timeout: 15000 });
  const day2 = await stored();
  check(day2.day === 2 && JSON.parse(day2.text).history.length === 1, 'the closed day is stored online');

  // 4. another device, signed in to the same account, with nothing saved on it: the online
  // save is adopted and Continue opens it
  const record = await page.evaluate(() => localStorage.getItem('mashawi_cloud_fake_save'));
  const ctx2 = await browser.newContext({ ...devices['iPhone 14'], viewport: { width: W, height: H }, locale: 'en', ignoreHTTPSErrors: true });
  await ctx2.addInitScript(rec => {
    if (!localStorage.getItem('second_device')) {
      localStorage.setItem('second_device', '1');
      localStorage.setItem('mashawi_cloud_fake_user', 'Test Player');
      localStorage.setItem('mashawi_cloud_fake_save', rec);
    }
  }, record);
  const first_page = page;
  page = await ctx2.newPage();
  const con2 = watchConsole(page);
  await armReady(page);
  await boot();
  await page.waitForFunction(() => JSON.parse(localStorage.getItem('mashawi_save') || '{}').day === 2, null, { timeout: 20000 });
  await page.waitForFunction(() => window.godotMenuTargets?.continue_game, null, { timeout: 20000 });
  check((await local()).history.length === 1, 'a device with no save takes the online one');
  await page.screenshot({ path: `${out}/4_adopted.png` });

  // 5. two different saves: the player chooses, nothing is sent before the choice
  await page.evaluate(() => {
    const rec = JSON.parse(localStorage.getItem('mashawi_cloud_fake_save'));
    const save = JSON.parse(rec.text);
    save.day = 40; save.money = 9876; save.saved_at += 5000;
    localStorage.setItem('mashawi_cloud_fake_save', JSON.stringify({ text: JSON.stringify(save), saved_at: save.saved_at, day: 40, money: 9876 }));
  });
  await boot();
  await page.waitForFunction(() => window.godotMenuTargets?.dialog_ok, null, { timeout: 20000 });
  await page.screenshot({ path: `${out}/5_choice.png` });
  check((await stored()).day === 40 && (await local()).day === 2, 'neither save is touched while the choice is open');
  await hit('dialog_ok'); // Use the online one
  await page.waitForFunction(() => JSON.parse(localStorage.getItem('mashawi_save') || '{}').day === 40, null, { timeout: 10000 });
  check((await local()).money === 9876, 'the chosen online save replaces this device\'s');
  await hit('continue_game');
  await waitPhase(page, 'prep');
  check((await state(page)).day === 40 && (await state(page)).money === 9876, 'Continue opens the adopted game');
  check(con2.errors().length === 0, `no errors on the second device (${con2.errors().length})`);
  await first_page.close();

  const errors = con.errors();
  check(errors.length === 0, `no browser or game errors (${errors.length})`);
  errors.slice(0, 6).forEach(e => console.log(e));
  await ctx.close();
} finally {
  await browser.close();
}
finish('web_cloud_test (webkit)');
