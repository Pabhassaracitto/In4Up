import 'dart:convert';

//
// Tập hợp các JavaScript strings được inject vào WebView
// Mỗi function được tách riêng để dễ debug và maintain

class WebReaderJS {
  WebReaderJS._();

  /// Script chính: wrap từng từ trong <span>, gắn click handler
  /// Nhận config JSON từ Flutter
  static String buildHighlightScript(String configJson) {
    return '''
(function() {
  // ── Config từ Flutter ──────────────────────────────────
  const CONFIG = $configJson;
  const MODE = CONFIG.mode;
  const CEFR_DICT = CONFIG.cefrDictionary || {};
  const DIFFICULTY_DICT = CONFIG.difficultyDictionary || {};
  const RECALL_DICT = CONFIG.recallDictionary || {};
  const COLORS = CONFIG.colors || {};
  const VISIBLE_WORD_TYPES = new Set(CONFIG.visibleWordTypes || []);
  const HIDE_ALL_WORD_TYPES = !!CONFIG.hideAllWordTypes;
  const WORDTYPE_BOLD = CONFIG.wordTypeBold || {};
  const SUFFIXES = CONFIG.suffixes || {};
  // READ-630-03: marker "từ đã lưu" chỉ hiện khi Flutter gửi true
  const SHOW_RECALL = !!CONFIG.showRecallMarkers;

  // WEB-THUA-TU-PHAP-001: từ có dấu (Pāḷi/Việt/...) phải là MỘT token tra từ.
  // Lớp ký tự từ kiểu cũ chỉ gồm chữ-số-gạch dưới ASCII nên từ như
  // "dhammadānaṃ" vỡ thành nhiều mảnh và tra sai từ điển. Unicode property
  // escapes dưới đây khớp normalizeVocabKey ở Dart (chữ + dấu tổ hợp + số);
  // WebView cũ không hỗ trợ thì RegExp constructor ném lỗi và lùi về lớp cũ.
  const NON_WORD_RE = (() => {
    try { return new RegExp("[^\\\\p{L}\\\\p{M}\\\\p{N}']+", "gu"); }
    catch (e) { return /[^\\w']/g; }
  })();
  const WORD_TOKEN_RE = (() => {
    try {
      return new RegExp(
        "[\\\\p{L}\\\\p{M}\\\\p{N}_']+|[^\\\\p{L}\\\\p{M}\\\\p{N}_\\\\s']+|\\\\s+",
        "gu",
      );
    } catch (e) { return /[\\w']+|[^\\w\\s]+|\\s+/g; }
  })();
  const WORD_ONLY_RE = (() => {
    try { return new RegExp("^[\\\\p{L}\\\\p{M}\\\\p{N}_']+\$", "u"); }
    catch (e) { return /^[\\w']+\$/; }
  })();

  // ── Cleanup script (xóa highlight cũ) ─────────────────
  function removeHighlights() {
    const spans = document.querySelectorAll('.in4up-word');
    spans.forEach(span => {
      const text = document.createTextNode(span.textContent);
      span.parentNode.replaceChild(text, span);
    });
    // Merge adjacent text nodes
    document.body.normalize();
  }

  // ── Word Classification ────────────────────────────────
  function classifyWord(word) {
    const w = word.toLowerCase().replace(NON_WORD_RE, '');
    if (!w || w.length <= 1) return null;

    if (MODE === 'cefrLevel') {
      // Tra dict trước
      if (CEFR_DICT[w]) return { mode: 'cefr', level: CEFR_DICT[w] };

      // Heuristic suffix
      if (w.length <= 3) return { mode: 'cefr', level: 'a1' };
      if (w.length <= 5) return { mode: 'cefr', level: 'a2' };
      if (w.length <= 8) return { mode: 'cefr', level: 'b1' };
      return { mode: 'cefr', level: 'b2' };
    }

    if (MODE === 'difficulty') {
      if (DIFFICULTY_DICT[w]) {
        return { mode: 'difficulty', level: DIFFICULTY_DICT[w] };
      }
      return null;
    }

    if (MODE === 'wordType') {
      // Stop words
      const stopWords = new Set(['the','a','an','is','are','was','were','be',
        'been','being','have','has','had','do','does','did','will','would',
        'could','should','can','to','of','in','for','on','with','at','by',
        'from','as','and','but','or','not','i','you','he','she','it','we',
        'they','me','my','your','his','her','our','their','this','that',
        'these','those','it','its']);
      const pronouns = new Set(['i','you','he','she','it','we','they','me',
        'him','her','us','them','my','your','his','our','their']);
      const determiners = new Set(['a','an','the','some','any','every','each',
        'both','either','neither','all','few','many','much','several']);
      const prepositions = new Set(['in','on','at','by','for','with','about',
        'against','between','into','through','during','before','after',
        'above','below','to','from','up','down','of','off','over','under']);
      const conjunctions = new Set(['and','but','or','nor','for','yet','so',
        'although','because','since','unless','while','whereas','if','after',
        'before','when','where','whether','though']);
      const commonVerbs = new Set(['be','have','do','say','get','make','go',
        'know','take','see','come','think','look','want','give','use','find',
        'tell','ask','seem','feel','try','leave','call','keep','let','begin',
        'show','hear','play','run','move','live','believe','hold','bring',
        'happen','write','sit','stand','lose','pay','meet','include','continue',
        'set','learn','change','lead','understand','watch','follow','stop',
        'create','speak','read','spend','grow','open','walk','win','offer',
        'remember','love','consider','appear','buy','wait','serve','die',
        'send','expect','stay','fall','cut','reach','kill','remain','suggest',
        'raise','pass','sell','require','report','decide','pull']);

      if (pronouns.has(w)) return { mode: 'wordType', type: 'pronoun' };
      if (determiners.has(w)) return { mode: 'wordType', type: 'determiner' };
      if (prepositions.has(w)) return { mode: 'wordType', type: 'preposition' };
      if (conjunctions.has(w)) return { mode: 'wordType', type: 'conjunction' };
      if (commonVerbs.has(w)) return { mode: 'wordType', type: 'verb' };

      // Suffix-based
      const suffixes = SUFFIXES;
      for (const [type, list] of Object.entries(suffixes)) {
        for (const suffix of list) {
          if (w.endsWith(suffix) && w.length > suffix.length + 2) {
            return { mode: 'wordType', type };
          }
        }
      }

      // Default: noun nếu không phải stop word và > 4 chars
      if (!stopWords.has(w) && w.length > 4) {
        return { mode: 'wordType', type: 'noun' };
      }

      return null;
    }

    return null;
  }

  function getColor(classification) {
    if (!classification) return null;
    if (classification.mode === 'cefr') {
      return (COLORS.cefr || {})[classification.level];
    }
    if (classification.mode === 'wordType') {
      if (HIDE_ALL_WORD_TYPES) return null;
      if (VISIBLE_WORD_TYPES.size > 0 && !VISIBLE_WORD_TYPES.has(classification.type)) {
        return null;
      }
      return (COLORS.wordType || {})[classification.type];
    }
    if (classification.mode === 'difficulty') {
      return (COLORS.difficulty || {})[classification.level];
    }
    return null;
  }

  function getRecallMeta(word) {
    const w = word.toLowerCase().replace(NON_WORD_RE, '');
    return RECALL_DICT[w] || null;
  }

  function applyRecallStyle(span, meta) {
    if (!SHOW_RECALL || !meta) return;
    if (meta.saved) {
      span.style.outline = '1px solid rgba(76,175,80,0.45)';
      span.style.outlineOffset = '1px';
    }
    if (meta.note) {
      span.style.boxShadow = 'inset 0 -2px 0 rgba(255,193,7,0.75)';
    }
    if (meta.due) {
      span.style.borderTop = '2px solid rgba(244,67,54,0.85)';
    }
  }

  function getScrollProgress() {
    const scrollTop = window.scrollY || document.documentElement.scrollTop || 0;
    const scrollHeight = Math.max(
      document.body.scrollHeight || 0,
      document.documentElement.scrollHeight || 0
    );
    const viewportHeight = window.innerHeight || document.documentElement.clientHeight || 0;
    const maxScrollable = Math.max(1, scrollHeight - viewportHeight);
    return Math.max(0, Math.min(1, scrollTop / maxScrollable));
  }

  function getContextTextForNode(node, focusText) {
    const element = node && node.closest
      ? node.closest('p, li, blockquote, h1, h2, h3, h4, td, th, figcaption, article, main')
      : null;
    let text = '';
    if (element) {
      text = (element.innerText || element.textContent || '').replace(/\s+/g, ' ').trim();
    }
    if (!text && node) {
      text = ((node.innerText || node.textContent || '') + '').replace(/\s+/g, ' ').trim();
    }
    const focus = (focusText || '').replace(/\s+/g, ' ').trim();
    if (!text) return focus;
    if (!focus || text.length <= 260) return text;

    const lower = text.toLowerCase();
    const index = lower.indexOf(focus.toLowerCase());
    if (index < 0) return text.slice(0, 260).trim();

    const start = Math.max(0, index - 90);
    const end = Math.min(text.length, index + focus.length + 120);
    return text.slice(start, end).trim();
  }

  // ── Text node walker ──────────────────────────────────
  function processTextNode(textNode) {
    const text = textNode.textContent;
    if (!text || text.trim().length < 2) return;

    // Skip nếu parent là script, style, input, etc.
    const parent = textNode.parentNode;
    if (!parent) return;
    const tag = parent.tagName ? parent.tagName.toLowerCase() : '';
    if (['script','style','noscript','code','pre','textarea',
         'input','button','select','option'].includes(tag)) return;
    // Skip nếu đã là in4up span
    if (parent.classList && parent.classList.contains('in4up-word')) return;

    // Tokenize: chia thành words + non-words
    const tokens = text.match(WORD_TOKEN_RE);
    if (!tokens || tokens.length <= 1) return;

    const fragment = document.createDocumentFragment();
    let hasHighlight = false;

    tokens.forEach(token => {
      if (!WORD_ONLY_RE.test(token) || token.length <= 1) {
        fragment.appendChild(document.createTextNode(token));
        return;
      }

      const classification = classifyWord(token);
      const color = getColor(classification);
      const recallMeta = getRecallMeta(token);

      if (color && color !== 'transparent') {
        const span = document.createElement('span');
        span.className = 'in4up-word';
        span.setAttribute('data-word', token.toLowerCase());
        span.setAttribute('data-type',
          classification.mode === 'cefr'
            ? classification.level
            : classification.mode === 'difficulty'
              ? classification.level
              : classification.type);
        span.textContent = token;
        const isBold = classification.mode === 'wordType' && !!WORDTYPE_BOLD[classification.type];
        span.style.cssText = [
          'background-color: ' + color + '22',
          'border-bottom: 2px solid ' + color,
          'border-radius: 2px',
          'cursor: pointer',
          'padding: 0 1px',
          'transition: background-color 0.15s',
          isBold ? 'font-weight: 700' : '',
        ].join(';');

        // Hover effect via JS (không dùng CSS class để tránh xung đột)
        span.addEventListener('mouseover', () => {
          span.style.backgroundColor = color + '44';
        });
        span.addEventListener('mouseout', () => {
          span.style.backgroundColor = color + '22';
        });

        applyRecallStyle(span, recallMeta);

        // Click → gửi message về Flutter
        span.addEventListener('click', (e) => {
          e.stopPropagation();
          e.preventDefault();
          window.in4upChannel.postMessage(JSON.stringify({
            type: 'wordTap',
            word: token,
            wordType: classification.mode === 'cefr'
              ? null
              : classification.type,
            cefrLevel: classification.mode === 'cefr'
              ? classification.level
              : null,
            contextText: getContextTextForNode(span, token),
            scrollProgress: getScrollProgress(),
          }));
        });

        fragment.appendChild(span);
        hasHighlight = true;
      } else {
        // Non-highlighted word: vẫn gắn click để tra từ
        const span = document.createElement('span');
        span.className = 'in4up-word in4up-plain';
        span.setAttribute('data-word', token.toLowerCase());
        span.textContent = token;
        span.style.cssText = 'cursor: pointer;';
        applyRecallStyle(span, recallMeta);
        span.addEventListener('click', (e) => {
          e.stopPropagation();
          e.preventDefault();
          window.in4upChannel.postMessage(JSON.stringify({
            type: 'wordTap',
            word: token,
            wordType: null,
            cefrLevel: null,
            contextText: getContextTextForNode(span, token),
            scrollProgress: getScrollProgress(),
          }));
        });
        fragment.appendChild(span);
      }
    });

    if (hasHighlight) {
      parent.replaceChild(fragment, textNode);
    }
  }

  // ── Main: walk DOM ────────────────────────────────────
  function walkDOM(node) {
    if (node.nodeType === Node.TEXT_NODE) {
      processTextNode(node);
      return;
    }
    // Skip heavy nodes
    if (node.nodeType !== Node.ELEMENT_NODE) return;
    const tag = node.tagName ? node.tagName.toLowerCase() : '';
    if (['script','style','noscript','iframe','svg','img',
         'video','audio','canvas'].includes(tag)) return;

    // Clone childNodes karena akan dimodifikasi
    const children = Array.from(node.childNodes);
    children.forEach(child => walkDOM(child));
  }

  // ── Execute ───────────────────────────────────────────
  if (MODE === 'none') {
    removeHighlights();
  } else {
    removeHighlights(); // Xóa highlight cũ trước
    // Process main content only (tránh nav/footer/sidebar)
    const mainContent =
      document.querySelector('article') ||
      document.querySelector('[role="main"]') ||
      document.querySelector('main') ||
      document.querySelector('.content') ||
      document.querySelector('.post-content') ||
      document.querySelector('#content') ||
      document.body;

    walkDOM(mainContent);
  }

  console.log('[in4up] Highlight applied: mode=' + MODE);
})();
''';
  }

