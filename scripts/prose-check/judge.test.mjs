import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const source = path.dirname(fileURLToPath(import.meta.url));

test('새 규칙을 별도로 채점하고, 과거 실행에는 측정값을 만들지 않는다', (t) => {
  // --save까지 시험할 수 있도록 기준 파일과 스크립트를 함께 복사한다.
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'prose-judge-'));
  t.after(() => fs.rmSync(tmp, { recursive: true, force: true }));
  const scriptDir = path.join(tmp, 'scripts', 'prose-check');
  fs.mkdirSync(path.join(scriptDir, 'pairs'), { recursive: true });
  fs.symlinkSync(path.resolve(source, '../../plugins'), path.join(tmp, 'plugins'), 'dir');
  for (const file of ['judge.mjs', 'pairs/style.tsv', 'pairs/results.json', 'pairs/judge-results.json']) {
    fs.copyFileSync(path.join(source, file), path.join(scriptDir, file));
  }
  const judge = (...args) => execFileSync(process.execPath, [path.join(scriptDir, 'judge.mjs'), ...args], {
    encoding: 'utf8', env: { ...process.env, PROSE_CHECK_HOME: tmp },
  });
  judge('--prepare', '--runs=1');
  const dir = path.join(tmp, 'judge', fs.readdirSync(path.join(tmp, 'judge'))[0]);
  const keyFile = path.join(dir, 'key.json');
  const key = JSON.parse(fs.readFileSync(keyFile, 'utf8'));
  const prompts = fs.readFileSync(path.join(dir, 'jobs.json'), 'utf8');
  assert.doesNotMatch(prompts, /s00[135]|s038|key\.json|K13|K14/);
  assert.deepEqual(key.readingExpect, { s001: 'K13', s003: 'K14', s005: 'K13', s038: 'K13' });

  const findings = {
    's001-before': '[K13]', 's001-after': '[K13]',
    's003-before': '[K14]', 's003-after': '[K13]',
    's005-before': '[STE 3.6]',
    's007-before': '[K13, STE 3.7]', 's007-after': '[K13]',
    's008-before': '[K13]', 's008-after': '[K13, STE 3.7]',
  };
  for (const [file, rows] of Object.entries(key.files)) {
    const lines = rows.flatMap(({ id, side }, i) => {
      const finding = findings[`${id}-${side}`];
      return finding ? [`${file}:${2 * i + 1} ${finding} 시험\n  → 새 문장\n`] : [];
    });
    fs.writeFileSync(path.join(dir, 'reports', `r1-${file}`), lines.join(''));
  }

  const out = judge('--score', dir, '--show', '--save');
  assert.match(out, /1\/1 s003 .*모델 검토 기대 K14/);
  assert.match(out, /r1 \[K14\] 시험\n\s*→ 새 문장/);
  assert.match(out, /이 쌍과 태그로 측정한 기준이 없다/);
  const saved = JSON.parse(fs.readFileSync(path.join(scriptDir, 'pairs', 'judge-results.json'), 'utf8'));
  assert.equal(saved.scoped, 26);
  assert.deepEqual(saved.detected, [1]);
  assert.deepEqual(saved.flagged, [1]);
  assert.deepEqual(saved.after, [1]);
  assert.deepEqual(saved.pairs.s008.after, ['STE 3.7']);
  assert.deepEqual(saved.reading, { expect: key.readingExpect, before: [2], after: [1] });
  assert.match(judge('--score', dir), /같은 쌍·태그의 기준과 비교/);
  delete key.readingExpect.s038;
  fs.writeFileSync(keyFile, JSON.stringify(key));
  assert.match(judge('--score', dir), /이 쌍과 태그로 측정한 기준이 없다/);
  delete key.readingExpect;
  fs.writeFileSync(keyFile, JSON.stringify(key));
  assert.match(judge('--score', dir), /기존 규칙만 채점했다/);
});
