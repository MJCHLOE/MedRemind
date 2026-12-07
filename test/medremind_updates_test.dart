import 'package:flutter_test/flutter_test.dart';
import 'package:medremind/data/maintenance_medications.dart';
import 'package:medremind/hydration/calculate_hydration_units.dart';
import 'package:medremind/hydration/format_hydration_volume.dart';
import 'package:medremind/hydration/hydration_container_type.dart';
import 'package:medremind/models/medication.dart';

void main() {
  group('Requirement 1: Cetirizine & Inhalers Removed', () {
    test('Cetirizine and all inhaler medications are removed from presets and extended library', () {
      const bannedTerms = [
        'cetirizine',
        'zyrtec',
        'inhaler',
        'albuterol',
        'ventolin',
        'fluticasone',
        'flovent',
        'budesonide',
        'pulmicort',
      ];

      for (final preset in commonMaintenanceMedications) {
        final lowerName = preset.name.toLowerCase();
        final lowerCat = preset.category.toLowerCase();
        for (final banned in bannedTerms) {
          expect(lowerName.contains(banned), isFalse, reason: '${preset.name} contains $banned');
          expect(lowerCat.contains(banned), isFalse, reason: '${preset.category} contains $banned');
        }
      }

      for (final item in extendedMedicineLibrary) {
        final lowerName = item.name.toLowerCase();
        final lowerCat = item.category.toLowerCase();
        for (final banned in bannedTerms) {
          expect(lowerName.contains(banned), isFalse, reason: '${item.name} contains $banned');
          expect(lowerCat.contains(banned), isFalse, reason: '${item.category} contains $banned');
        }
      }
    });

    test('Live suggestions return empty for Cetirizine and Inhalers', () {
      expect(getLiveMedicineSuggestions('cetirizine'), isEmpty);
      expect(getLiveMedicineSuggestions('inhaler'), isEmpty);
      expect(getLiveMedicineSuggestions('albuterol'), isEmpty);
      expect(getLiveMedicineSuggestions('flovent'), isEmpty);
      expect(getLiveMedicineSuggestions('pulmicort'), isEmpty);
    });

    test('validateMedicineName rejects Cetirizine and Inhaler', () {
      expect(validateMedicineName('Cetirizine 10mg').isValid, isFalse);
      expect(validateMedicineName('Albuterol Inhaler').isValid, isFalse);
      expect(validateMedicineName('Inhaler').isValid, isFalse);
      expect(validateMedicineName('Biogesic').isValid, isTrue);
    });
  });

  group('Requirement 2: Dosage Guide Includes Medicine Purpose', () {
    test('Every preset in commonMaintenanceMedications has a non-empty purpose and PURPOSE in dosage guide', () {
      for (final preset in commonMaintenanceMedications) {
        expect(preset.purpose.trim(), isNotEmpty, reason: '${preset.name} missing purpose');
        final guide = getDosageGuide(preset.name);
        expect(guide, isNotNull, reason: 'Dosage guide null for ${preset.name}');
        expect(guide!.startsWith('PURPOSE: '), isTrue, reason: '${preset.name} guide missing PURPOSE');
      }
    });

    test('Biogesic dosage guide mentions headaches and purpose', () {
      final guide = getDosageGuide('Biogesic (Paracetamol 500mg)');
      expect(guide, isNotNull);
      expect(guide, contains('PURPOSE:'));
      expect(guide!.toLowerCase(), contains('headache'));
      expect(guide, contains('DOSAGE GUIDE:'));
    });

    test('Extended library items also include PURPOSE in dosage guide', () {
      final guide = getDosageGuide('Omeprazole');
      expect(guide, isNotNull);
      expect(guide, contains('PURPOSE:'));
      expect(guide!.toLowerCase(), contains('acid reflux'));
    });
  });

  group('Requirement 3: Biogesic Is Not High-Risk', () {
    test('Biogesic and Paracetamol are not flagged as high-risk', () {
      final biogesic = Medication(
        id: 'bio_1',
        name: 'Biogesic (Paracetamol 500mg)',
        dosage: '500 mg (1 Tablet)',
        scheduledTime: 'Every 6 Hours',
        instructions: 'Take 1 to 2 tablets every 4-6 hours as needed for fever or headache.',
        updatedAt: 1700000000,
      );

      expect(Medication.isHighRiskDrugName('Biogesic (Paracetamol 500mg)'), isFalse);
      expect(Medication.isHighRiskDrugName('Biogesic'), isFalse);
      expect(Medication.isHighRiskDrugName('Paracetamol 500mg'), isFalse);
      expect(biogesic.isHighRisk, isFalse);
      expect(detectEmergencySafetyWarning('Biogesic (Paracetamol 500mg)'), isNull);
    });

    test('True high-risk medications remain flagged as high-risk', () {
      expect(Medication.isHighRiskDrugName('Insulin Glargine (Lantus)'), isTrue);
      expect(Medication.isHighRiskDrugName('Warfarin (Coumadin)'), isTrue);
      expect(Medication.isHighRiskDrugName('Painkillers (Tramadol 50mg)'), isTrue);
      expect(Medication.isHighRiskDrugName('Enoxaparin (Lovenox)'), isTrue);
    });
  });

  group('Requirement 4: Hydration Containers & Unit Sizes', () {
    test('Glass goal options are 8, 11, and 12', () {
      expect(kGlassTargetOptions, [8, 11, 12]);
      expect(kGlassSizeMl, 250);
    });

    test('Bottled and Tumbler unit sizes are configured properly', () {
      expect(kBottleSizeOptionsMl, isNotEmpty);
      expect(kTumblerSizeOptionsMl, containsAll([1000, 1200, 1500, 2000]));
    });

    test('formatHydrationVolume formats ml and liters cleanly', () {
      expect(formatHydrationVolume(250), '250 ml');
      expect(formatHydrationVolume(500), '500 ml');
      expect(formatHydrationVolume(1000), '1 L');
      expect(formatHydrationVolume(1200), '1.2 L');
      expect(formatHydrationVolume(1500), '1.5 L');
      expect(formatHydrationVolume(2000), '2 L');
      expect(formatHydrationVolume(2750), '2.75 L');
    });

    test('calculateHydrationUnits and formatHydrationUnits compute container counts accurately', () {
      expect(calculateHydrationUnits(2000, 1000), 2.0);
      expect(formatHydrationUnits(2.0), '2');
      expect(calculateHydrationUnits(1500, 1000), 1.5);
      expect(formatHydrationUnits(1.5), '1.5');
    });
  });
}