  /// Script để remove highlight
  static const String removeHighlightScript = '''
(function() {
  const spans = document.querySelectorAll('.in4up-word');
  spans.forEach(span => {
    const text = document.createTextNode(span.textContent);
    if (span.parentNode) span.parentNode.replaceChild(text, span);
  });
  document.body.normalize();
  console.log('[in4up] Highlights removed');
})();
''';

  /// Script lấy page title
  static const String getTitleScript = '''
document.title || document.querySelector('h1')?.textContent || '';
''';

  /// Script lấy selected text
  static const String getSelectionScript = '''
window.getSelection()?.toString() || '';
''';

  /// Script extract main text content (dùng để load vào Text Studio)
  static const String extractMainTextScript = '''
(function() {
  const el =
    document.querySelector('article') ||
    document.querySelector('[role="main"]') ||
    document.querySelector('main') ||
    document.querySelector('.content') ||
    document.querySelector('.post-content') ||
    document.body;

  // Clone để không ảnh hưởng page
  const clone = el.cloneNode(true);

  // Xóa script, style, nav, aside, footer, ads
  ['script','style','nav','aside','footer','header',
   '.ad','#ad','[class*="sidebar"]','[class*="related"]',
   '[class*="recommend"]','[class*="social"]'
  ].forEach(sel => {
    try { clone.querySelectorAll(sel).forEach(e => e.remove()); } catch(e) {}
  });

  // Lấy innerText (giữ line breaks tự nhiên)
  return clone.textContent || '';
})();
''';

