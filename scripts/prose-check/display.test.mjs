import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const check = fileURLToPath(new URL('../../plugins/writing/skills/prose-check/scripts/check.mjs', import.meta.url));

function fixture(t, file, text) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'prose-display-'));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  const write = (s) => fs.writeFileSync(path.join(dir, file), s);
  write(text);
  const report = (...args) => {
    const r = spawnSync(process.execPath, [check, '--json', '--no-morph', '--all', ...args, file], { cwd: dir, encoding: 'utf8' });
    assert.ok(r.status === 0 || r.status === 1, r.stderr);
    return JSON.parse(r.stdout);
  };
  return { dir, write, report };
}

test('JSON의 문자열 값에서 문구를 찾고 키와 실제 인용문은 건너뛴다', (t) => {
  const { report } = fixture(t, 'copy.json', String.raw`{
    "좋은 질문입니다.": "제목",
    "rows": ["좋은 질문입니다.", {"text": "\uC88B은 질문입니다."}],
    "quote": "예시 \"좋은 질문입니다.\" 뒤에 좋은 질문입니다.",
    "next": "첫 줄\n좋은 질문입니다.",
    "sentence": "첫 줄\nOpen the file; close the window."
  }`);
  const { candidates, sentences } = report();
  assert.deepEqual(candidates.map((c) => [c.word, c.line]), [
    ['좋은 질문', 3], ['좋은 질문', 3], ['좋은 질문', 4], ['좋은 질문', 5],
  ]);
  assert.deepEqual(sentences.map((c) => [c.tag, c.line]), [['세미콜론 · STE 8.1', 6]]);
});

test('HTML 본문과 표시 속성에서 실제 문구의 원본 줄을 보고한다', (t) => {
  const { report } = fixture(t, 'copy.html', [
    '<p>좋은 질문입니다. “좋은 질문입니다.”</p>',
    '<img alt="좋은 질문입니다."',
    "  title='&quot;좋은 질문입니다.&quot; 좋은 질문입니다.'>",
    '<input aria-label="안내',
    '좋은 질문입니다." placeholder="좋은&#32;질문입니다.">',
    '<img class="좋은 질문입니다." data-alt="좋은 질문입니다." onclick="if (a > b) f(\'좋은 질문입니다.\')">',
    "<script>const raw = '<img alt=\"좋은 질문입니다.\">';</script>",
    '<!-- <img alt="좋은 질문입니다."> -->',
    '<blockquote><img alt="좋은 질문입니다.">좋은 질문입니다.</blockquote>',
    '<textarea placeholder="좋은 질문입니다."></textarea>',
    '<img title="&quot;좋은 질문입니다.&quot; `좋은 질문입니다.` 좋은 질문입니다.">',
    '<p',
    ' title="설정">좋은 질문입니다.</p>',
  ].join('\n'));
  assert.deepEqual(report().candidates.map((c) => [c.word, c.line, c.where]), [
    ['좋은 질문', 1, ''], ['좋은 질문', 2, '속성'], ['좋은 질문', 3, '속성'],
    ['좋은 질문', 5, '속성'], ['좋은 질문', 5, '속성'],
    ['좋은 질문', 10, '속성'], ['좋은 질문', 11, '속성'], ['좋은 질문', 13, ''],
  ]);
});

test('마크다운 인용과 코드 예시에 들어 있는 HTML 속성은 건너뛴다', (t) => {
  const { report } = fixture(t, 'copy.md', [
    '> <img alt="좋은 질문입니다.">',
    '`<img alt="좋은 질문입니다.">`',
    '~~~html',
    '<img alt="좋은 질문입니다.">',
    '~~~',
    '<img alt="좋은 질문입니다.">',
  ].join('\n'));
  assert.deepEqual(report().candidates.map((c) => c.line), [6]);
});

test('변경 줄 검사에서 같은 JSON 값이 여러 줄에 있어도 바뀐 줄만 보고한다', (t) => {
  const { dir, write, report } = fixture(t, 'copy.json', '[\n"좋은 질문입니다.",\n"설정"\n]\n');
  const git = (...args) => execFileSync('git', ['-C', dir, '-c', `core.hooksPath=${os.devNull}`, '-c', 'commit.gpgSign=false', ...args], { stdio: 'pipe' });
  git('init', '--quiet');
  git('add', 'copy.json');
  git('-c', 'user.email=prose@example.test', '-c', 'user.name=prose-check', 'commit', '--quiet', '-m', 'fixture');
  write('[\n"좋은 질문입니다.",\n"좋은 질문입니다."\n]\n');
  assert.deepEqual(report('--diff').candidates.map((c) => c.line), [3]);
  git('add', 'copy.json');
  write('[\n"설정",\n"저장"\n]\n');
  assert.deepEqual(report('--staged').candidates.map((c) => c.line), [3]);
});
