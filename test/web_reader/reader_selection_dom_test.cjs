const {readFileSync} = require('node:fs');
const assert = require('node:assert/strict');
const {JSDOM} = require('jsdom');
const source = readFileSync('lib/features/web_reader/js/web_reader_js.dart', 'utf8');
function script(name) {
  return source.split(`static const String ${name} = '''`)[1].split("''';")[0]
    .replaceAll('\\\\', '\\');
}
const dom = new JSDOM('<article>  <header>Ignore header</header><p>Same sentence.</p><script>ignore script</script><p>Same sentence.</p></article>', {runScripts: 'outside-only'});
const w = dom.window;
let message;
w.in4upChannel = {postMessage: value => message = JSON.parse(value)};
w.eval(script('setupSelectionListenerScript'));
const range = w.document.createRange();
const selected = w.document.querySelectorAll('p')[1].firstChild;
range.setStart(selected, 5);
range.setEnd(selected, 13);
w.getSelection().addRange(range);
w.document.dispatchEvent(new w.Event('mouseup'));
const article = w.eval(script('extractMainTextScript')).trim();
assert.equal(article, 'Same sentence.Same sentence.');
assert.equal(message.text, 'sentence');
assert.equal(message.readingOffset, 'Same sentence.'.length + 5);
assert.equal(article.slice(message.readingOffset, message.readingOffset + message.text.length), message.text);
console.log('PASS reader selection: repeated content maps to selected DOM occurrence');

// WEB-THUA-TU-PHAP-001 (THƯ-58): tap từ trên trang có dấu (Pāḷi/Việt) phải là
// MỘT token — bản cũ dùng lớp ký tự ASCII nên "dhammadānaṃ" vỡ thành mảnh và
// tra từ điển sai. Kiểm: token nguyên vẹn, recall-meta khớp khoá Unicode,
// click gửi đúng cả từ.
{
  const hlStart = source.indexOf('static String buildHighlightScript');
  const hlBodyStart = source.indexOf("return '''", hlStart) + "return '''".length;
  const hlBodyEnd = source.indexOf("'''", hlBodyStart);
  const config = {
    mode: 'cefrLevel',
    cefrDictionary: {},
    difficultyDictionary: {},
    recallDictionary: {'dhammadānaṃ': {saved: true, note: true}},
    colors: {cefr: {a1: '#111111', a2: '#222222', b1: '#333333', b2: '#444444', c1: '#555555', c2: '#666666'}},
    visibleWordTypes: [],
    hideAllWordTypes: false,
    wordTypeBold: {},
    suffixes: {},
    showRecallMarkers: true,
  };
  const highlightScript = source
    .slice(hlBodyStart, hlBodyEnd)
    .replaceAll('\\\\', '\\')
    .replaceAll('\\$', '$')
    .replace('$configJson', JSON.stringify(config));
  const dom2 = new JSDOM(
    '<!DOCTYPE html><body><article><p>Idaṃ dhammadānaṃ pacāmi. Pāḷi của Phật, don\'t stop.</p></article></body>',
    {runScripts: 'outside-only'},
  );
  const w2 = dom2.window;
  const tapMessages = [];
  w2.in4upChannel = {postMessage: value => tapMessages.push(JSON.parse(value))};
  w2.eval(highlightScript);
  const spans = [...w2.document.querySelectorAll('.in4up-word')];
  assert.deepEqual(
    spans.map((s) => s.textContent),
    ['Idaṃ', 'dhammadānaṃ', 'pacāmi', 'Pāḷi', 'của', 'Phật', "don't", 'stop'],
    'từ có dấu phải nguyên token, từ ASCII giữ nguyên',
  );
  const target = spans.find((s) => s.textContent === 'dhammadānaṃ');
  assert.ok(target, 'phải có span cho cả từ dhammadānaṃ');
  assert.match(target.style.outline, /76,175,80/, 'recall-meta (saved) phải khớp khoá Unicode');
  assert.match(target.style.boxShadow, /255,193,7/, 'recall-meta (note) phải khớp khoá Unicode');
  target.dispatchEvent(new w2.MouseEvent('click', {bubbles: true}));
  assert.equal(tapMessages.length, 1);
  assert.equal(tapMessages[0].word, 'dhammadānaṃ', 'tap phải gửi cả từ có dấu về Flutter');
  assert.match(tapMessages[0].contextText, /Pāḷi của Phật/);
  console.log('PASS reader unicode word-tap: Pāḷi/Viet words stay whole and recall keys match');
}