  /// Rendered text from the main page content, including content below the fold.
  /// Semantic blocks are preferred; a text-node/Range fallback covers pages
  /// that render their copy inside generic div/span elements.
  static const String extractPageTextScript = '''
(function() {
  const root =
    document.querySelector('article') ||
    document.querySelector('[role="main"]') ||
    document.querySelector('main') ||
    document.querySelector('.content') ||
    document.querySelector('.post-content') ||
    document.body;
  const blockSelector = 'h1,h2,h3,h4,p,li,blockquote,td,th,figcaption,pre';
  const blocks = Array.from(root.querySelectorAll(blockSelector));
  const visible = [];
  const seen = new Set();

  blocks.forEach(el => {
    const ancestor = el.parentElement ? el.parentElement.closest(blockSelector) : null;
    if (ancestor && root.contains(ancestor)) return;
    if (el.closest('nav,aside,footer,[aria-hidden="true"]')) return;
    const style = window.getComputedStyle(el);
    if (style.display === 'none' || style.visibility === 'hidden' || style.opacity === '0') return;
    const rect = el.getBoundingClientRect();
    if (rect.width <= 0 || rect.height <= 0) return;
    const text = (el.innerText || el.textContent || '').replace(/\\s+/g, ' ').trim();
    if (!text || seen.has(text)) return;
    seen.add(text);
    visible.push(text);
  });

  if (visible.length) return visible.join('\\n\\n');

  // Generic, non-semantic page layouts: use text-node ranges to exclude nodes
  // that have no rendered area while still collecting content below the fold.
  const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
  const parts = [];
  let node;
  while ((node = walker.nextNode())) {
    const parent = node.parentElement;
    if (!parent || parent.closest('script,style,noscript,nav,header,footer,aside,[aria-hidden="true"]')) continue;
    const style = window.getComputedStyle(parent);
    if (style.display === 'none' || style.visibility === 'hidden' || style.opacity === '0') continue;
    const range = document.createRange();
    range.selectNodeContents(node);
    const rect = range.getBoundingClientRect();
    if (rect.width <= 0 || rect.height <= 0) continue;
    const text = (node.textContent || '').replace(/\\s+/g, ' ').trim();
    if (text) parts.push(text);
  }
  return parts.join(' ').replace(/\\s+/g, ' ').trim();
})();
''';

