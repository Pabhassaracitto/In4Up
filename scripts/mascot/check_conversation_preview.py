"""Lightweight structural smoke checks; these do not replace browser or visual QA."""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[2]
preview = root / 'brand/chatbot-concepts/live-preview'
html = (preview / 'conversation.html').read_text()
js = (preview / 'conversation.js').read_text()
server = (preview / 'server.py').read_text()
mesh = (root / 'lib/features/mascot/lipsync/widgets/sara_portrait_mesh.dart').read_text()
anatomy = (preview / 'index.html').read_text()
for token in ('Mô phỏng điện thoại', 'Chưa kết nối AI hoặc mic', 'Đầu & ngực',
              'Chính diện · chỉ đầu', 'Có đuôi', 'aria-controls="chat-panel character-panel"'):
    assert token in html, token
for asset in re.findall(r"\{id:'([^']+)'", js):
    assert f"'/assets/{asset}.webp'" in server, asset
assert "id:'sunny'" not in js and "id:'pink'" not in js
for asset in ('lotus-origin.webp', 'lotus-water.webp'):
    assert (preview / 'legacy' / asset).is_file(), asset
assert "'/assets/in4up-before.webp'" in server
assert "classList.toggle('chat-collapsed', onlyCharacter)" in js
assert "classList.toggle('chat-only', onlyChat)" in js
assert "stage.hidden = onlyChat" in js and "panel.hidden = onlyCharacter" in js
assert "return 'preview-fish-head'" in js
assert 'data-kind="human"' in html
assert 'transform:scale(1.35)' in html and 'transform:scale(1.16)' in html
assert 'Pre-live web mô phỏng' in html
assert '.phone .layout{flex:1;min-height:0;border:0;border-radius:0;grid-template-columns:minmax(0,1fr) minmax(0,1fr);width:100%;direction:ltr}' in html
assert '.phone .layout.chat-collapsed,.phone .layout.chat-only{grid-template-columns:minmax(0,1fr)}' in html
assert all(f'id="{key}"' in html for key in ('chat-only', 'split-view', 'character-only', 'chat-panel', 'character-panel'))
for key in ('open', 'try-speech', 'chat-only', 'split-view', 'character-only'):
    button = re.search(r'<button id="' + key + r'".*?</button>', html).group()
    assert '<svg ' in button and 'aria-hidden="true"' in button and 'class="action-label"' in button, key
assert 'kMascotFaceToFaceBeta ? 0.065 : 0.092' in mesh
assert 'kMascotFaceToFaceBeta ? 0.14 : 0.24' in mesh
assert '(isTutor ? 0.075 : 0.065) * rig.lipSpread' in anatomy
assert '- 0.14 * spreadScale' in anatomy
# Embedded canvas must be a direct child of body: .panel has backdrop-filter,
# which otherwise becomes the containing block for position:fixed and clips it.
assert "if (document.body.classList.contains('embedded')) document.body.appendChild(mirrorCanvas);" in anatomy
assert 'body.embedded #mirrorCanvas' in anatomy
assert 'position:fixed!important' in anatomy
assert 'id="actor-surface"' in html
assert 'actorContext.drawImage(source' in js
assert "visible:!$('#character-panel').hidden" in js
assert "&& !embeddedVisible" in anatomy
assert "matchMedia('(prefers-reduced-motion: reduce)').matches) blink = 0.0" in anatomy
print('PASS: preview assets/routes and softened /iː/ coefficients present; no visual QA implied.')
