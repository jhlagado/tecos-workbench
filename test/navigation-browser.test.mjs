// A first visit to the Emulator page runs the starter card. Observe each arrow separately through real browser key events and the
// running page's screen, then complete and execute the partial command.
import {test} from 'node:test';
import assert from 'node:assert/strict';
import {fromTecos} from './lib/root.mjs';
import {web} from './lib/page.mjs';
import {serve} from './lib/serve.mjs';
import {startOnVdp} from './lib/workbench.mjs';

test('browser arrows preserve empty history and recall, edit and execute stored commands', {timeout:120_000}, async t=>{
 web();
 const server=await serve();
 t.after(()=>server.close());
 const browser=await fromTecos('playwright').chromium.launch();
 t.after(()=>browser.close());
 const page=await browser.newPage();
 const errors=[];
 page.on('pageerror',error=>errors.push(error.message));
 await startOnVdp(page); // The VDP's text is read here.
 await page.goto(`http://127.0.0.1:${server.address().port}/#/emulator`);
 await page.waitForFunction(()=>globalThis.tecos?.screen().includes('A:WORK>'),null,{timeout:60_000});
 await page.click('[data-testid=vdp]');
 await page.keyboard.type('TY');
 await page.waitForFunction(()=>globalThis.tecos.screen().includes('A:WORK>TY_'));
 // The following character witnesses that the earlier arrow left the FIFO.
 // Checking after each one prevents opposite cursor moves cancelling out.
 for(const [arrow,next,text] of [['ArrowUp','P','A:WORK>TYP_'],['ArrowDown','E','A:WORK>TYPE_']]){
  await page.keyboard.press(arrow);
  await page.keyboard.type(next);
  await page.waitForFunction(expected=>globalThis.tecos.screen().includes(expected),text);
 }
 await page.keyboard.type(' C:STARTUP.CMD');
 await page.waitForFunction(()=>globalThis.tecos.screen().includes('A:WORK>TYPE C:STARTUP.CMD_'));
 await page.keyboard.press('Enter');
 await page.waitForFunction(()=>{
  const lines=globalThis.tecos.screen();
  return lines.includes('CON VDP 40')&&lines.includes('WELCOME');
 },null,{timeout:60_000});
 await page.keyboard.press('Escape');
 await page.waitForFunction(()=>globalThis.tecos.screen().includes('A:WORK>'));
 // Use the active last line: earlier command echoes remain on the screen.
 const active=expected=>globalThis.tecos.screen().filter(line=>line.trim()).at(-1)===expected;
 for(const text of ['ECHO FIRST','ECHO SECOND']){
  await page.keyboard.type(text);
  await page.keyboard.press('Enter');
  await page.waitForFunction(active,'A:WORK>');
 }
 await page.keyboard.type('partial');
 await page.waitForFunction(active,'A:WORK>partial_');
 for(const [key,text] of [['ArrowUp','ECHO SECOND'],['ArrowUp','ECHO FIRST'],['ArrowDown','ECHO SECOND'],['ArrowDown',''],['ArrowUp','ECHO SECOND']]){
  await page.keyboard.press(key);
  await page.waitForFunction(active,'A:WORK>'+text+'_');
 }
 for(let i=0;i<6;i++)await page.keyboard.press('Backspace');
 await page.keyboard.type('THIRD');
 await page.waitForFunction(active,'A:WORK>ECHO THIRD_');
 await page.keyboard.press('Enter');
 await page.waitForFunction(()=>{
  const lines=globalThis.tecos.screen();
  return lines.includes('THIRD')&&lines.filter(line=>line.trim()).at(-1)==='A:WORK>';
 });
 assert.deepEqual(errors,[]);
});