  /// Script setup text selection listener
  static const String setupSelectionListenerScript = '''
(function() {
  if (window.__in4upSelectionReady) return;
  window.__in4upSelectionReady = true;

  function getScrollProgress() {
    const scrollTop = window.scrollY || document.documentElement.scrollTop || 0;
    const scrollHeight = Math.max(
      document.body.scrollHeight || 0,
      document.documentElement.scrollHeight || 0
    );
    const viewportHeight = window.innerHeight || document.documentElement.clientHeight || 0;
    const maxScrollable = Math.max(1, scrollHeight - viewportHeight);
    return Math.max(0, Math.min(1, scrollTop / maxScrollable));
  }

  function buildContextText(selection) {
    if (!selection || selection.rangeCount === 0) return '';
    const range = selection.getRangeAt(0);
    const selectedText = (selection.toString() || '').replace(/\s+/g, ' ').trim();
    if (!selectedText) return '';

    const element = range.startContainer && range.startContainer.parentElement
      ? range.startContainer.parentElement.closest('p, li, blockquote, h1, h2, h3, h4, td, th, figcaption, article, main')
      : null;
    let text = '';
    if (element) {
      text = (element.innerText || element.textContent || '').replace(/\s+/g, ' ').trim();
    }
    if (!text) {
      text = selectedText;
    }
    if (text.length <= 320) return text;

    const lower = text.toLowerCase();
    const index = lower.indexOf(selectedText.toLowerCase());
    if (index < 0) return text.slice(0, 320).trim();

    const start = Math.max(0, index - 110);
    const end = Math.min(text.length, index + selectedText.length + 140);
    return text.slice(start, end).trim();
  }

  function readingOffset(selection) {
    const root = document.querySelector('article') || document.querySelector('[role="main"]') ||
      document.querySelector('main') || document.querySelector('.content') ||
      document.querySelector('.post-content') || document.body;
    const range = selection.getRangeAt(0);
    if (!root.contains(range.startContainer)) return null;
    const prefix = document.createRange();
    prefix.selectNodeContents(root);
    prefix.setEnd(range.startContainer, range.startOffset);
    const clean = fragment => {
      ['script','style','nav','aside','footer','header','.ad','#ad',
       '[class*="sidebar"]','[class*="related"]','[class*="recommend"]','[class*="social"]']
        .forEach(selector => fragment.querySelectorAll(selector).forEach(e => e.remove()));
      return fragment.textContent || '';
    };
    const full = clean(root.cloneNode(true));
    const before = clean(prefix.cloneContents());
    return Math.max(0, before.length - (full.length - full.trimStart().length));
  }

  function sendSelection() {
    const sel = window.getSelection();
    if (!sel || sel.toString().trim().length === 0) return;
    const text = sel.toString().trim();
    window.in4upChannel.postMessage(JSON.stringify({
      type: 'textSelected',
      text: text,
      contextText: buildContextText(sel),
      readingOffset: readingOffset(sel),
      scrollProgress: getScrollProgress(),
    }));
  }

  document.addEventListener('mouseup', sendSelection);

  // Touch devices
  document.addEventListener('touchend', function() {
    setTimeout(sendSelection, 100);
  }, { passive: true });

  console.log('[in4up] Selection listener ready');
})();
''';

