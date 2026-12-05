const fs = require('fs');
const assert = require('assert');
const cp = require('child_process');
(async () => {
  const {instance} = await WebAssembly.instantiate(fs.readFileSync('results/assign5/mystery.wasm'));
  let originals = 0;
  for (const test of require('../../assign5/program/wasm/src/tests.js')((name, test) => {
    test(instance.exports); originals++;
  })) test();
  assert.equal(originals, 5);
  const expected = cp.execFileSync('results/assign5/oracle', {encoding: 'utf8'}).trim().split('\n').map(Number);
  expected.forEach((n,i) => assert.equal(instance.exports.mystery(i+1), n));
  const summary = {originals, assembly_differential: expected.length, domain: 'positive 1..10000; terminating signed-i32 trajectories', private_grader: false};
  fs.writeFileSync('results/assign5/summary.json', JSON.stringify(summary,null,2)+'\n');
  console.log('PASS', JSON.stringify(summary));
})().catch(e => {console.error(e);process.exit(1)});
