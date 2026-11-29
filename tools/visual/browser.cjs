const path=require('node:path');
let playwright=process.env.PW_MODULE;
if(!playwright) {
  try { playwright=require.resolve('playwright'); }
  catch { playwright=path.join(require('node:os').homedir(),'.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules/playwright'); }
}
const {chromium}=require(playwright);
module.exports=()=>chromium.launch({channel:'chrome',args:['--use-angle=metal','--disable-background-timer-throttling','--disable-renderer-backgrounding']});