  /// Script setup reading progress listener
  static const String setupReadingProgressListenerScript = '''
(function() {
  if (window.__in4upReadingProgressReady) return;
  window.__in4upReadingProgressReady = true;

  function getMainContent() {
    return document.querySelector('article') ||
      document.querySelector('[role="main"]') ||
      document.querySelector('main') ||
      document.querySelector('.content') ||
      document.querySelector('.post-content') ||
      document.body;
  }

  function getPreview() {
    const text = (getMainContent().innerText || getMainContent().textContent || '')
      .replace(/\s+/g, ' ')
      .trim();
    return text.slice(0, 220);
  }

  function getProgress() {
    const scrollTop = window.scrollY || document.documentElement.scrollTop || 0;
    const scrollHeight = Math.max(
      document.body.scrollHeight || 0,
      document.documentElement.scrollHeight || 0
    );
    const viewportHeight = window.innerHeight || document.documentElement.clientHeight || 0;
    const maxScrollable = Math.max(1, scrollHeight - viewportHeight);
    return Math.max(0, Math.min(1, scrollTop / maxScrollable));
  }

  let lastSent = -1;
  let timer = null;

  function sendProgress(force) {
    const progress = getProgress();
    if (!force && Math.abs(progress - lastSent) < 0.03) return;
    lastSent = progress;
    window.in4upChannel.postMessage(JSON.stringify({
      type: 'readingProgress',
      progress: progress,
      preview: getPreview(),
    }));
  }

  function schedule() {
    if (timer) clearTimeout(timer);
    timer = setTimeout(() => sendProgress(false), 120);
  }

  window.addEventListener('scroll', schedule, { passive: true });
  window.addEventListener('touchend', schedule, { passive: true });
  window.addEventListener('resize', schedule);

  setTimeout(() => sendProgress(true), 250);
  setTimeout(() => sendProgress(true), 1200);

  console.log('[in4up] Reading progress listener ready');
})();
''';

