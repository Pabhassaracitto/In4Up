// VOCAB-CONTEXT-LINK-001 — nhãn chrome mới. Locale thiếu bản riêng dùng `en`
// (Luật Vàng #5), không rơi về tiếng Việt.

const Map<String, Map<String, String>> vocabContextLinkUiLabels = {
  'Từ liên quan': {
    'en': 'Related words',
    'zh': '相关词',
    'zh_TW': '相關詞',
    'ja': '関連する語',
    'th': 'คำที่เกี่ยวข้อง',
    'hi': 'संबंधित शब्द',
  },
  'Không tự lưu. Chọn từ muốn giữ cùng câu này. Không bịa nghĩa. Từ đã có chỉ gắn ngữ cảnh, không ghi đè nghĩa hay lịch sử ôn.': {
    'en':
        'Nothing is saved until you choose. Pick words to keep with this sentence. Meanings are not invented. Existing words only gain this context — old meanings and review history stay.',
    'zh':
        '选定前不会自动保存。请选择要与此句一起保留的词。不会编造释义。已有的词只附加此语境，不覆盖旧释义或复习记录。',
    'zh_TW':
        '選定前不會自動儲存。請選擇要與此句一起保留的詞。不會編造釋義。已有的詞只附加此語境，不覆蓋舊釋義或複習紀錄。',
    'ja':
        '選ぶまで自動保存しません。この文と一緒に残す語を選んでください。意味は作りません。既存の語にはこの文脈だけを足し、意味と復習履歴は上書きしません。',
    'th':
        'จะไม่บันทึกอัตโนมัติจนกว่าคุณจะเลือก เลือกคำที่จะเก็บคู่กับประโยคนี้ ไม่แต่งความหมาย คำที่มีอยู่แล้วได้เฉพาะบริบทนี้ ความหมายและประวัติทบทวนเดิมไม่ถูกเขียนทับ',
    'hi':
        'चुनने से पहले कुछ अपने आप सहेजा नहीं जाता। इस वाक्य के साथ रखने वाले शब्द चुनें। अर्थ नहीं गढ़े जाते। पहले से मौजूद शब्द को केवल यह संदर्भ मिलता है — पुराना अर्थ और दोहराव इतिहास नहीं मिटता।',
  },
  'Đã lưu sẵn': {
    'en': 'Already saved',
    'zh': '已保存',
    'zh_TW': '已儲存',
    'ja': '保存済み',
    'th': 'บันทึกแล้ว',
    'hi': 'पहले से सहेजा गया',
  },
  'Gợi ý từ': {
    'en': 'Suggested word',
    'zh': '建议的词',
    'zh_TW': '建議的詞',
    'ja': '候補の語',
    'th': 'คำที่แนะนำ',
    'hi': 'सुझाया शब्द',
  },
  'Gợi ý cụm': {
    'en': 'Suggested phrase',
    'zh': '建议的短语',
    'zh_TW': '建議的片語',
    'ja': '候補の句',
    'th': 'วลีที่แนะนำ',
    'hi': 'सुझाया वाक्यांश',
  },
  'Chọn từ liên quan': {
    'en': 'Select related word',
    'zh': '选择相关词',
    'zh_TW': '選擇相關詞',
    'ja': '関連する語を選択',
    'th': 'เลือกคำที่เกี่ยวข้อง',
    'hi': 'संबंधित शब्द चुनें',
  },
  'Bỏ chọn từ liên quan': {
    'en': 'Deselect related word',
    'zh': '取消选择相关词',
    'zh_TW': '取消選擇相關詞',
    'ja': '関連する語の選択を解除',
    'th': 'เลิกเลือกคำที่เกี่ยวข้อง',
    'hi': 'संबंधित शब्द हटाएँ',
  },
  'Chỉ hiện 40 gợi ý đầu. Phần còn lại không được tự lưu.': {
    'en': 'Only the first 40 suggestions are shown. The rest are not saved automatically.',
    'zh': '只显示前 40 条建议。其余不会自动保存。',
    'zh_TW': '只顯示前 40 條建議。其餘不會自動儲存。',
    'ja': '候補は先頭40件だけ表示します。残りは自動保存しません。',
    'th': 'แสดงเพียง 40 รายการแรก ที่เหลือจะไม่ถูกบันทึกอัตโนมัติ',
    'hi': 'केवल पहले 40 सुझाव दिखते हैं। बाकी अपने आप सहेजे नहीं जाते।',
  },
  'Không còn file PDF trên máy. Câu đã lưu vẫn được giữ.': {
    'en': 'The PDF file is no longer on this device. The saved sentence is kept.',
    'zh': '这台设备上已没有该 PDF。已保存的句子仍保留。',
    'zh_TW': '這台裝置上已沒有該 PDF。已儲存的句子仍保留。',
    'ja': 'この端末に PDF ファイルはもうありません。保存した文は残ります。',
    'th': 'ไม่มีไฟล์ PDF บนเครื่องนี้แล้ว ประโยคที่บันทึกไว้ยังคงอยู่',
    'hi': 'इस डिवाइस पर PDF फ़ाइल अब नहीं है। सहेजा वाक्य रखा गया है।',
  },
  'Không còn tệp nguồn trên thiết bị này. Câu đã lưu vẫn được giữ.': {
    'en': 'The source file is no longer on this device. The saved sentence is kept.',
    'zh': '这台设备上已没有源文件。已保存的句子仍保留。',
    'zh_TW': '這台裝置上已沒有來源檔案。已儲存的句子仍保留。',
    'ja': 'この端末に元ファイルはもうありません。保存した文は残ります。',
    'th': 'ไม่มีไฟล์ต้นทางบนเครื่องนี้แล้ว ประโยคที่บันทึกไว้ยังคงอยู่',
    'hi': 'इस डिवाइस पर स्रोत फ़ाइल अब नहीं है। सहेजा वाक्य रखा गया है।',
  },
  'Không mở được nguồn này trên thiết bị. Câu đã lưu vẫn được giữ.': {
    'en': 'This source cannot be opened on this device. The saved sentence is kept.',
    'zh': '无法在此设备上打开该来源。已保存的句子仍保留。',
    'zh_TW': '無法在此裝置上開啟該來源。已儲存的句子仍保留。',
    'ja': 'この端末ではその出典を開けません。保存した文は残ります。',
    'th': 'เปิดแหล่งนี้บนอุปกรณ์นี้ไม่ได้ ประโยคที่บันทึกไว้ยังคงอยู่',
    'hi': 'इस डिवाइस पर यह स्रोत नहीं खुलता। सहेजा वाक्य रखा गया है।',
  },
  'Từ đã có vẫn chọn được — chỉ gắn câu này, không ghi đè nghĩa hay lịch sử ôn.': {
    'en': 'Existing words can still be selected — this sentence is attached only. Meanings and review history are not overwritten.',
    'zh': '已有的词仍可选 — 只附加此句，不覆盖释义或复习记录。',
    'zh_TW': '已有的詞仍可選 — 只附加此句，不覆蓋釋義或複習紀錄。',
    'ja': '既存の語も選べます。この文を付けるだけで、意味と復習履歴は上書きしません。',
    'th': 'คำที่มีอยู่แล้วเลือกได้ — แนบแค่ประโยคนี้ ไม่เขียนทับความหมายหรือประวัติทบทวน',
    'hi': 'मौजूदा शब्द फिर भी चुने जा सकते हैं — केवल यह वाक्य जुड़ता है। अर्थ और दोहराव इतिहास नहीं मिटते।',
  },
};
