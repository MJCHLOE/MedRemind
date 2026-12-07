# Changelog

All notable changes to **MedRemind** are documented in this file with timestamps, reasons, and error root causes.

---

## [2026-12-07 16:05 +08:00] — Medication Catalog Cleanup, Purposeful Dosage Guides, Biogesic Risk Fix & Multi-Container Hydration

### Summary of Changes
1. **Removed Cetirizine and All Inhaler Medications**
   - **Reason:** User requested complete removal of Cetirizine and all inhaler medications from the app.
   - **Changes:**
     - Removed `Cetirizine 10mg (Zyrtec)`, `Albuterol Inhaler (Ventolin)`, `Fluticasone Inhaler (Flovent)`, and `Budesonide (Pulmicort)` from `lib/data/maintenance_medications.dart`.
     - Removed Cetirizine and Inhaler branches/keywords from `lib/models/medication.dart`, `lib/widgets/medication_card.dart`, `lib/screens/medication_dashboard_screen.dart`, `lib/data/medications/detect_emergency_safety_warning.dart`, `lib/data/medications/get_dosage_guide.dart`, and `lib/data/medications/validate_medicine_name.dart`.
     - Updated `validateMedicineName` to explicitly reject Cetirizine and inhaler terms if entered manually.

2. **Added Medicine Purpose to Dosage Guides**
   - **Reason:** User requested that the dosage guide state the purpose of the chosen medicine (e.g., Biogesic: *"For headaches, fever, and mild to moderate body pain"*).
   - **Changes:**
     - Added a `purpose` field to `MaintenanceMedicationPreset` and `MedicineSuggestion` in `lib/data/maintenance_medications.dart` and populated it for every preset and extended library entry.
     - Updated `lib/data/medications/get_dosage_guide.dart` to prepend `PURPOSE: <purpose>` to every dosage guide returned for presets, extended library items, and fallback keywords.

3. **Fixed Biogesic Incorrectly Flagged as High-Risk**
   - **Cause of Error:** In `lib/models/medication.dart`, `Medication.highRiskKeywords` hardcoded `'biogesic'`, `'paracetamol'`, and `'acetaminophen'`, and `Medication.overdoseWarning` had a matching branch, even though `Biogesic (Paracetamol 500mg)` in `commonMaintenanceMedications` had `isHighRisk: false`. Because `Medication.isHighRisk` delegates to `Medication.isHighRiskDrugName(name)`, Biogesic was always forced into high-risk red styling and mandatory high-risk confirmation dialogs.
   - **Fix:** Removed `'biogesic'`, `'paracetamol'`, and `'acetaminophen'` from `Medication.highRiskKeywords` and `Medication.overdoseWarning` in `lib/models/medication.dart` (while keeping true high-alert anticoagulants `'enoxaparin'` and `'lovenox'`).

4. **Expanded Hydration Tracking (Glass 8/11/12, Bottled, Tumbler)**
   - **Reason:** User requested support for Bottled and Tumbler containers alongside Glass, selectable daily glass goals (`8`, `11`, or `12` glasses), and selectable unit sizes for Bottled (`350 ml`–`1.5 L`) and Tumbler (`500 ml`–`2 L`, mostly in liters).
   - **Changes:**
     - Extended `lib/database/database_helper.dart` with `totalMl` in `daily_hydration` and `getHydrationMl`, `setHydrationMl`, `addHydrationMl`, `getHydrationPreferences`, and `setHydrationPreferences`.
     - Updated `lib/screens/hydration_screen.dart` to track hydration in milliliters, render `HydrationContainerSelector` (`Glass`, `Bottled`, `Tumbler`) and `HydrationUnitSizeSelector`, and adapt the counter, visual indicators, and logging buttons to the active container and unit size.

5. **Method-Per-File Modularization**
   - **Reason:** Followed project rule to slice standalone methods into their own files.
   - **New Standalone Files:**
     - `lib/data/medications/detect_emergency_safety_warning.dart`
     - `lib/data/medications/get_dosage_guide.dart`
     - `lib/data/medications/get_live_medicine_suggestions.dart`
     - `lib/data/medications/validate_medicine_name.dart`
     - `lib/hydration/hydration_container_type.dart`
     - `lib/hydration/format_hydration_volume.dart`
     - `lib/hydration/calculate_hydration_units.dart`
     - `lib/hydration/hydration_container_selector.dart`
     - `lib/hydration/hydration_unit_size_selector.dart`

6. **Tests Updated & Added**
   - Updated `test/widget_test.dart` and `test/database_test.dart` to remove Cetirizine/Inhaler fixtures and assertions.
   - Added `test/medremind_updates_test.dart` covering all 4 requirements.