  static String buildRestoreScrollScript(double progress) {
    final clamped = progress.clamp(0.0, 1.0);
    return '''
(function() {
  const progress = $clamped;
  if (progress <= 0.01) return;

  function applyRestore() {
    const scrollHeight = Math.max(
      document.body.scrollHeight || 0,
      document.documentElement.scrollHeight || 0
    );
    const viewportHeight = window.innerHeight || document.documentElement.clientHeight || 0;
    const maxScrollable = Math.max(0, scrollHeight - viewportHeight);
    const target = Math.max(0, Math.min(maxScrollable, maxScrollable * progress));
    window.scrollTo({ top: target, behavior: 'auto' });
  }

  setTimeout(applyRestore, 120);
  setTimeout(applyRestore, 500);
  setTimeout(applyRestore, 1200);
})();
''';
  }

  static String buildPreciseFocusCueScript({
    String? term,
    String? anchorText,
    String? surroundingText,
    double? scrollProgress,
  }) {
    final encodedTerm = jsonEncode(term ?? '');
    final encodedAnchor = jsonEncode(anchorText ?? '');
    final encodedContext = jsonEncode(surroundingText ?? '');
    final encodedScroll = scrollProgress == null
        ? 'null'
        : scrollProgress.clamp(0.0, 1.0).toStringAsFixed(4);

    return '''
(function() {
  const term = ($encodedTerm || '').toString().trim();
  const anchorText = ($encodedAnchor || '').toString().trim();
  const surroundingText = ($encodedContext || '').toString().trim();
  const scrollProgress = $encodedScroll;

  function clearOldCue() {
    const old = document.getElementById('in4up-focus-cue');
    if (!old) return;
    const parent = old.parentNode;
    if (!parent) return;
    parent.replaceChild(document.createTextNode(old.textContent || ''), old);
    parent.normalize();
  }

  clearOldCue();

  // WEB-THUA-TU-PHAP-001: cùng lỗi vỡ-token như script highlight — chuẩn hoá
  // theo Unicode để khớp span từ có dấu (xem NON_WORD_RE ở buildHighlightScript).
  const NON_WORD_RE = (() => {
    try { return new RegExp("[^\\\\p{L}\\\\p{M}\\\\p{N}']+", "gu"); }
    catch (e) { return /[^\\w']/g; }
  })();

  function normalizeWord(value) {
    return (value || '').toLowerCase().replace(NON_WORD_RE, '');
  }

  function normalizeText(value) {
    return (value || '').toLowerCase().replace(/\s+/g, ' ').trim();
  }

  function getRoot() {
    return document.querySelector('article') ||
      document.querySelector('[role="main"]') ||
      document.querySelector('main') ||
      document.body;
  }

  function applyScrollProgress(progress) {
    if (progress == null || Number.isNaN(progress) || progress <= 0.01) return;
    function run() {
      const scrollHeight = Math.max(
        document.body.scrollHeight || 0,
        document.documentElement.scrollHeight || 0
      );
      const viewportHeight = window.innerHeight || document.documentElement.clientHeight || 0;
      const maxScrollable = Math.max(0, scrollHeight - viewportHeight);
      const target = Math.max(0, Math.min(maxScrollable, maxScrollable * progress));
      window.scrollTo({ top: target, behavior: 'auto' });
    }
    setTimeout(run, 60);
    setTimeout(run, 240);
  }

  function glowElement(el) {
    if (!el) return;
    el.scrollIntoView({ block: 'center', behavior: 'smooth' });
    const prevOutline = el.style.outline;
    const prevOutlineOffset = el.style.outlineOffset;
    const prevBoxShadow = el.style.boxShadow;
    const prevBackground = el.style.background;
    el.style.outline = '2px solid #64B5F6';
    el.style.outlineOffset = '2px';
    el.style.boxShadow = '0 0 0 6px rgba(100,181,246,0.18)';
    el.style.background = el.style.background || 'rgba(100,181,246,0.12)';
    setTimeout(() => {
      el.style.outline = prevOutline;
      el.style.outlineOffset = prevOutlineOffset;
      el.style.boxShadow = prevBoxShadow;
      el.style.background = prevBackground;
    }, 2600);
  }

  function findSpanSequence(rawText, scope) {
    const tokens = rawText
      .split(/\s+/)
      .map(normalizeWord)
      .filter(Boolean);
    if (!tokens.length) return null;

    const spans = Array.from((scope || document).querySelectorAll('.in4up-word'));
    for (let i = 0; i <= spans.length - tokens.length; i++) {
      let ok = true;
      for (let j = 0; j < tokens.length; j++) {
        if (normalizeWord(spans[i + j].textContent) !== tokens[j]) {
          ok = false;
          break;
        }
      }
      if (ok) return spans.slice(i, i + tokens.length);
    }
    return null;
  }

  function glowSpanGroup(group) {
    if (!group || !group.length) return false;
    group[0].scrollIntoView({ block: 'center', behavior: 'smooth' });
    group.forEach((el) => {
      el.style.outline = '2px solid #64B5F6';
      el.style.outlineOffset = '2px';
      el.style.boxShadow = '0 0 0 6px rgba(100,181,246,0.18)';
    });
    setTimeout(() => {
      group.forEach((el) => {
        el.style.outline = '';
        el.style.outlineOffset = '';
        el.style.boxShadow = '';
      });
    }, 2600);
    return true;
  }

  function findContextBlock() {
    const needle = normalizeText(surroundingText);
    const anchorNeedle = normalizeText(anchorText || term);
    if (!needle && !anchorNeedle) return null;

    const root = getRoot();
    const blocks = Array.from(
      root.querySelectorAll('p, li, blockquote, h1, h2, h3, h4, td, th, figcaption, article, main, section')
    );
    if (!blocks.length) blocks.push(root);

    let best = null;
    let bestScore = 0;
    const shortNeedle = needle.length > 120 ? needle.slice(0, 120) : needle;

    for (const el of blocks) {
      const text = normalizeText(el.innerText || el.textContent || '');
      if (!text) continue;
      let score = 0;
      if (needle && text.includes(needle)) score += 4;
      else if (shortNeedle && text.includes(shortNeedle)) score += 3;
      if (anchorNeedle && text.includes(anchorNeedle)) score += 2;
      if (score > bestScore) {
        best = el;
        bestScore = score;
      }
    }
    return best;
  }

  function markTextInElement(root, rawTarget) {
    const target = (rawTarget || '').trim();
    if (!target) return false;

    const walker = document.createTreeWalker(
      root,
      NodeFilter.SHOW_TEXT,
      {
        acceptNode(node) {
          if (!node || !node.textContent || !node.textContent.trim()) {
            return NodeFilter.FILTER_REJECT;
          }
          const parent = node.parentNode;
          const tag = parent && parent.tagName ? parent.tagName.toLowerCase() : '';
          if (['script','style','noscript','textarea','code','pre'].includes(tag)) {
            return NodeFilter.FILTER_REJECT;
          }
          return NodeFilter.FILTER_ACCEPT;
        }
      }
    );

    let node;
    while ((node = walker.nextNode())) {
      const text = node.textContent || '';
      const index = text.toLowerCase().indexOf(target.toLowerCase());
      if (index < 0) continue;
      try {
        const range = document.createRange();
        range.setStart(node, index);
        range.setEnd(node, index + target.length);
        const mark = document.createElement('mark');
        mark.id = 'in4up-focus-cue';
        mark.style.background = 'rgba(100,181,246,0.28)';
        mark.style.outline = '2px solid #64B5F6';
        mark.style.borderRadius = '4px';
        mark.style.padding = '0 2px';
        range.surroundContents(mark);
        mark.scrollIntoView({ block: 'center', behavior: 'smooth' });
        setTimeout(clearOldCue, 2600);
        return true;
      } catch (_) {}
    }
    return false;
  }

  applyScrollProgress(scrollProgress);

  const contextBlock = findContextBlock();
  if (contextBlock) {
    const scopedGroup = findSpanSequence(anchorText || term, contextBlock);
    if (glowSpanGroup(scopedGroup)) return;
    glowElement(contextBlock);
    if (anchorText && markTextInElement(contextBlock, anchorText)) return;
    if (term && markTextInElement(contextBlock, term)) return;
    return;
  }

  const directGroup = findSpanSequence(anchorText || term, document);
  if (glowSpanGroup(directGroup)) return;

  const root = getRoot();
  if (anchorText && markTextInElement(root, anchorText)) return;
  if (term) markTextInElement(root, term);
})();
''';
  }

