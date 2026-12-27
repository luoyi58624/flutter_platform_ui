// 单独运行浏览器行为检查，不把这里的等待和日志计入性能基准。
const assert = require('node:assert/strict');
const { withPage } = require('./profile_web.cjs');

withPage({}, async page => {
  const mouse = page.mouse;
  await page.waitForFunction(() => window.eventState, null, { timeout: 5000 });
  await page.evaluate(() => {
    window.dom = [];
    for (const name of ['contextmenu', 'wheel']) {
      window.addEventListener(name, e => {
        window.dom.push([e.type, e.isTrusted, e.cancelable, e.defaultPrevented]);
      });
    }
  });
  await mouse.click(100, 100);
  await mouse.click(100, 100, { button: 'right' });
  await mouse.click(700, 100, { button: 'right' });
  for (const x of [100, 300, 500, 700, 900]) {
    await mouse.move(x, 100);
    await mouse.wheel(0, 40);
    // 等待浏览器派发，避免相邻 wheel 在同一动画帧合并。
    await page.waitForFunction(n => window.dom.length >= n, (x - 100) / 200 + 3, { timeout: 1000 });
  }
  await page.keyboard.down('Control');
  await mouse.wheel(0, -20);
  await page.keyboard.up('Control');
  await page.waitForFunction(() => window.dom.length >= 8, null, { timeout: 1000 });

  for (const x of [100, 600]) {
    await mouse.move(x, 200);
    await mouse.down();
    await mouse.move(x + 60, 200);
    await mouse.move(x + 80, 200);
    await mouse.move(x + 68, 200);
    await mouse.up();
  }
  const [events, dom] = await page.evaluate(() => [JSON.parse(window.eventState), window.dom]);
  console.log(JSON.stringify({ events, dom }));
  assert.deepEqual(dom, [
    ['contextmenu', true, true, true], ['contextmenu', true, true, false],
    ...[true, true, false, true, false, true].map(prevented => ['wheel', true, true, prevented]),
  ]);
  // 越阈笔仅开始，+20 与 -12 逐笔对半接力；仅左侧默认被动拖动保留点击。
  const relay = [
    ['start', 0], ['child', 10], ['parent', 10], ['child', -6], ['parent', -6],
    'child.end', 'parent.end',
  ];
  assert.deepEqual(events, [
    'ready', 'tap', 'secondary',
    ...[0, 20, 40, 40, 40].map(left => ['wheel', 40, left]),
    ['scale', Math.exp(0.1)],
    ...relay, 'tap', ...relay,
  ]);
}).catch(error => { console.error(error); process.exitCode = 1; });
