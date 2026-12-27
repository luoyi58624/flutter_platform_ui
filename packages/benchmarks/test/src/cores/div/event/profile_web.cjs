// 从临时目录运行。只响应当前构建的本地资源，不开端口，不连接用户的浏览器。
const { chromium } = require('playwright-core');
const fs = require('node:fs');
const path = require('node:path');

const [root, prefix, count = '20', batch = '200', warm = '40'] = process.argv.slice(2);
const cases = 'tap,tapPhases,mouseTap,mouseConnected,secondary,doubleTap,longPress,cancel,raw,raw10,horizontal,vertical,tapDrag,pan,pinch,panZoom,hover,wheel,raw100,rawLeaf10,rawLeaf100,rotation,horizontalCancel,verticalCancel,panCancel,tap10,tapExit,twoPan,wheelConsumed'.split(',');
const base = path.resolve(root);
const origin = 'http://127.0.0.1:48991';
const mime = {
  '.js': 'text/javascript', '.html': 'text/html', '.wasm': 'application/wasm',
  '.json': 'application/json', '.ttf': 'font/ttf', '.otf': 'font/otf',
};

async function withPage(options, exercise) {
  const browser = await chromium.launch({
    executablePath: process.env.EVENT_BROWSER, headless: true, chromiumSandbox: true,
    args: ['--disable-background-networking', '--disable-component-update', '--disable-sync', '--no-first-run'],
  });
  try {
    const page = await browser.newPage({
      viewport: { width: 1024, height: 768 }, deviceScaleFactor: 1, serviceWorkers: 'block',
    });
    const errors = [];
    page.on('pageerror', error => { errors.push(String(error)); console.error(String(error)); });
    page.on('console', msg => { if (msg.type() === 'error') console.error(msg.text()); });
    await page.route('**/*', route => {
      const url = new URL(route.request().url());
      const file = path.resolve(base, '.' + (url.pathname === '/' ? '/index.html' : decodeURIComponent(url.pathname)));
      if (url.origin !== origin || !file.startsWith(base + path.sep) || !fs.existsSync(file)) {
        errors.push('未打包资源: ' + url.origin + url.pathname);
        return route.abort();
      }
      return route.fulfill({
        path: file, contentType: mime[path.extname(file)] ?? 'application/octet-stream',
        headers: { 'Cross-Origin-Opener-Policy': 'same-origin', 'Cross-Origin-Embedder-Policy': 'require-corp' },
      });
    });
    await page.goto(origin + '/?' + new URLSearchParams(options));
    const result = await exercise(page);
    if (errors.length) throw new Error(errors.join('\n'));
    return result;
  } finally {
    await browser.close();
  }
}

async function run(options, output) {
  const { data, version } = await withPage(options, async page => {
    await page.waitForFunction(() => typeof window.eventResult === 'string', null, { polling: 250, timeout: 120000 });
    return { data: JSON.parse(await page.evaluate(() => window.eventResult)), version: page.context().browser().version() };
  });
  if (data.error) throw new Error(data.error);
  const rows = data.csv.trim().split('\n');
  if (rows.length !== 1 + Number(batch) * cases.length) throw new Error('轨迹数错误');
  for (const line of rows.slice(1)) {
    const fields = line.split(',');
    const continuous = fields[4] === '4';
    if (!(+fields[5] > 0 && +fields[continuous ? 8 : 6] > 0)) throw new Error('时间量化为零: ' + line);
  }
  fs.writeFileSync(output, data.csv, {flag: 'wx'});
  console.log(output, version, data.step + 'us', rows.length - 1);
}

async function main() {
  if (!prefix || ![count, batch, warm].every(v => /^[1-9][0-9]*$/.test(v) && Number.isSafeInteger(+v)) || +batch < 3) {
    throw new Error('需要输出前缀、正整数轮数、至少 3 批采样和至少 1 批预热');
  }
  for (let round = 0; round < Number(count); round++) {
    const order = cases.map((_, i) => cases[(i + 7 * round) % cases.length]);
    if (round % 2) order.reverse();
    for (const baseline of ['listener', 'gesture']) {
      for (const mode of round % 2 ? ['engine','flutter'] : ['flutter','engine']) {
        const output = prefix + round + '-' + mode + '-' + baseline + '.csv';
        if (fs.existsSync(output)) throw new Error('文件已存在: ' + output);
        await run({
          EVENT_MODE: mode, EVENT_BASELINE: baseline, EVENT_CASES: order.join(','),
          EVENT_BATCHES: batch, EVENT_WARMUP: warm,
        }, output);
      }
    }
  }
}

module.exports = { withPage };
if (require.main === module) main().catch(error => { console.error(error); process.exitCode = 1; });
