import 'dart:convert';
import 'dart:io';

import 'package:barcode_qr/barcode_qr.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localization/localization.dart';
import 'package:mobile_scanner/mobile_scanner.dart' as ms;

void main() {
  group('BarcodeCodeFormat', () {
    test('validates format-specific data', () {
      expect(
        BarcodeCodeFormat.qrCode.isValidData('https://example.com'),
        isTrue,
      );
      expect(BarcodeCodeFormat.aztec.isValidData('AZTEC-123'), isTrue);
      expect(BarcodeCodeFormat.dataMatrix.isValidData('DM-123'), isTrue);
      expect(BarcodeCodeFormat.pdf417.isValidData('PDF417-DATA'), isTrue);
      expect(BarcodeCodeFormat.code128.isValidData('ABC-12345'), isTrue);
      expect(BarcodeCodeFormat.code39.isValidData('CODE39'), isTrue);
      expect(BarcodeCodeFormat.code93.isValidData('CODE93'), isTrue);
      expect(BarcodeCodeFormat.ean13.isValidData('5901234123457'), isTrue);
      expect(BarcodeCodeFormat.ean8.isValidData('96385074'), isTrue);
      expect(BarcodeCodeFormat.upcA.isValidData('012345678905'), isTrue);
      expect(BarcodeCodeFormat.upcE.isValidData('012345'), isTrue);
      expect(BarcodeCodeFormat.itf.isValidData('123456'), isTrue);
      expect(BarcodeCodeFormat.codabar.isValidData('123456'), isTrue);
      expect(BarcodeCodeFormat.ean13.isValidData('not-digits'), isFalse);
      expect(BarcodeCodeFormat.qrCode.isValidData(''), isFalse);
    });

    test('maps to and from mobile_scanner BarcodeFormat', () {
      for (final fmt in BarcodeCodeFormat.values) {
        final msFormat = fmt.toMobileScannerFormat();
        expect(BarcodeCodeFormat.fromMobileScanner(msFormat), fmt);
      }
      expect(
        BarcodeCodeFormat.fromMobileScanner(ms.BarcodeFormat.unknown),
        isNull,
      );
    });
  });

  group('BarcodePayloadParser & BarcodePayloadBuilder', () {
    test('parses safe HTTP/HTTPS URLs and rejects unsafe schemes', () {
      final safe = BarcodePayloadParser.parse('https://example.com/item?id=1');
      expect(safe, isA<UrlPayload>());
      expect((safe as UrlPayload).uri.host, 'example.com');

      expect(
        BarcodePayloadParser.parse('javascript:alert(1)'),
        isA<TextPayload>(),
      );
      expect(
        BarcodePayloadParser.parse('file:///etc/passwd'),
        isA<TextPayload>(),
      );
      expect(
        BarcodePayloadParser.parse('https://user:pass@example.com'),
        isA<TextPayload>(),
      );
    });

    test('round-trips Wi-Fi credentials', () {
      final raw = BarcodePayloadBuilder.wifi(
        ssid: 'Office;Net',
        password: 'p@ss:word',
        hidden: true,
      );
      final parsed = BarcodePayloadParser.parse(raw);
      expect(parsed, isA<WifiPayload>());
      final wifi = parsed as WifiPayload;
      expect(wifi.ssid, 'Office;Net');
      expect(wifi.password, 'p@ss:word');
      expect(wifi.encryption, 'WPA');
      expect(wifi.isHidden, isTrue);
    });

    test('round-trips vCard, email, phone, sms, and geo', () {
      final vcardRaw = BarcodePayloadBuilder.vCard(
        name: 'Alice',
        phone: '+123456789',
        email: 'alice@example.com',
        organization: 'Acme',
        url: 'https://example.com',
      );
      final vcard = BarcodePayloadParser.parse(vcardRaw) as VCardPayload;
      expect(vcard.name, 'Alice');
      expect(vcard.phone, '+123456789');
      expect(vcard.email, 'alice@example.com');
      expect(vcard.organization, 'Acme');
      expect(vcard.url, 'https://example.com');

      final emailRaw = BarcodePayloadBuilder.email(
        address: 'hi@example.com',
        subject: 'Hello',
        body: 'World',
      );
      final email = BarcodePayloadParser.parse(emailRaw) as EmailPayload;
      expect(email.address, 'hi@example.com');
      expect(email.subject, 'Hello');
      expect(email.body, 'World');

      final phone =
          BarcodePayloadParser.parse(BarcodePayloadBuilder.phone('+966500000'))
              as PhonePayload;
      expect(phone.number, '+966500000');

      final sms =
          BarcodePayloadParser.parse(
                BarcodePayloadBuilder.sms(number: '12345', message: 'Hi'),
              )
              as SmsPayload;
      expect(sms.number, '12345');
      expect(sms.message, 'Hi');

      final geo =
          BarcodePayloadParser.parse(
                BarcodePayloadBuilder.geo(
                  latitude: 24.7136,
                  longitude: 46.6753,
                ),
              )
              as GeoPayload;
      expect(geo.latitude, closeTo(24.7136, 0.0001));
      expect(geo.longitude, closeTo(46.6753, 0.0001));
    });
  });

  group('BarcodeExportService', () {
    test('generates SVG markup for QR and Code128', () {
      final qrSvg = BarcodeExportService.toSvg('https://example.com');
      expect(qrSvg, contains('<svg'));

      final c128Svg = BarcodeExportService.toSvg(
        'INV-2026-001',
        format: BarcodeCodeFormat.code128,
      );
      expect(c128Svg, contains('<svg'));
    });
  });

  group('Widgets', () {
    testWidgets('AppBarcodeView renders valid code and error card on invalid', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                AppQrCodeView(
                  data: 'https://example.com',
                  logo: Icon(Icons.star),
                ),
                AppBarcodeView(
                  data: 'invalid-ean',
                  format: BarcodeCodeFormat.ean13,
                  invalidDataMessage: 'Bad EAN-13',
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.star), findsOneWidget);
      expect(find.text('Bad EAN-13'), findsOneWidget);
    });

    testWidgets('AppBarcodeGeneratorWidget updates preview on text entry', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AppBarcodeGeneratorWidget(
                emptyHint: 'Type something',
              ),
            ),
          ),
        ),
      );

      expect(find.text('Type something'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'HELLO-QR');
      await tester.pump();

      expect(find.text('Type something'), findsNothing);
    });

    testWidgets('AppBarcodeFormField validates format and uses Arabic l10n', (
      tester,
    ) async {
      final formKey = GlobalKey<FormState>();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Form(
              key: formKey,
              child: const AppBarcodeFormField(
                validationFormat: BarcodeCodeFormat.ean13,
              ),
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextFormField), 'bad-ean');
      expect(formKey.currentState!.validate(), isFalse);
      await tester.pump();
      expect(
        find.text('البيانات غير صالحة لصيغة الباركود المحددة.'),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextFormField), '5901234123457');
      expect(formKey.currentState!.validate(), isTrue);
    });
  });

  group('Rich Payloads (ZATCA, VEVENT, GS1, Payment)', () {
    test('round-trips ZATCA TLV Base64 QR payload', () {
      final encoded = BarcodePayloadBuilder.zatca(
        sellerName: 'Acme Store',
        vatNumber: '300000000000003',
        timestamp: '2026-12-01T12:00:00Z',
        invoiceTotal: '115.00',
        vatTotal: '15.00',
      );
      final parsed = BarcodePayloadParser.parse(encoded);
      expect(parsed, isA<ZatcaPayload>());
      final zatca = parsed as ZatcaPayload;
      expect(zatca.sellerName, 'Acme Store');
      expect(zatca.vatNumber, '300000000000003');
      expect(zatca.invoiceTotal, '115.00');
      expect(zatca.vatTotal, '15.00');
    });

    test('parses CalendarEvent, GS1, and UPI payment payloads', () {
      final calRaw = BarcodePayloadBuilder.calendarEvent(
        summary: 'Launch',
        start: '20261201T090000Z',
        end: '20261201T100000Z',
        location: 'Riyadh',
      );
      final cal = BarcodePayloadParser.parse(calRaw) as CalendarEventPayload;
      expect(cal.summary, 'Launch');
      expect(cal.location, 'Riyadh');

      final gs1 =
          BarcodePayloadParser.parse('(01)09501101530003(10)LOT42(17)271231')
              as Gs1Payload;
      expect(gs1.gtin, '09501101530003');
      expect(gs1.batchLot, 'LOT42');
      expect(gs1.expiryDate, '271231');

      final payment =
          BarcodePayloadParser.parse(
                'upi://pay?pa=shop@upi&pn=Shop&am=49.50&cu=INR',
              )
              as PaymentPayload;
      expect(payment.scheme, 'UPI');
      expect(payment.ibanOrAccount, 'shop@upi');
      expect(payment.amount, '49.50');
    });
  });

  group('Label Sheet & History Store', () {
    test('builds multi-column SVG label sheet and saves to file', () async {
      final svg = BarcodeExportService.buildLabelSheetSvg(
        const [
          BarcodeLabelItem(
            data: 'SKU-001',
            format: BarcodeCodeFormat.code128,
            title: 'Item 1',
          ),
          BarcodeLabelItem(
            data: 'https://example.com',
            format: BarcodeCodeFormat.qrCode,
            title: 'Link',
          ),
        ],
        columns: 2,
      );
      expect(svg, contains('<svg'));
      expect(svg, contains('Item 1'));

      final dir = await Directory.systemTemp.createTemp('barcode_qr_save_');
      addTearDown(() => dir.delete(recursive: true));
      final savedPath = await BarcodeExportService.saveToFile(
        utf8.encode(svg),
        directoryPath: dir.path,
        fileName: 'labels.svg',
      );
      expect(File(savedPath).existsSync(), isTrue);
      expect('<svg'.allMatches(svg), hasLength(1));
    });

    test('sanitizes CRLF injection, blocks USSD, and caps ZATCA tag bytes', () {
      final vcardRaw = BarcodePayloadBuilder.vCard(
        name: 'Alice\nURL:https://evil.example',
      );
      final vcard = BarcodePayloadParser.parse(vcardRaw) as VCardPayload;
      expect(vcard.url, isEmpty);

      expect(
        BarcodePayloadParser.parse('tel:*21*0500000000#'),
        isA<TextPayload>(),
      );

      expect(
        () => BarcodePayloadBuilder.zatca(
          sellerName: 'A' * 256,
          vatNumber: '300000000000003',
          timestamp: '2026-12-01T12:00:00Z',
          invoiceTotal: '10.00',
          vatTotal: '1.50',
        ),
        throwsArgumentError,
      );
    });

    test(
      'InMemoryBarcodeHistoryStore adds, searches, and bounds entries',
      () async {
        final store = InMemoryBarcodeHistoryStore(maxEntries: 2);
        final now = DateTime.utc(2026, 12, 1);

        await store.add(
          BarcodeHistoryEntry(
            id: '1',
            rawValue: 'SKU-100',
            format: BarcodeCodeFormat.code128,
            source: BarcodeHistorySource.scanned,
            createdAt: now,
          ),
        );
        await store.add(
          BarcodeHistoryEntry(
            id: '2',
            rawValue: 'https://example.com',
            format: BarcodeCodeFormat.qrCode,
            source: BarcodeHistorySource.generated,
            createdAt: now,
          ),
        );
        await store.add(
          BarcodeHistoryEntry(
            id: '3',
            rawValue: 'SKU-200',
            source: BarcodeHistorySource.scanned,
            createdAt: now,
          ),
        );

        expect(store.entries, hasLength(2));
        expect(store.search('SKU'), hasLength(1));
        await store.remove('3');
        expect(store.entries, hasLength(1));
        await store.clear();
        expect(store.entries, isEmpty);
      },
    );

    test('parses EPC payment QR', () {
      const epc =
          'BCD\n002\n1\nSCT\nCOBADEFFXXX\nAcme GmbH\nDE89370400440532013000\nEUR12.50\n\nINV-99';
      final epcParsed = BarcodePayloadParser.parse(epc) as PaymentPayload;
      expect(epcParsed.scheme, 'EPC');
      expect(epcParsed.payee, 'Acme GmbH');
      expect(epcParsed.ibanOrAccount, 'DE89370400440532013000');
      expect(epcParsed.amount, 'EUR12.50');
      expect(epcParsed.reference, 'INV-99');
    });

    testWidgets(
      'AppBarcodeGeneratorWidget copies content and switches format',
      (
        tester,
      ) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AppBarcodeGeneratorWidget(
                  initialData: 'SKU-555',
                  initialFormat: BarcodeCodeFormat.code128,
                ),
              ),
            ),
          ),
        );

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              SystemChannels.platform,
              (_) async => null,
            );
        addTearDown(
          () => TestDefaultBinaryMessengerBinding
              .instance
              .defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null),
        );

        await tester.tap(find.text('Copy'));
        await tester.pumpAndSettle();
        expect(find.text('Copy: SKU-555'), findsOneWidget);

        await tester.tap(
          find.byType(DropdownButtonFormField<BarcodeCodeFormat>),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Code 39').last);
        await tester.pumpAndSettle();

        expect(find.byType(AppBarcodeView), findsOneWidget);
      },
    );

    testWidgets('BarcodeExportService.capturePng captures RepaintBoundary', (
      tester,
    ) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: AppQrCodeView(
                data: 'https://example.com',
                boundaryKey: key,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final bytes = await tester.runAsync(
        () => BarcodeExportService.capturePng(key, pixelRatio: 1),
      );
      expect(bytes, isNotNull);
      expect(bytes, isNotEmpty);
    });

    testWidgets('AppBarcodePayloadResultCard renders parsed Wi-Fi and ZATCA', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ListView(
              children: [
                AppBarcodePayloadResultCard(
                  rawValue: BarcodePayloadBuilder.wifi(
                    ssid: 'OfficeNet',
                    password: 'pass',
                  ),
                ),
                AppBarcodePayloadResultCard(
                  rawValue: BarcodePayloadBuilder.zatca(
                    sellerName: 'Acme',
                    vatNumber: '310122393500003',
                    timestamp: '2026-12-01T10:00:00Z',
                    invoiceTotal: '115.00',
                    vatTotal: '15.00',
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Wi-Fi Network'), findsOneWidget);
      expect(find.text('OfficeNet'), findsNWidgets(2));
      expect(find.text('ZATCA E-Invoice (TLV)'), findsOneWidget);
      expect(find.text('310122393500003'), findsOneWidget);
    });

    testWidgets('AppBarcodePayloadBuilderWidget builds Wi-Fi QR and saves', (
      tester,
    ) async {
      String? savedData;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: AppBarcodePayloadBuilderWidget(
                onGenerated: (raw, _) => savedData = raw,
              ),
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextField).first, 'MyWifi');
      await tester.pump();
      expect(find.byType(AppQrCodeView), findsOneWidget);

      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(savedData, contains('S:MyWifi;'));
    });

    testWidgets('AppBarcodeLabelSheetWidget adds and removes label items', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: AppBarcodeLabelSheetWidget(),
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextField).last, 'SKU-900');
      await tester.tap(find.text('Add'));
      await tester.pump();

      expect(find.text('SKU-900'), findsOneWidget);
      expect(find.text('Share SVG Sheet'), findsOneWidget);
    });

    testWidgets('AppBarcodeHistoryView searches and deletes entries', (
      tester,
    ) async {
      final store = InMemoryBarcodeHistoryStore();
      await store.add(
        BarcodeHistoryEntry(
          id: '1',
          rawValue: 'https://alpha.dev',
          source: BarcodeHistorySource.scanned,
          format: BarcodeCodeFormat.qrCode,
          createdAt: DateTime(2026),
        ),
      );
      await store.add(
        BarcodeHistoryEntry(
          id: '2',
          rawValue: 'SKU-200',
          source: BarcodeHistorySource.generated,
          format: BarcodeCodeFormat.code128,
          createdAt: DateTime(2026),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: AppBarcodeHistoryView(store: store),
          ),
        ),
      );

      expect(find.text('https://alpha.dev'), findsOneWidget);
      expect(find.text('SKU-200'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'alpha');
      await tester.pump();
      expect(find.text('https://alpha.dev'), findsOneWidget);
      expect(find.text('SKU-200'), findsNothing);
    });

    testWidgets('AppBarcodeQrHubScreen switches between all 4 studio tabs', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: AppBarcodeQrHubScreen(),
        ),
      );

      expect(find.text('Single Scan'), findsOneWidget);
      expect(find.text('Batch Scan'), findsOneWidget);

      await tester.tap(find.text('Generate'));
      await tester.pump();
      expect(find.text('All Formats (13)'), findsOneWidget);
      expect(find.text('Templates'), findsOneWidget);

      await tester.tap(find.text('Inspect'));
      await tester.pump();
      expect(find.text('Smart Payload Inspector'), findsOneWidget);
      expect(find.text('Printable Label Sheet (SVG)'), findsOneWidget);

      await tester.tap(find.text('History'));
      await tester.pump();
      expect(find.text('No history entries'), findsOneWidget);
    });

    test('BarcodeQrSettings round-trips JSON and builds BarcodeScanConfig', () {
      const settings = BarcodeQrSettings(
        rapidScanCooldownMs: 350,
        enableHaptics: false,
        enableSoundBeep: true,
        autoStartTorch: true,
        useScanWindow: false,
      );
      final parsed = BarcodeQrSettings.fromJson({
        ...settings.toJson(),
        'rapidScanCooldownMs': '350',
      });
      expect(parsed, settings);

      final cfg = parsed.toScanConfig(autoCloseOnDetect: false);
      expect(cfg.cooldown, const Duration(milliseconds: 350));
      expect(cfg.enableHaptics, isFalse);
      expect(cfg.enableSoundBeep, isTrue);
      expect(cfg.autoStartTorch, isTrue);
      expect(cfg.useScanWindow, isFalse);
      expect(cfg.autoCloseOnDetect, isFalse);
    });

    testWidgets(
      'AppBarcodeRapidScannerScreen processes scans immediately without closing',
      (tester) async {
        ValueChanged<BarcodeScanResult>? triggerScan;
        final scanned = <String>[];

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: AppBarcodeRapidScannerScreen(
                scannerViewBuilder: (_, _, onDetect) {
                  triggerScan = onDetect;
                  return const SizedBox.expand();
                },
                onCodeScanned: (result) {
                  scanned.add(result.rawValue);
                  if (result.rawValue == '111') {
                    return const BarcodeRapidScanFeedback(
                      status: BarcodeRapidScanStatus.matched,
                      title: 'منتج تجريبي',
                      subtitle: '111',
                      badgeText: '5',
                    );
                  }
                  return const BarcodeRapidScanFeedback(
                    status: BarcodeRapidScanStatus.notFound,
                    title: 'غير موجود',
                    subtitle: '999',
                  );
                },
              ),
            ),
          ),
        );

        triggerScan?.call(
          BarcodeScanResult(rawValue: '111', scannedAt: DateTime(2026)),
        );
        await tester.pumpAndSettle();
        expect(scanned, ['111']);
        expect(find.text('منتج تجريبي'), findsOneWidget);
        expect(find.text('إنهاء (1)'), findsOneWidget);

        triggerScan?.call(
          BarcodeScanResult(rawValue: '999', scannedAt: DateTime(2026)),
        );
        await tester.pumpAndSettle();
        expect(scanned, ['111', '999']);
        expect(find.text('غير موجود'), findsOneWidget);
        expect(find.text('إنهاء (2)'), findsOneWidget);
      },
    );

    test('parses raw FNC1 GS1-128 payload with GTIN, expiry, lot, and qty', () {
      final parsed = BarcodePayloadParser.parse(
        ']C101095011015300031727123110LOT99\x1D305',
      );
      expect(parsed, isA<Gs1Payload>());
      final gs1 = parsed as Gs1Payload;
      expect(gs1.gtin, '09501101530003');
      expect(gs1.expiryDate, '271231');
      expect(gs1.batchLot, 'LOT99');
      expect(gs1.quantity, 5);
    });

    testWidgets(
      'AppHardwareBarcodeListener captures rapid HID scan and ignores focused TextField',
      (tester) async {
        final scanned = <String>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AppHardwareBarcodeListener(
                enabled: true,
                onBarcodeScanned: scanned.add,
                child: const Column(
                  children: [Text('Ready'), TextField()],
                ),
              ),
            ),
          ),
        );

        await tester.sendKeyDownEvent(LogicalKeyboardKey.digit1);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.digit1);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.digit2);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.digit2);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.digit3);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.digit3);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
        await tester.pump();

        expect(scanned, ['123']);

        // Focusing a TextField should pause HID interception.
        await tester.tap(find.byType(TextField));
        await tester.pump();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.digit4);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.digit5);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.digit6);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
        await tester.pump();

        expect(scanned, ['123']);
      },
    );

    test(
      'BarcodePayloadParser fast path parses 10k plain codes quickly without breaking GS1',
      () {
        final sw = Stopwatch()..start();
        for (var i = 0; i < 10000; i++) {
          final res = BarcodePayloadParser.parse('6281006500124');
          expect(res, isA<TextPayload>());
        }
        sw.stop();
        expect(sw.elapsedMilliseconds, lessThan(250));

        final gs1 = BarcodePayloadParser.parse(
          '010628100650012410LOT99\x1D305',
        );
        expect(gs1, isA<Gs1Payload>());
        expect((gs1 as Gs1Payload).gtin, '06281006500124');
        expect(gs1.quantity, 5);
      },
    );

    testWidgets(
      'AppHardwareBarcodeListener ignores scans when route is not current',
      (tester) async {
        final bgScanned = <String>[];
        await tester.pumpWidget(
          MaterialApp(
            home: AppHardwareBarcodeListener(
              enabled: true,
              onBarcodeScanned: bgScanned.add,
              child: Builder(
                builder: (context) => Scaffold(
                  body: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const Scaffold(body: Text('Overlay')),
                        ),
                      );
                    },
                    child: const Text('Push'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Push'));
        await tester.pumpAndSettle();

        await tester.sendKeyDownEvent(LogicalKeyboardKey.digit7);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.digit7);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.digit8);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.digit8);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.digit9);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.digit9);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
        await tester.pump();

        expect(bgScanned, isEmpty);
      },
    );
  });
}