  /// Script thêm floating action button vào trang web
  static String buildFabScript(String configJson) {
    return '''
(function() {
  // Xóa FAB cũ nếu có
  const old = document.getElementById('in4up-fab');
  if (old) old.remove();

  const config = $configJson;
  const mode = config.mode;

  const fab = document.createElement('div');
  fab.id = 'in4up-fab';
  fab.style.cssText = [
    'position: fixed',
    'bottom: 80px',
    'right: 16px',
    'width: 48px',
    'height: 48px',
    'border-radius: 50%',
    'background: #419DE2',
    'display: flex',
    'align-items: center',
    'justify-content: center',
    'cursor: pointer',
    'z-index: 99999',
    'box-shadow: 0 4px 16px rgba(108,99,255,0.4)',
    'transition: transform 0.2s',
    'font-size: 20px',
  ].join(';');

  const icons = { none: '🎨', cefrLevel: '📊', wordType: '🏷️' };
  fab.textContent = icons[mode] || '🎨';

  fab.addEventListener('mousedown', () => {
    fab.style.transform = 'scale(0.9)';
  });
  fab.addEventListener('mouseup', () => {
    fab.style.transform = 'scale(1)';
    window.in4upChannel.postMessage(JSON.stringify({ type: 'fabTap' }));
  });

  document.body.appendChild(fab);
})();
''';
  }
}
