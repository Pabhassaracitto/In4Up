"""Fail if the anatomy preview drifts from the four production UV calibrations.

No third-party packages needed. These are structural checks, not visual QA.
"""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
source = (ROOT / 'lib/features/mascot/mascot_skin_preference.dart').read_text()
preview = (ROOT / 'brand/chatbot-concepts/live-preview/index.html').read_text()
FIELDS = {
    'mLx': 'mouthLeftX', 'mRx': 'mouthRightX', 'mCy': 'mouthCenterY',
    'lift': 'mouthCornerLiftY', 'eyeLx': 'eyeLeftCx', 'eyeCy': 'eyeCenterY',
    'eyeW': 'eyeWidthRatio', 'eyeH': 'eyeHeightRatio', 'chinY': 'chinBottomY',
    'lockY': 'jawBottomLockY', 'jawRx': 'jawCheekRx',
}
SKINS = {'s01': 'originLotusBoy', 's03': 'saraBodhiGirl',
         's06': 'mittaBodhiBoy', 'm09': 'in4upSignature',
         'm11': 'aquaSpirit', 'm14': 'songbird',
         'm15': 'tutorMinhAnh', 'm16': 'tutorBaoNam',
         'm17': 'tutorMinhTriet', 'm18': 'tutorLinhDan',
         'm19': 'tutorNhaUyen', 'm20': 'tutorKhoiNguyen',
         'm21': 'tutorTuTam', 'm22': 'tutorNhanBan',
         'm23': 'tutorBaoChau', 'm24': 'tutorHienTriet',
         'legacy-origin': 'legacyLotusJade', 'legacy-water': 'legacyLotusWater',
         'preview-fish-head': 'fishHead'}
for key, skin in SKINS.items():
    row = re.search(r"\{ id:'" + key + r"'.*?\}", preview).group()
    for field, getter in FIELDS.items():
        block = re.search(r'double get ' + getter + r' => switch \(this\) \{(.*?)\};', source, re.S).group(1)
        actual = float(re.search(r'\b' + field + r':([\d.]+)', row).group(1))
        expected = float(re.search(r'MascotSkin\.' + skin + r' => ([\d.]+)', block).group(1))
        assert actual == expected, f'{skin}.{field}: preview={actual}, runtime={expected}'
for removed in ['s02', 's04', 's05']:
    assert f"id:'{removed}'" not in preview, f'removed skin returned: {removed}'
assert 'strokeCatmullClosed' not in preview, 'unbounded tongue spline returned'
assert 'strokeRoundedTongue(ctx, tonguePts, 5, W * .006)' in preview
for folder in ['live-preview', 'live-selected']:
    html = (ROOT / 'brand/chatbot-concepts' / folder / 'index.html').read_text()
    assert 'BẢN CŨ' in html and 'BẢN MỚI' in html
print('PASS: preview UVs match runtime for 19 portraits; structural checks only, no visual QA.')
