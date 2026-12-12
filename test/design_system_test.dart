import 'dart:io';
import 'dart:ui' as ui;

import 'package:aervia/app/theme/aervia_theme.dart';
import 'package:aervia/app/theme/design_tokens.dart';
import 'package:aervia/core/design/buttons.dart';
import 'package:aervia/core/design/cards.dart';
import 'package:aervia/core/design/feedback.dart';
import 'package:aervia/core/design/fields.dart';
import 'package:aervia/core/design/motion.dart';
import 'package:aervia/features/design_preview/design_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const capture = bool.fromEnvironment('AERVIA_CAPTURE_PREVIEW');
const captureKey = ValueKey('preview-frame');

Future<void> settleUI(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

void screen(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> snapshot(WidgetTester tester, String name) async {
  if (!capture) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(captureKey),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('build/design-review/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'selected chip text uses the aviation palette and meets 4.5:1 contrast',
    () {
      for (final theme in [Aviation.theme, Aviation.darkTheme]) {
        final scheme = theme.colorScheme;
        final ink = theme.extension<AviationInk>()!;
        expect(scheme.secondaryContainer, ink.tint);
        final a = scheme.secondaryContainer.computeLuminance();
        final b = scheme.onSecondaryContainer.computeLuminance();
        expect(
          ((a > b ? a : b) + .05) / ((a < b ? a : b) + .05),
          greaterThanOrEqualTo(4.5),
        );
      }
    },
  );
  testWidgets(
    'flight marker follows the path tangent and reduced motion settles immediately',
    (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await t.pumpWidget(
        const MaterialApp(
          home: Center(
            child: SizedBox(
              width: 160,
              child: FlightPath(
                marker: SizedBox(key: ValueKey('marker'), width: 16, height: 8),
              ),
            ),
          ),
        ),
      );
      await t.pump();
      final marker = find.byKey(const ValueKey('marker'));
      final rotation = t.widget<Transform>(
        find.ancestor(of: marker, matching: find.byType(Transform)).first,
      );
      expect(rotation.transform.entry(1, 0), greaterThan(0));
      final endpoint = t.getCenter(marker);
      await t.pump(const Duration(milliseconds: 500));
      expect(t.getCenter(marker), endpoint);
    },
  );
  setUpAll(() async {
    final font = FontLoader('Plus Jakarta Sans')
      ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  testWidgets(
    'ticket, fare selection, theme, and preview navigation render at phone size',
    (tester) async {
      screen(tester, const Size(390, 844));
      await tester.pumpWidget(
        const RepaintBoundary(key: captureKey, child: DesignPreviewApp()),
      );
      await settleUI(tester);
      expect(find.byType(TicketCard), findsOneWidget);
      await snapshot(tester, 'cards-light');
      await tester.tap(find.byTooltip('Tema gelap'));
      await settleUI(tester);
      expect(
        Theme.of(tester.element(find.byType(TicketCard))).brightness,
        Brightness.dark,
      );
      await snapshot(tester, 'cards-dark');
      await tester.ensureVisible(find.text('Lihat detail'));
      await tester.tap(find.text('Lihat detail'));
      await settleUI(tester);
      expect(find.textContaining('AERVIA · DEMO BOOKING'), findsOneWidget);
      await tester.tap(find.text('Tutup'));
      await settleUI(tester);
      await tester.ensureVisible(find.text('Flex'));
      await tester.tap(find.text('Flex'));
      await settleUI(tester);
      expect(
        tester
            .widgetList<FareOptionCard>(find.byType(FareOptionCard))
            .last
            .selected,
        isTrue,
      );
      await tester.tap(find.byTooltip('Tema terang'));
      await settleUI(tester);
      for (final tab in ['Kontrol', 'Gaya', 'Respons']) {
        await tester.tap(find.text(tab));
        await settleUI(tester);
        await snapshot(tester, 'tab-$tab');
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.text('Ganti langkah'));
      await settleUI(tester);
      expect(find.text('2 / 3'), findsOneWidget);
    },
  );
  testWidgets(
    'disabled and busy buttons reject taps, enabled action runs once',
    (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: Aviation.theme,
          home: Scaffold(
            body: Column(
              children: [
                AerviaButton('Aktif', onPressed: () => taps++),
                const AerviaButton('Nonaktif', onPressed: null),
                AerviaButton('Simpan', loading: true, onPressed: () => taps++),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.text('Nonaktif'));
      await tester.tap(find.text('Memuat'));
      expect(taps, 0);
      await tester.tap(find.text('Aktif'));
      expect(taps, 1);
    },
  );
  testWidgets(
    'inputs validate, reveal passwords and commit or dismiss a passenger draft',
    (tester) async {
      screen(tester, const Size(390, 844));
      final key = GlobalKey<FormState>();
      int people = 1;
      await tester.pumpWidget(
        RepaintBoundary(
          key: captureKey,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: Aviation.theme,
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, update) => Form(
                  key: key,
                  child: Column(
                    children: [
                      AerviaField(
                        label: 'Nama',
                        validator: (s) =>
                            s == null || s.isEmpty ? 'Wajib diisi' : null,
                      ),
                      const AerviaField(
                        label: 'Sandi',
                        kind: FieldKind.password,
                      ),
                      PassengerSelector(
                        value: people,
                        max: 2,
                        onChanged: (n) => update(() => people = n),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(key.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('Wajib diisi'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, 'Rani');
      expect(key.currentState!.validate(), isTrue);
      await tester.tap(find.byTooltip('Tampilkan kata sandi'));
      await tester.pump();
      expect(
        tester
            .widgetList<EditableText>(find.byType(EditableText))
            .last
            .obscureText,
        isFalse,
      );
      await tester.tap(find.text('1 orang'));
      await settleUI(tester);
      await tester.tap(find.byTooltip('Tambah penumpang'));
      await tester.pump();
      expect(
        tester
            .widget<IconButton>(
              find.ancestor(
                of: find.byIcon(Icons.add),
                matching: find.byType(IconButton),
              ),
            )
            .onPressed,
        isNull,
      );
      await snapshot(tester, 'passenger-sheet');
      await tester.tapAt(const Offset(10, 100));
      await settleUI(tester);
      expect(people, 1);
      await tester.tap(find.text('1 orang'));
      await settleUI(tester);
      await tester.tap(find.byTooltip('Tambah penumpang'));
      await tester.pump();
      await tester.tap(find.text('Terapkan'));
      await settleUI(tester);
      expect(people, 2);
    },
  );
  testWidgets('compact preview supports doubled text and reduced motion', (
    tester,
  ) async {
    screen(tester, const Size(320, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      const RepaintBoundary(key: captureKey, child: DesignPreviewApp()),
    );
    await settleUI(tester);
    for (final tab in ['Kartu', 'Kontrol', 'Gaya', 'Respons']) {
      await tester.tap(find.text(tab));
      await settleUI(tester);
      expect(tester.takeException(), isNull, reason: tab);
    }
    final context = tester.element(find.byType(JourneyProgress));
    expect(Motion.of(context, Motion.travel), Duration.zero);
    await snapshot(tester, 'compact-motion');
  });
  testWidgets(
    'date and typed cabin selection, modal dismissal, and feedback work in the studio',
    (tester) async {
      screen(tester, const Size(390, 844));
      await tester.pumpWidget(
        const RepaintBoundary(key: captureKey, child: DesignPreviewApp()),
      );
      await settleUI(tester);
      await tester.ensureVisible(find.byType(DestinationCard));
      await settleUI(tester);
      await snapshot(tester, 'card-details');
      await tester.tap(find.text('Kontrol'));
      await settleUI(tester);
      await tester.ensureVisible(find.byType(DateSelector));
      await settleUI(tester);
      await tester.tap(find.byType(DateSelector));
      await settleUI(tester);
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tester.tap(find.text('18').last);
      await tester.pump();
      final pickerContext = tester.element(find.byType(DatePickerDialog));
      await tester.tap(
        find.text(MaterialLocalizations.of(pickerContext).okButtonLabel),
      );
      await settleUI(tester);
      expect(
        tester.widget<DateSelector>(find.byType(DateSelector)).value,
        DateTime(2026, 12, 18),
      );
      await tester.ensureVisible(find.text('Kelas kabin'));
      await settleUI(tester);
      await tester.tap(find.text('Kelas kabin'));
      await settleUI(tester);
      await tester.tap(find.text('Bisnis'));
      await settleUI(tester);
      expect(find.text('Bisnis'), findsOneWidget);
      await snapshot(tester, 'selectors');
      await tester.tap(find.text('Respons'));
      await settleUI(tester);
      await tester.ensureVisible(find.text('Buka dialog'));
      await settleUI(tester);
      await tester.tap(find.text('Buka dialog'));
      await settleUI(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      await snapshot(tester, 'confirmation-dialog');
      await tester.tap(find.text('Batal'));
      await settleUI(tester);
      await tester.tap(find.text('Pesan singkat'));
      await settleUI(tester);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
