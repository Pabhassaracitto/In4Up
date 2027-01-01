// test/epub_reader/epub_parser_test.dart
//
// READER-EPUB-001 — Mở gói, đọc chương, chặn gói xấu, nhớ vị trí, chép tệp và
// nhận tệp từ ngoài. Mọi sách trong bộ test đều do `epub_fixture.dart` dựng ra.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/files/incoming_file_classifier.dart';
import 'package:in4up/core/files/incoming_file_router.dart';
import 'package:in4up/features/epub_reader/epub_models.dart';
import 'package:in4up/features/epub_reader/services/epub_archive.dart';
import 'package:in4up/features/epub_reader/services/epub_library_copy.dart';
import 'package:in4up/features/epub_reader/services/epub_loader.dart';
import 'package:in4up/features/epub_reader/services/epub_markup.dart';
import 'package:in4up/features/epub_reader/services/epub_position_store.dart';
import 'package:in4up/models/text_device_entry.dart';
import 'package:in4up/screens/read_mode/services/unified_read_import_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'epub_fixture.dart';

Matcher _failsWith(EpubIssue issue) => throwsA(
      isA<EpubException>().having((e) => e.issue, 'issue', issue),
    );

void main() {
  late Directory dir;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    dir = await Directory.systemTemp.createTemp('epub_parser_');
  });

  tearDown(() async {
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  EpubBook openItems(List<ZipItem> items, {String name = 'sach.epub'}) =>
      openEpubSync(writeEpub(dir, name, items).path);

  EpubChapterContent chapterOf(String body) =>
      loadEpubChapterSync(openItems(singleChapterItems(body)), 0);

  List<String> textsOf(EpubChapterContent content) => <String>[
        for (final block in content.blocks)
          if (block is EpubTextBlock) block.plainText,
      ];

  group('Đọc sách', () {
    test('lấy đúng tên, tác giả, thứ tự chương và mục lục lồng nhau', () {
      final book = openItems(sampleBookItems());

      expect(book.title, kSampleTitle);
      expect(book.author, kSampleAuthor);
      expect(book.chapters.map((c) => c.path), <String>[
        'OEBPS/Text/chuong 1.xhtml',
        'OEBPS/Text/chuong2.xhtml',
        'OEBPS/Text/chuong3.xhtml',
      ]);
      expect(book.chapters[1].title, 'Chương hai: Đường dài');
      expect(
        book.toc.map((e) => (e.title, e.chapterIndex, e.depth, e.fragment)),
        <(String, int, int, String?)>[
          ('Chương một: Khởi đầu', 0, 0, null),
          ('Chương hai: Đường dài', 1, 0, null),
          ('Đoạn bốn mươi', 1, 1, 'doan-40'),
          ('Chương ba: Kết', 2, 0, null),
        ],
      );
    });

    test('giữ tiếng Việt, kiểu chữ và ảnh; bỏ mã chạy và nguồn mạng', () {
      final book = openItems(sampleBookItems());
      final content = loadEpubChapterSync(book, 0);

      expect(textsOf(content), <String>[
        'Khởi đầu',
        'Người đọc mở trang sách, chậm rãi và thảnh thơi.',
        'Xem đoạn bốn mươi hoặc trang ngoài.',
      ]);
      final heading = content.blocks.first as EpubTextBlock;
      expect(heading.kind, EpubTextKind.heading);
      expect(heading.level, 1);

      final paragraph = content.blocks[1] as EpubTextBlock;
      expect(
        paragraph.runs.where((r) => r.bold).map((r) => r.text),
        <String>['chậm rãi'],
      );
      expect(
        paragraph.runs.where((r) => r.italic).map((r) => r.text),
        <String>['thảnh thơi'],
      );

      final images = content.blocks.whereType<EpubImageBlock>().toList();
      expect(images, hasLength(2));
      expect(images[0].path, 'OEBPS/Images/hinh.png');
      expect(images[0].alt, 'Hình minh hoạ');
      expect(images[1].path, isNull, reason: 'Ảnh mạng không được tải');

      final links = (content.blocks.last as EpubTextBlock)
          .runs
          .where((r) => r.link != null)
          .toList();
      expect(links, hasLength(1), reason: 'Liên kết mạng chỉ là chữ thường');
      expect(links.single.link!.path, 'OEBPS/Text/chuong2.xhtml');
      expect(links.single.link!.fragment, 'doan-40');
    });

    test('neo trong chương trỏ đúng đoạn', () {
      final content = loadEpubChapterSync(openItems(sampleBookItems()), 1);
      final block = content.blocks[content.anchors['doan-40']!];
      expect((block as EpubTextBlock).plainText, startsWith('Đoạn số 40 '));
    });

    test('EPUB 2 dùng mục lục NCX; tiêu đề thiếu thì để trống', () {
      final book = openItems(
        singleChapterItems(
          '<p>Nội dung</p>',
          extra: <ZipItem>[
            ZipItem.text('OEBPS/toc.ncx', '''
<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><head><meta name="d" content="1"/></head>
<navMap><navPoint id="a"><navLabel><text>Mở đầu</text></navLabel><content src="c1.xhtml"/>
<navPoint id="b"><navLabel><text>Phần nhỏ</text></navLabel><content src="c1.xhtml#x"/></navPoint>
</navPoint></navMap></ncx>'''),
          ],
        ),
      );
      expect(book.title, isNull);
      expect(
        book.toc.map((e) => (e.title, e.depth, e.fragment)),
        <(String, int, String?)>[('Mở đầu', 0, null), ('Phần nhỏ', 1, 'x')],
      );
    });

    test('mục lục hỏng không chặn việc đọc', () {
      final book = openItems(
        singleChapterItems(
          '<p>Vẫn đọc được</p>',
          extra: <ZipItem>[
            ZipItem('OEBPS/toc.ncx', utf8.encode('x'), declaredSize: 99),
          ],
        ),
      );
      expect(book.toc, isEmpty);
      expect(textsOf(loadEpubChapterSync(book, 0)), <String>['Vẫn đọc được']);
    });

    test('danh sách, trích dẫn, thơ và chữ định dạng sẵn', () {
      final content = chapterOf('''
<ol start="3"><li>Ba</li><li>Bốn</li></ol>
<ul><li>Gạch<ul><li>Lồng</li></ul></li></ul>
<blockquote><p>Lời xưa</p></blockquote>
<p>Dòng trên<br/>Dòng dưới</p>
<pre>a
  b</pre>
<hr/>''');
      final texts = content.blocks.whereType<EpubTextBlock>().toList();
      expect(
        texts.map((b) => (b.marker, b.plainText)),
        <(String?, String)>[
          ('3.', 'Ba'),
          ('4.', 'Bốn'),
          ('•', 'Gạch'),
          ('•', 'Lồng'),
          (null, 'Lời xưa'),
          (null, 'Dòng trên\nDòng dưới'),
          (null, 'a\n  b'),
        ],
      );
      expect(texts[4].kind, EpubTextKind.quote);
      expect(texts[6].kind, EpubTextKind.preformatted);
      expect(content.blocks.last, isA<EpubRuleBlock>());
    });

    test('thẻ tự đóng của XHTML không nuốt phần còn lại của chương', () {
      expect(
        textsOf(chapterOf('<p>Trước</p><script src="a.js"/><p>Sau</p>')),
        <String>['Trước', 'Sau'],
      );
    });

    test('thực thể tự khai trong DOCTYPE bị bỏ, không nở ra', () {
      final content = buildEpubChapter(
        source: '<!DOCTYPE html [<!ENTITY a "PHÌNH"><!ENTITY b "&a;&a;">]>'
            '<html><body><p>Chữ &b; thật</p></body></html>',
        chapterPath: 'c.xhtml',
        hasEntry: (_) => false,
      );
      expect(textsOf(content).single, isNot(contains('PHÌNH')));
      expect(textsOf(content).single, contains('thật'));
    });

    test('đoạn rất dài được cắt khối mà không mất chữ', () {
      final long = List<String>.generate(2500, (i) => 'từ$i').join(' ');
      final content = chapterOf('<p>$long</p>');
      expect(content.blocks.length, greaterThan(1));
      expect(textsOf(content).join(' '), long);
    });

    test('đọc được chương UTF-16 có BOM', () {
      const text = '<html><body><p>Tiếng Việt</p></body></html>';
      final bytes = Uint8List.fromList(<int>[
        0xFF,
        0xFE,
        for (final unit in text.codeUnits) ...<int>[unit & 0xFF, unit >> 8],
      ]);
      expect(decodeEpubText(bytes), text);
    });

    test('isolate nền trả về cùng kết quả', () async {
      final path = writeEpub(dir, 'nen.epub', sampleBookItems()).path;
      const loader = EpubLoader();
      final book = await loader.open(path);
      final chapter = await loader.loadChapter(book, 2);
      expect(textsOf(chapter), <String>['Kết', 'Hết sách mẫu.']);
      expect(
        await loader.loadImage(book, 'OEBPS/Images/hinh.png'),
        kSamplePng,
      );
      await expectLater(
        loader.open('${dir.path}/khong-co.epub'),
        _failsWith(EpubIssue.missing),
      );
    });

    test('sách lớn: chỉ đọc phần cần, không nạp cả tệp', () {
      final heavy = Uint8List(40 * 1024 * 1024);
      final book = openItems(<ZipItem>[
        ...sampleBookItems(),
        ZipItem('OEBPS/Images/nang.bin', heavy, stored: true),
      ]);
      expect(book.fileLength, greaterThan(heavy.length));
      expect(textsOf(loadEpubChapterSync(book, 2)).first, 'Kết');
    });
  });

  group('Từ chối gói xấu', () {
    test('tệp mất, rỗng, không phải EPUB, hỏng hoặc không đọc được', () {
      expect(
        () => openEpubSync('${dir.path}/mat.epub'),
        _failsWith(EpubIssue.missing),
      );
      expect(() => openEpubSync(dir.path), _failsWith(EpubIssue.unreadable));

      File write(String name, List<int> bytes) =>
          File('${dir.path}/$name')..writeAsBytesSync(bytes);

      expect(
        () => openEpubSync(write('rong.epub', <int>[]).path),
        _failsWith(EpubIssue.empty),
      );
      expect(
        () => openEpubSync(write('chu.epub', utf8.encode('xin chào')).path),
        _failsWith(EpubIssue.notEpub),
      );
      final whole = buildZip(sampleBookItems());
      expect(
        () => openEpubSync(
          write('cut.epub', whole.sublist(0, whole.length ~/ 2)).path,
        ),
        _failsWith(EpubIssue.corrupt),
      );
      expect(
        () => openItems(<ZipItem>[
          ZipItem.text('word/document.xml', '<w:document/>'),
        ]),
        _failsWith(EpubIssue.notEpub),
        reason: 'DOCX đổi đuôi thành .epub',
      );
      expect(
        () => openItems(<ZipItem>[mimetypeItem]),
        _failsWith(EpubIssue.corrupt),
      );
    });

    for (final name in <String>[
      '../../thoat.xhtml',
      'OEBPS/../../thoat.xhtml',
      '/etc/passwd',
      r'..\thoat.xhtml',
      r'C:\thoat.xhtml',
    ]) {
      test('đường dẫn thoát thư mục: $name', () {
        expect(
          () => openItems(<ZipItem>[
            ...sampleBookItems(),
            ZipItem.text(name, 'x'),
          ]),
          _failsWith(EpubIssue.unsafePath),
        );
      });
    }

    test('liên kết tượng trưng trong gói', () {
      expect(
        () => openItems(<ZipItem>[
          ...sampleBookItems(),
          ZipItem('OEBPS/lien-ket', utf8.encode('/etc/passwd'), symlink: true),
        ]),
        _failsWith(EpubIssue.unsafePath),
      );
    });

    test('href trỏ ra ngoài gói bị bỏ qua', () {
      expect(resolveEpubHref('OEBPS/a.xhtml', '../../b.xhtml'), isNull);
      expect(resolveEpubHref('OEBPS/a.xhtml', '%2e%2e/%2e%2e/b'), isNull);
      expect(resolveEpubHref('a.xhtml', 'file:///etc/passwd'), isNull);
      expect(resolveEpubHref('a.xhtml', '//may-chu/x'), isNull);
      expect(resolveEpubHref('OEBPS/a.xhtml', '../b.xhtml')!.path, 'b.xhtml');
    });

    test('sách có khoá: báo không hỗ trợ', () {
      expect(
        () => openItems(<ZipItem>[
          ...sampleBookItems(),
          ZipItem('OEBPS/khoa.xhtml', <int>[1], encrypted: true),
        ]),
        _failsWith(EpubIssue.drmProtected),
      );
      expect(
        () => openItems(<ZipItem>[
          ...sampleBookItems(),
          ZipItem.text('META-INF/license.lcpl', '{}'),
        ]),
        _failsWith(EpubIssue.drmProtected),
      );
      ZipItem encryption(String algorithm) =>
          ZipItem.text('META-INF/encryption.xml', '''
<encryption xmlns="urn:oasis:names:tc:opendocument:xmlns:container"
  xmlns:enc="http://www.w3.org/2001/04/xmlenc#">
  <enc:EncryptedData><enc:EncryptionMethod Algorithm="$algorithm"/></enc:EncryptedData>
</encryption>''');
      expect(
        () => openItems(<ZipItem>[
          ...sampleBookItems(),
          encryption('http://www.w3.org/2001/04/xmlenc#aes128-cbc'),
        ]),
        _failsWith(EpubIssue.drmProtected),
      );
      expect(
        openItems(<ZipItem>[
          ...sampleBookItems(),
          encryption('http://www.idpf.org/2008/embedding'),
        ]).chapters,
        hasLength(3),
        reason: 'Che phông chữ không phải khoá nội dung',
      );
    });

    test('tệp và dữ liệu khai báo vượt trần', () {
      final huge = File('${dir.path}/lon.epub');
      final raf = huge.openSync(mode: FileMode.write)
        ..truncateSync(EpubLimits.maxFileBytes + 1);
      raf.closeSync();
      expect(
        () => openEpubSync(huge.path),
        _failsWith(EpubIssue.tooLarge),
      );
      expect(
        () => openItems(<ZipItem>[
          ...sampleBookItems(),
          ZipItem('a.bin', <int>[0],
              declaredSize: EpubLimits.maxDeclaredBytes),
        ]),
        _failsWith(EpubIssue.tooLarge),
      );
    });

    test('bom nén: đếm byte thật, không tin kích thước khai gian', () {
      final bomb = Uint8List(EpubLimits.maxChapterBytes + 1024);
      final book = openItems(<ZipItem>[
        for (final item in singleChapterItems('<p>x</p>'))
          item.name == 'OEBPS/c1.xhtml'
              ? ZipItem(item.name, bomb, declaredSize: 10)
              : item,
      ]);
      expect(
        () => loadEpubChapterSync(book, 0),
        _failsWith(EpubIssue.tooLarge),
      );
    });

    test('lồng thẻ quá sâu', () {
      expect(
        () => chapterOf('${'<div>' * 5000}x${'</div>' * 5000}'),
        _failsWith(EpubIssue.corrupt),
      );
    });

    test('lỗi không mang tên tệp hay nội dung sách', () {
      expect(
        const EpubException(EpubIssue.corrupt).toString(),
        'EpubException(corrupt)',
      );
    });
  });

  group('Vị trí đọc', () {
    const store = EpubPositionStore();
    EpubReadingPosition at(int block) => EpubReadingPosition(
          chapterIndex: 2,
          chapterPath: 'c.xhtml',
          block: block,
          alignment: -0.25,
        );

    test('lưu rồi đọc lại đúng chỗ', () async {
      await store.save('a', at(7));
      final loaded = (await store.load('a'))!;
      expect(loaded.chapterIndex, 2);
      expect(loaded.chapterPath, 'c.xhtml');
      expect(loaded.block, 7);
      expect(loaded.alignment, -0.25);
      expect(await store.load('b'), isNull);
    });

    test('giữ tối đa 200 sách, bỏ sách lâu không đọc nhất', () async {
      for (var i = 0; i < 200; i++) {
        await store.save('s$i', at(i));
      }
      await store.save('s0', at(1));
      await store.save('moi', at(2));
      expect(await store.load('s0'), isNotNull);
      expect(await store.load('s1'), isNull);
      expect(await store.load('moi'), isNotNull);
    });

    test('dữ liệu hỏng thì mở từ đầu, không văng', () async {
      SharedPreferences.setMockInitialValues(
        <String, Object>{'epub_reader.positions.v1': '{hỏng'},
      );
      expect(await store.load('a'), isNull);
    });

    test('dấu vân tay bám nội dung, không bám tên tệp', () {
      final a = openItems(sampleBookItems(), name: 'a.epub');
      final b = openItems(sampleBookItems(), name: 'b.epub');
      final c = openItems(singleChapterItems('<p>khác</p>'), name: 'c.epub');
      expect(b.fingerprint, a.fingerprint);
      expect(c.fingerprint, isNot(a.fingerprint));
    });
  });

  group('Chép vào ứng dụng', () {
    const loader = EpubLoader(inBackground: false);

    Future<String> add(File source, String name) async =>
        copyEpubIntoLibrary(
          book: await loader.open(source.path),
          documentsDir: Directory('${dir.path}/docs'),
          loader: loader,
          preferredName: name,
        );

    test('giữ nguyên tệp gốc, nhập lại không nhân đôi, trùng tên không đè',
        () async {
      final source = writeEpub(dir, 'goc.epub', sampleBookItems());
      final before = source.readAsBytesSync();

      final first = await add(source, 'Sách.epub');
      expect(p.basename(first), 'Sách.epub');
      expect(p.basename(p.dirname(first)), kEpubStorageFolder);
      expect(await add(source, 'Sách.epub'), first);

      final other = writeEpub(
        dir,
        'khac.epub',
        singleChapterItems('<p>cuốn khác</p>'),
      );
      final second = await add(other, 'Sách.epub');
      expect(p.basename(second), 'Sách (2).epub');

      expect(source.readAsBytesSync(), before);
      expect(File(first).readAsBytesSync(), before);
      expect(
        Directory(p.dirname(first)).listSync().map((e) => p.basename(e.path)),
        unorderedEquals(<String>['Sách.epub', 'Sách (2).epub']),
      );
    });

    test(
      'nhập đồng thời hai cuốn khác nội dung cùng tên: giữ cả hai, không '
      'trộn byte, không sót tệp tạm',
      () async {
        final firstSource =
            writeEpub(dir, 'dong-thoi-a.epub', sampleBookItems());
        final secondSource = writeEpub(
          dir,
          'dong-thoi-b.epub',
          singleChapterItems('<p>cuốn thứ hai, nội dung hoàn toàn khác</p>'),
        );
        final firstBytes = firstSource.readAsBytesSync();
        final secondBytes = secondSource.readAsBytesSync();

        final results = await Future.wait(<Future<String>>[
          add(firstSource, 'Đồng thời.epub'),
          add(secondSource, 'Đồng thời.epub'),
        ]);

        expect(
          results.map(p.basename).toSet(),
          <String>{'Đồng thời.epub', 'Đồng thời (2).epub'},
        );
        expect(File(results[0]).readAsBytesSync(), firstBytes);
        expect(File(results[1]).readAsBytesSync(), secondBytes);
        // Mở lại bằng bộ nạp thật: vân tay phải khớp đúng cuốn nguồn.
        expect(
          (await loader.open(results[0])).fingerprint,
          (await loader.open(firstSource.path)).fingerprint,
        );
        expect(
          (await loader.open(results[1])).fingerprint,
          (await loader.open(secondSource.path)).fingerprint,
        );
        final names = Directory(p.dirname(results[0]))
            .listSync()
            .map((e) => p.basename(e.path))
            .toList();
        expect(names, hasLength(2), reason: 'Chỉ hai cuốn sách: $names');
        expect(
          names.where((name) => name.contains('.part-') || name.endsWith('.tmp')),
          isEmpty,
          reason: 'Không sót tệp tạm sau nhập đồng thời: $names',
        );
      },
    );

    test(
      'nhập đồng thời cùng một cuốn cùng tên: dùng chung một bản, không nhân đôi',
      () async {
        final source =
            writeEpub(dir, 'trung-dong-thoi.epub', sampleBookItems());
        final results = await Future.wait(<Future<String>>[
          add(source, 'Trùng đồng thời.epub'),
          add(source, 'Trùng đồng thời.epub'),
        ]);
        expect(results[1], results[0]);
        final files = Directory(p.dirname(results[0])).listSync();
        expect(files, hasLength(1));
        expect(p.basename(files.single.path), 'Trùng đồng thời.epub');
      },
    );

    test(
      'nguồn mất sau khi đã mở sách: báo storageFailed, không sót đích hay tệp tạm',
      () async {
        final source = writeEpub(dir, 'mat-nguon.epub', sampleBookItems());
        final book = await loader.open(source.path);
        await source.delete();
        await expectLater(
          copyEpubIntoLibrary(
            book: book,
            documentsDir: Directory('${dir.path}/docs'),
            loader: loader,
            preferredName: 'Mất nguồn.epub',
          ),
          throwsA(
            isA<EpubException>().having(
              (e) => e.issue,
              'issue',
              EpubIssue.storageFailed,
            ),
          ),
        );
        final folder = Directory('${dir.path}/docs/$kEpubStorageFolder');
        final leftovers = folder.existsSync()
            ? folder.listSync().map((e) => p.basename(e.path)).toList()
            : <String>[];
        expect(
          leftovers,
          isEmpty,
          reason: 'Không sót tệp tạm hay đích dở dang: $leftovers',
        );
      },
    );

    test(
      'đích đang được chốt bởi lượt khác: lượt sau chờ rồi dùng chung bản',
      () async {
        final source =
            writeEpub(dir, 'cho-dich.epub', sampleBookItems());
        final bookA = await loader.open(source.path);
        final bookB = await loader.open(source.path);
        final docsDir = Directory('${dir.path}/docs');
        final holding = Completer<void>();
        final release = Completer<void>();
        final futureA = copyEpubIntoLibrary(
          book: bookA,
          documentsDir: docsDir,
          loader: loader,
          preferredName: 'Chờ chốt.epub',
          onClaimCreatedForTest: (_) async {
            if (!holding.isCompleted) {
              holding.complete();
              await release.future;
            }
          },
        );
        // Ép A dừng đúng giữa create(exclusive) và rename: đích 0 byte.
        await holding.future;
        final folder = Directory('${dir.path}/docs/$kEpubStorageFolder');
        expect(
          await File('${folder.path}/Chờ chốt.epub').length(),
          0,
          reason: 'A đang giữ đích trống, chưa rename',
        );

        var bDone = false;
        final futureB = copyEpubIntoLibrary(
          book: bookB,
          documentsDir: docsDir,
          loader: loader,
          preferredName: 'Chờ chốt.epub',
        ).then((path) {
          bDone = true;
          return path;
        });
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(
          bDone,
          isFalse,
          reason: 'B phải chờ đích đang chốt thay vì vội tạo bản (2)',
        );
        release.complete();
        final results = await Future.wait(<Future<String>>[futureA, futureB]);
        expect(results[1], results[0]);
        expect(File(results[0]).readAsBytesSync(), source.readAsBytesSync());
        expect(
          folder.listSync().map((e) => p.basename(e.path)),
          <String>['Chờ chốt.epub'],
        );
      },
    );

    test(
      'lỗi khi chép dở tệp tạm: dọn file tạm của lượt này, nguồn và sách cũ nguyên vẹn',
      () async {
        final existing = await add(
          writeEpub(
            dir,
            'cu-cu.epub',
            singleChapterItems('<p>cuốn cũ</p>'),
          ),
          'Sách cũ.epub',
        );
        final existingBytes = File(existing).readAsBytesSync();
        final source = writeEpub(dir, 'dang-copy.epub', sampleBookItems());
        final sourceBytes = source.readAsBytesSync();
        final book = await loader.open(source.path);

        await expectLater(
          copyEpubIntoLibrary(
            book: book,
            documentsDir: Directory('${dir.path}/docs'),
            loader: loader,
            preferredName: 'Đang chép.epub',
            partCopierForTest: (src, dest) async {
              final bytes = await src.readAsBytes();
              await dest.writeAsBytes(bytes.sublist(0, bytes.length ~/ 2));
              throw FileSystemException('Mô phỏng đầy ổ', dest.path);
            },
          ),
          throwsA(
            isA<EpubException>().having(
              (e) => e.issue,
              'issue',
              EpubIssue.storageFailed,
            ),
          ),
        );

        expect(source.readAsBytesSync(), sourceBytes);
        expect(File(existing).readAsBytesSync(), existingBytes);
        final folder = Directory('${dir.path}/docs/$kEpubStorageFolder');
        expect(
          folder.listSync().map((e) => p.basename(e.path)),
          <String>['Sách cũ.epub'],
          reason: 'Không sót tệp tạm dở dang hay đích mới',
        );
      },
    );

    test(
      'thua O_EXCL vì lượt khác giữ đích: cùng cuốn — chờ settle rồi dùng chung bản',
      () async {
        final source = writeEpub(dir, 'thua-claim.epub', sampleBookItems());
        final bookA = await loader.open(source.path);
        final bookB = await loader.open(source.path);
        final docsDir = Directory('${dir.path}/docs');
        final bCheckedFree = Completer<void>();
        final releaseB = Completer<void>();
        final aHolding = Completer<void>();
        final releaseA = Completer<void>();

        // B đi trước: qua kiểm tra exists==false rồi dừng, chưa claim.
        var bDone = false;
        final futureB = copyEpubIntoLibrary(
          book: bookB,
          documentsDir: docsDir,
          loader: loader,
          preferredName: 'Thua claim.epub',
          onFreeCandidateForTest: (_) async {
            if (!bCheckedFree.isCompleted) {
              bCheckedFree.complete();
              await releaseB.future;
            }
          },
        ).then((path) {
          bDone = true;
          return path;
        });
        await bCheckedFree.future;

        // A đi sau: thấy tên còn trống, claim thành công rồi dừng trước rename.
        final futureA = copyEpubIntoLibrary(
          book: bookA,
          documentsDir: docsDir,
          loader: loader,
          preferredName: 'Thua claim.epub',
          onClaimCreatedForTest: (_) async {
            if (!aHolding.isCompleted) {
              aHolding.complete();
              await releaseA.future;
            }
          },
        );
        await aHolding.future;

        // Thả B: B ghi tệp tạm rồi thua O_EXCL — phải chờ settle, không sang (2).
        releaseB.complete();
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(bDone, isFalse, reason: 'B thua claim phải chờ đích đang chốt');
        releaseA.complete();

        final results = await Future.wait(<Future<String>>[futureA, futureB]);
        expect(results[1], results[0]);
        expect(File(results[0]).readAsBytesSync(), source.readAsBytesSync());
        final folder = Directory('${dir.path}/docs/$kEpubStorageFolder');
        expect(
          folder.listSync().map((e) => p.basename(e.path)),
          <String>['Thua claim.epub'],
        );
      },
    );

    test(
      'thua O_EXCL vì lượt khác giữ đích: khác cuốn — chờ settle rồi lấy tên (2)',
      () async {
        final sourceA = writeEpub(dir, 'thua-claim-a.epub', sampleBookItems());
        final sourceB = writeEpub(
          dir,
          'thua-claim-b.epub',
          singleChapterItems('<p>cuốn khác hẳn để tranh tên</p>'),
        );
        final bookA = await loader.open(sourceA.path);
        final bookB = await loader.open(sourceB.path);
        final docsDir = Directory('${dir.path}/docs');
        final bCheckedFree = Completer<void>();
        final releaseB = Completer<void>();
        final aHolding = Completer<void>();
        final releaseA = Completer<void>();

        var bDone = false;
        final futureB = copyEpubIntoLibrary(
          book: bookB,
          documentsDir: docsDir,
          loader: loader,
          preferredName: 'Tranh tên.epub',
          onFreeCandidateForTest: (_) async {
            if (!bCheckedFree.isCompleted) {
              bCheckedFree.complete();
              await releaseB.future;
            }
          },
        ).then((path) {
          bDone = true;
          return path;
        });
        await bCheckedFree.future;

        final futureA = copyEpubIntoLibrary(
          book: bookA,
          documentsDir: docsDir,
          loader: loader,
          preferredName: 'Tranh tên.epub',
          onClaimCreatedForTest: (_) async {
            if (!aHolding.isCompleted) {
              aHolding.complete();
              await releaseA.future;
            }
          },
        );
        await aHolding.future;

        releaseB.complete();
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(bDone, isFalse, reason: 'B thua claim phải chờ đích đang chốt');
        releaseA.complete();

        final results = await Future.wait(<Future<String>>[futureA, futureB]);
        expect(
          results.map(p.basename).toSet(),
          <String>{'Tranh tên.epub', 'Tranh tên (2).epub'},
        );
        expect(File(results[0]).readAsBytesSync(), sourceA.readAsBytesSync());
        expect(File(results[1]).readAsBytesSync(), sourceB.readAsBytesSync());
        final folder = Directory('${dir.path}/docs/$kEpubStorageFolder');
        expect(folder.listSync(), hasLength(2), reason: 'Không sót tệp tạm');
      },
    );

    test('tên tệp luôn an toàn và có đuôi .epub', () {
      expect(epubLibraryFileName('tai-ve'), 'tai-ve.epub');
      final escaped = epubLibraryFileName('../../a/b.EPUB');
      expect(escaped, isNot(contains('/')));
      expect(escaped, endsWith('.epub'));
      expect(
        utf8.encode(epubLibraryFileName('${'ệ' * 300}.epub')).length,
        lessThanOrEqualTo(255),
      );
    });
  });

  group('Nhận tệp', () {
    test('nhận EPUB theo đuôi, MIME và chữ ký; DOCX và ZIP giữ đường cũ', () {
      IncomingFileCategory of({
        String? name,
        String? mime,
        List<int>? header,
      }) =>
          IncomingFileClassifier.classify(
            displayName: name,
            mimeType: mime,
            headerBytes: header,
          ).category;
      final epub = buildZip(sampleBookItems());
      final docx = buildZip(<ZipItem>[ZipItem.text('word/document.xml', 'x')]);

      expect(of(name: 'a.EPUB'), IncomingFileCategory.epub);
      expect(
        of(name: 'a', mime: 'application/epub+zip'),
        IncomingFileCategory.epub,
      );
      expect(
        of(name: 'a', mime: 'application/zip', header: epub),
        IncomingFileCategory.epub,
      );
      expect(of(name: 'a', header: docx), IncomingFileCategory.textDocument);
      expect(of(name: 'a.docx'), IncomingFileCategory.textDocument);
      expect(of(name: 'a.pdf'), IncomingFileCategory.pdf);
      expect(of(name: 'a.txt'), IncomingFileCategory.textDocument);
      expect(of(name: 'a.zip'), IncomingFileCategory.webBundle);
      expect(
        const IncomingFileClassification(category: IncomingFileCategory.epub)
            .appStorageSubfolder,
        kEpubStorageFolder,
      );
    });

    test('nút chọn tệp và quét thư mục nhận .epub', () {
      expect(kUnifiedReadExtensions, contains('epub'));
      final file = writeEpub(dir, 'khong_duoi', sampleBookItems());
      expect(UnifiedReadImportService.isEpubFile(file.path), isTrue);
      final docx = writeEpub(dir, 'x', <ZipItem>[
        ZipItem.text('word/document.xml', 'x'),
      ]);
      expect(UnifiedReadImportService.isEpubFile(docx.path), isFalse);
      expect(
        UnifiedReadImportService.isEpubFile('${dir.path}/khong-co'),
        isFalse,
      );
      final entry = TextDeviceEntry.fromMap(const <String, dynamic>{
        'uri': 'content://x',
        'name': 'a.epub',
        'ext': 'EPUB',
      });
      expect(entry.isEpub, isTrue);
      expect(entry.isPdf, isFalse);
    });

    test('native khai nhận EPUB trên Android và iOS', () {
      String read(String path) => File(path).readAsStringSync();
      expect(
        'android:mimeType="application/epub+zip"'
            .allMatches(read('android/app/src/main/AndroidManifest.xml')),
        hasLength(2),
        reason: 'Cả VIEW lẫn SEND',
      );
      const kotlin = 'android/app/src/main/kotlin/com/in4up';
      expect(read('$kotlin/MainActivity.kt'), contains('"pdf", "epub"'));
      expect(
        read('$kotlin/IncomingFileResolver.kt'),
        contains('"application/epub+zip" -> "epub"'),
      );
      expect(
        read('ios/Runner/Info.plist'),
        contains('<string>org.idpf.epub-container</string>'),
      );
      expect(
        read('lib/main.dart'),
        contains('IncomingFileRouter.instance.epubOpener = openIncomingEpub;'),
      );
    });

    test('«Mở bằng» giao tệp gốc cho cổng nhập rồi dọn bản tạm', () async {
      final staging = Directory('${dir.path}/in4up_incoming')..createSync();
      final opened = <(String, String)>[];
      var accept = true;
      final host = _Host();
      final router = IncomingFileRouter(
        appDocumentsDirProvider: () async => dir,
      )..epubOpener = ({
            required String sourcePath,
            required String displayName,
          }) async {
          expect(File(sourcePath).existsSync(), isTrue);
          opened.add((sourcePath, displayName));
          return accept;
        };
      await router.attachHost(host);

      final first = writeEpub(staging, 'tam', sampleBookItems());
      await router.enqueue(
        IncomingFilePayload(
          localPath: first.path,
          displayName: 'attachment',
          mimeType: 'application/epub+zip',
        ),
      );
      expect(opened, <(String, String)>[(first.path, 'attachment.epub')]);
      expect(first.existsSync(), isFalse);
      expect(host.errors, isEmpty);
      expect(Directory('${dir.path}/in4up_epubs').existsSync(), isFalse,
          reason: 'Router không tự chép sách chưa kiểm tra');

      accept = false;
      final second = writeEpub(staging, 'b.epub', sampleBookItems());
      await router.enqueue(
        IncomingFilePayload(localPath: second.path, displayName: 'b.epub'),
      );
      expect(host.errors, <String>['b.epub']);
    });
  });

  test('mã trình đọc không gọi mạng, không WebView, không ghi log', () {
    final sources = Directory('lib/features/epub_reader')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    expect(sources, isNotEmpty);
    for (final file in sources) {
      final code = file
          .readAsLinesSync()
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');
      for (final banned in <String>[
        'package:http/',
        'HttpClient',
        'NetworkImage',
        'Image.network',
        'WebView',
        'launchUrl',
        'debugPrint(',
        'print(',
      ]) {
        expect(code.contains(banned), isFalse, reason: '${file.path}: $banned');
      }
    }
  });
  // READER-EPUB-001 vòng 2: 15 chuỗi UI mới của trình đọc EPUB phải đủ
  // 8 locale trong pack + file generated (khóa hồi quy i18n, kiểu PSRC-222
  // trong incoming_file_open_test). Thiếu locale nào thì người dùng ngôn
  // ngữ đó thấy tiếng Việt nguyên bản ở chỗ đó.
  test('15 chuỗi giao diện EPUB đủ 8 locale trong pack + file generated', () {
    final pack =
        jsonDecode(File('tool/priority_native_pack.json').readAsStringSync())
            as Map<String, dynamic>;
    final generated =
        File('lib/core/language/generated_priority_native_pack.dart')
            .readAsStringSync();
    const locales = <String>[
      'en',
      'hi',
      'zh',
      'zh_TW',
      'si',
      'my',
      'th',
      'ja',
    ];
    const epubUiStrings = <String>[
      'Chương trước',
      'Chương sau',
      'Không còn file EPUB trên máy. Thêm lại từ Thiết bị.',
      'File EPUB rỗng hoặc tải dở. Chọn lại file khác.',
      'Không đọc được file EPUB. Kiểm tra lại quyền truy cập.',
      'Sách EPUB này quá lớn để mở an toàn.',
      'Đây không phải file EPUB hợp lệ. Chọn lại file .epub.',
      'File EPUB bị hỏng. Tải lại sách rồi thử lần nữa.',
      'File EPUB này chứa đường dẫn không an toàn nên đã bị chặn.',
      'Sách này có khoá bản quyền (DRM). In4Up không hỗ trợ mở sách có khoá.',
      'Không tìm thấy chương nào đọc được trong sách này.',
      'Không lưu được sách vào ứng dụng. Kiểm tra dung lượng trống.',
      'Chương này không có nội dung hiển thị được.',
      'Không hiển thị được ảnh này.',
      'Đã chuyển tới liên kết trong sách.',
    ];
    for (final source in epubUiStrings) {
      final entry = pack[source];
      expect(entry, isNotNull, reason: 'Thiếu key trong pack: $source');
      for (final locale in locales) {
        final value = (entry as Map<String, dynamic>)[locale];
        expect(value, isA<String>(), reason: '$source [$locale]');
        expect((value as String).trim(), isNotEmpty,
            reason: '$source [$locale] rỗng');
      }
      expect(generated, contains(source),
          reason: 'Chưa chạy generate_priority_native_pack.py cho: $source');
    }
  });
}

class _Host implements IncomingFileOpenHost {
  final List<String> errors = <String>[];

  @override
  bool get isReady => true;

  @override
  void showOpenError({required String displayName}) => errors.add(displayName);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      fail('EPUB không được đi qua ${invocation.memberName}');
}
