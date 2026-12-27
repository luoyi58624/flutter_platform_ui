// 每次只启动一个独立的无头浏览器，拦截到本地构建，不连接用户窗口。
const { withPage } = require('../event/profile_web.cjs');
const fs = require('node:fs');

async function main() {
  const [, , root, output] = process.argv;
  if (!root || !output || fs.existsSync(output)) throw new Error('需要本地构建目录和未使用的输出路径');
  const options = Object.fromEntries(Object.entries(process.env).filter(([key]) => key.startsWith('MOUNT_')));
  options.MOUNT_PROCESS_ID = String(process.pid);
  const frames = await withPage(options, async page => {
    await page.waitForFunction(() => typeof window.mountResult === 'string', null, { polling: 50, timeout: 8300 });
    const raw = await page.evaluate(() => window.mountResult);
    const header = JSON.parse(raw.split('\n', 1)[0]);
    if (header.error) throw new Error(header.error);
    console.log(page.context().browser().version(), header.check ?? [header.case, header.mode, header.rounds, header.hz]);
    return raw;
  });
  fs.writeFileSync(output, frames, {flag: 'wx'});
}

main().catch(error => { console.error(error); process.exitCode = 1; });
