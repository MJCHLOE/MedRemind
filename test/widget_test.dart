import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medremind/database/database_helper.dart';
import 'package:medremind/main.dart';
import 'package:medremind/models/medication.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await DatabaseHelper.instance.resetForTesting(dbName: inMemoryDatabasePath);
  });

  tearDownAll(() async {
    await DatabaseHelper.instance.close();
  });

  group('Medication Model & Safety Tests', () {
    test('Medication model initializes correctly with updatedAt and isSynced', () {
      final now = DateTime.now().millisecondsSinceEpoch;
      final med = Medication(
        id: 'test_1',
        name: 'Normal Med 10mg',
        dosage: '1 Tablet',
        scheduledTime: '08:00 AM',
        instructions: 'Take with food',
        updatedAt: now,
        isSynced: true,
      );

      expect(med.id, 'test_1');
      expect(med.updatedAt, now);
      expect(med.isSynced, isTrue);
      expect(med.isHighRisk, isFalse);
    });

    test('Medication model flags high-risk drugs for Painkillers and Warfarin', () {
      final painkiller = Medication(
        id: 'pk_1',
        name: 'Painkillers (Tramadol 50mg)',
        dosage: '1 Capsule',
        scheduledTime: '12:00 PM',
        instructions: 'Take as needed',
        updatedAt: 12345678,
        isSynced: false,
      );

      final bloodThinner = Medication(
        id: 'bt_1',
        name: 'Warfarin (Coumadin)',
        dosage: '2 mg',
        scheduledTime: '06:00 PM',
        instructions: 'Take daily',
        updatedAt: 12345678,
        isSynced: true,
      );

      expect(painkiller.isHighRisk, isTrue);
      expect(painkiller.overdoseWarning, contains('OVERDOSE WARNING'));

      expect(bloodThinner.isHighRisk, isTrue);
      expect(bloodThinner.overdoseWarning, contains('BLEEDING RISK'));
    });

    test('Medication model serialization and deserialization works seamlessly', () {
      final med = Medication(
        id: 'test_map',
        name: 'Painkillers',
        dosage: '1 Tab',
        scheduledTime: '10:00 AM',
        instructions: 'Use caution',
        isTaken: true,
        updatedAt: 1700000000,
        isSynced: false,
      );

      final map = med.toMap();
      expect(map['isTaken'], 1);
      expect(map['isSynced'], 0);
      expect(map['updatedAt'], 1700000000);

      final restored = Medication.fromMap(map);
      expect(restored.id, med.id);
      expect(restored.isTaken, isTrue);
      expect(restored.isSynced, isFalse);
      expect(restored.updatedAt, 1700000000);
      expect(restored.isHighRisk, isTrue);
    });
  });

  group('Welcome & Onboarding UI Tests', () {
    testWidgets('Renders onboarding screen explaining offline alarms & overdose safety',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(const MedRemindApp(showOnboarding: true));
      await tester.pumpAndSettle();

      // Check onboarding header
      expect(find.text('Welcome to MedRemind'), findsOneWidget);
      expect(find.text('Frictionless • Multi-Generational • Safe'), findsOneWidget);

      // Verify offline alarms explanation
      expect(find.text('100% OFFLINE RELIABILITY'), findsOneWidget);
      expect(find.text('Offline Alarms & Local Storage'), findsOneWidget);

      // Verify overdose safety explanation
      expect(find.text('CRITICAL OVERDOSE GUARD'), findsOneWidget);
      expect(find.text('High-Risk Overdose Protection'), findsOneWidget);

      // Verify Get Started CTA
      expect(find.text('GET STARTED'), findsOneWidget);

      // Tap Get Started and verify navigation into MainAppShell
      await tester.tap(find.text('GET STARTED'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Wait for SQLite database initialization and seeding on dashboard tab
      for (int i = 0; i < 15; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
          break;
        }
      }

      // Verify BottomNavigationBar with core tabs exists
      expect(find.text('Medications'), findsOneWidget);
      expect(find.text('Hydration'), findsOneWidget);
    });
  });

  group('Main App Shell & Tab Navigation Tests', () {
    testWidgets('Navigates seamlessly between Medications and Hydration tabs, tests emergency safety info and presets',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      // Seed explicit test medications to verify rendering
      await tester.runAsync(() async {
        await DatabaseHelper.instance.insertMedication(
          Medication(
            id: 'test_painkiller',
            name: 'Painkillers (Acetaminophen)',
            dosage: '1 Capsule',
            scheduledTime: '12:00 PM',
            instructions: 'Take as needed',
            isTaken: false,
            updatedAt: DateTime.now().millisecondsSinceEpoch,
            emergencySafetyInfo:
                'STRICT OVERDOSE WARNING: High risk of severe respiratory depression, addiction, and fatal overdose.',
          ),
        );
        await DatabaseHelper.instance.insertMedication(
          Medication(
            id: 'test_warfarin',
            name: 'Warfarin (Coumadin)',
            dosage: '2 mg',
            scheduledTime: '06:00 PM',
            instructions: 'Take daily',
            isTaken: true,
            updatedAt: DateTime.now().millisecondsSinceEpoch,
            emergencySafetyInfo:
                'HIGH OVERDOSE BLEEDING RISK: Narrow therapeutic index. Risk of severe internal hemorrhage.',
          ),
        );
      });

      await tester.pumpWidget(const MedRemindApp(showOnboarding: false));

      // Wait for SQLite database initialization
      for (int i = 0; i < 15; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
          break;
        }
      }

      // Verify Tab 1 (Medications) is loaded by default
      expect(find.text('Offline Local Storage'), findsOneWidget);
      expect(find.text('TODAY’S PROGRESS'), findsOneWidget);
      expect(find.text('HIGH-RISK MEDICATION • OVERDOSE WARNING'), findsWidgets);
      expect(find.textContaining('Painkillers'), findsWidgets);
      expect(find.textContaining('Warfarin'), findsWidgets);
      expect(find.text('TAKEN'), findsWidgets);
      expect(find.text('MARK TAKEN'), findsWidgets);

      // Verify Medical ID card tab has been cancelled
      expect(find.text('Medical ID Card'), findsNothing);

      // Switch to Tab 2: Hydration
      await tester.tap(find.text('Hydration'));
      await tester.pumpAndSettle();

      expect(find.text('Offline 8-Glass Daily Goal'), findsOneWidget);
      expect(find.text('of 8 glasses completed'), findsOneWidget);
      expect(find.text('+1 GLASS (250 ML)'), findsOneWidget);
      expect(find.text('Saved on this device • No internet needed'), findsOneWidget);

      // Tap +1 Glass in Hydration to increment massive counter
      await tester.tap(find.text('+1 GLASS (250 ML)'));
      await tester.pumpAndSettle();
      expect(find.text('1'), findsOneWidget);

      // Switch back to Tab 1: Medications
      await tester.tap(find.text('Medications'));
      await tester.pumpAndSettle();

      // Open Add Medication Dialog
      expect(find.byType(FloatingActionButton), findsOneWidget);
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      expect(find.text('Add Medication'), findsOneWidget);
      expect(find.text('Common Maintenance Medicines (Tap to autofill):'), findsOneWidget);

      // Verify common maintenance medicine preset chips exist
      expect(find.text('Amlodipine (Norvasc)'), findsOneWidget);
      expect(find.text('Metformin (Glucophage)'), findsOneWidget);

      // Tap Amlodipine preset to autofill
      await tester.tap(find.text('Amlodipine (Norvasc)'));
      await tester.pumpAndSettle();

      expect(find.text('Amlodipine (Norvasc)'), findsWidgets);
      expect(find.text('5'), findsWidgets);
      expect(find.text('mg'), findsWidgets);

      // Enter high-risk medication to verify auto-population of emergency safety info
      final nameField = find.widgetWithText(TextField, 'Medication Name (e.g. Painkillers, Biogesic, Amlodipine)');
      await tester.enterText(nameField, 'Warfarin (Coumadin)');
      await tester.pumpAndSettle();

      // Verify emergency safety warning auto-populated
      expect(
        find.textContaining('HIGH-RISK DRUG: Emergency overdose safety warning automatically populated.'),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byType(Dialog), matching: find.textContaining('HIGH OVERDOSE BLEEDING RISK')),
        findsOneWidget,
      );

      // Now clear the medication name to verify the warning automatically disappears
      await tester.enterText(nameField, '');
      await tester.pumpAndSettle();

      expect(
        find.textContaining('HIGH-RISK DRUG: Emergency overdose safety warning automatically populated.'),
        findsNothing,
      );
      expect(
        find.descendant(of: find.byType(Dialog), matching: find.textContaining('HIGH OVERDOSE BLEEDING RISK')),
        findsNothing,
      );

      // Type a non-high-risk medication to verify warning remains absent
      await tester.enterText(nameField, 'Amlodipine');
      await tester.pumpAndSettle();

      expect(
        find.textContaining('HIGH-RISK DRUG: Emergency overdose safety warning automatically populated.'),
        findsNothing,
      );

      // Alter to another high-risk medication (Insulin) to verify it reappears with specific warning and dosage guide
      await tester.enterText(nameField, 'Insulin');
      await tester.pumpAndSettle();

      expect(
        find.textContaining('HIGH-RISK DRUG: Emergency overdose safety warning automatically populated.'),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byType(Dialog), matching: find.textContaining('CRITICAL HYPOGLYCEMIA RISK')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byType(Dialog), matching: find.textContaining('HIGH-RISK DOSAGE & SAFETY GUIDE')),
        findsOneWidget,
      );

      // Verify delivery form options (Inhaler removed; Skin Patch, Injection, Liquid Drops kept)
      expect(find.text('Inhaler'), findsNothing);
      expect(find.text('Skin Patch'), findsWidgets);
      expect(find.text('Injection'), findsWidgets);
      expect(find.text('Liquid Drops'), findsWidgets);

      // Verify "Every 1 Day" schedule option exists
      expect(find.text('Every 1 Day'), findsOneWidget);

      // Verify non-medicine rejection
      await tester.enterText(nameField, 'Pizza');
      await tester.pumpAndSettle();

      await tester.tap(find.text('SAVE TO LIST'));
      await tester.pumpAndSettle();

      // Alert dialog for non-medicine must appear
      expect(find.text('Not a Medicine'), findsOneWidget);
      expect(find.textContaining('is not recognized as a medicine'), findsOneWidget);

      // Dismiss non-medicine alert
      await tester.tap(find.text('OK, EDIT NAME'));
      await tester.pumpAndSettle();

      // Now enter valid daily medicine (Benadryl) and save
      await tester.enterText(nameField, 'Benadryl');
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('SAVE TO LIST'));
      await tester.tap(find.text('SAVE TO LIST'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      for (int i = 0; i < 15; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
          break;
        }
      }
      await tester.pumpAndSettle();

      // Verify dialog dismissed and Benadryl added
      expect(find.byType(Dialog), findsNothing);
      expect(find.textContaining('Benadryl'), findsWidgets);

      // Verify "TOOK NEXT DAY (+1)" button is available on taken cards
      expect(find.text('TOOK NEXT DAY (+1)'), findsWidgets);
    });

    testWidgets('Live suggestive typing displays real-time matching suggestions and autofills correctly on tap', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() async => await tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const MedRemindApp(showOnboarding: false));

      // Wait for SQLite database initialization
      for (int i = 0; i < 15; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
          break;
        }
      }

      // Open Add Medication Dialog
      expect(find.byType(FloatingActionButton), findsOneWidget);
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);

      final nameField = find.widgetWithText(TextField, 'Medication Name (e.g. Painkillers, Biogesic, Amlodipine)');
      expect(nameField, findsOneWidget);

      // 1. Type partial query "amlo"
      await tester.enterText(nameField, 'amlo');
      await tester.pumpAndSettle();

      // Suggestions should appear
      expect(find.text('Medication Suggestions (Tap to choose):'), findsOneWidget);
      expect(find.text('Amlodipine (Norvasc)'), findsWidgets);

      // 2. Tap Amlodipine suggestion to autofill
      final amloSuggestion = find.byKey(const Key('live_suggestion_Amlodipine (Norvasc)'));
      expect(amloSuggestion, findsOneWidget);
      await tester.tap(amloSuggestion);
      await tester.pumpAndSettle();

      // Suggestion box should disappear after selection
      expect(find.text('Medication Suggestions (Tap to choose):'), findsNothing);

      // Fields should be autofilled
      expect(tester.widget<TextField>(nameField).controller!.text, 'Amlodipine (Norvasc)');
      expect(find.text('5'), findsWidgets);
      expect(find.text('mg'), findsWidgets);

      // 3. Test High-Alert drug suggestive typing: "ins"
      await tester.enterText(nameField, 'ins');
      await tester.pumpAndSettle();

      // Suggestions should appear for insulin
      expect(find.text('Medication Suggestions (Tap to choose):'), findsOneWidget);
      expect(find.text('HIGH-ALERT'), findsWidgets);

      // Tap Insulin Glargine suggestion
      final insulinSuggestion = find.byKey(const Key('live_suggestion_Insulin Glargine (Lantus)'));
      expect(insulinSuggestion, findsOneWidget);
      await tester.tap(insulinSuggestion);
      await tester.pumpAndSettle();

      // Suggestions should disappear and high-risk warning & dosage guide should be populated
      expect(find.text('Medication Suggestions (Tap to choose):'), findsNothing);
      expect(find.text('10'), findsWidgets);
      expect(find.text('Units'), findsWidgets);
      expect(find.textContaining('CRITICAL HYPOGLYCEMIA RISK'), findsOneWidget);

      // Close dialog
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    });
  });
}
