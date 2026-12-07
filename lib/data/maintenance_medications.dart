/// Clinically validated common maintenance medications, dosage guides,
/// medicine forms (tablets, patches, injections, drops), and safety definitions
/// derived from authoritative medical sources:
/// - World Health Organization (WHO) Model List of Essential Medicines
/// - American Heart Association (AHA) Guidelines
/// - American Diabetes Association (ADA) Standards of Care
/// - Institute for Safe Medication Practices (ISMP) List of High-Alert Medications
/// - US FDA Drug Safety Guidelines
library;

export 'medications/detect_emergency_safety_warning.dart';
export 'medications/get_dosage_guide.dart';
export 'medications/get_live_medicine_suggestions.dart';
export 'medications/validate_medicine_name.dart';

class MaintenanceMedicationPreset {
  final String name;
  final String defaultDosage;
  final String defaultInstructions;
  final String category; // 'Tablet', 'Skin Patch', 'Injection', 'Liquid Drops'
  final String defaultSchedule;
  final bool isHighRisk;
  final String? emergencySafetyInfo;
  final String therapeuticClass;
  final String purpose;
  final String recommendedDosageGuide;

  const MaintenanceMedicationPreset({
    required this.name,
    required this.defaultDosage,
    required this.defaultInstructions,
    this.category = 'Tablet',
    this.defaultSchedule = 'Every 1 Day (08:00 AM)',
    this.isHighRisk = false,
    this.emergencySafetyInfo,
    required this.therapeuticClass,
    required this.purpose,
    required this.recommendedDosageGuide,
  });
}

/// Comprehensive list of common maintenance medications spanning all 4 primary delivery forms:
/// 1. Tablets / Capsules
/// 2. Skin Patches
/// 3. Injections (including High-Risk Insulin)
/// 4. Liquid Drops
const List<MaintenanceMedicationPreset> commonMaintenanceMedications = [
  // -------------------------------------------------------------
  // 1. Primary Cardiovascular & Metabolic (Top Maintenance Presets)
  // -------------------------------------------------------------
  MaintenanceMedicationPreset(
    name: 'Amlodipine (Norvasc)',
    defaultDosage: '5 mg',
    defaultInstructions: 'Take once daily every 1 day in the morning with water. Controls blood pressure.',
    category: 'Tablet',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
    isHighRisk: false,
    therapeuticClass: 'Hypertension / Calcium Channel Blocker',
    purpose: 'For high blood pressure (hypertension) and chest pain',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Recommended starting dose: 5 mg once every 1 day.\n• Maximum dose: 10 mg once daily.\n• For elderly or frail patients, an initial dose of 2.5 mg daily is recommended.',
  ),
  MaintenanceMedicationPreset(
    name: 'Losartan (Cozaar)',
    defaultDosage: '50 mg',
    defaultInstructions: 'Take once daily every 1 day with or without food. Protects kidneys and controls blood pressure.',
    category: 'Tablet',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
    isHighRisk: false,
    therapeuticClass: 'Hypertension / ARB',
    purpose: 'For lowering high blood pressure and protecting kidneys',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Recommended starting dose: 50 mg once every 1 day.\n• Maintenance range: 25–100 mg daily in 1 or 2 doses.',
  ),
  MaintenanceMedicationPreset(
    name: 'Metformin (Glucophage)',
    defaultDosage: '500 mg',
    defaultInstructions: 'Take with meals to prevent stomach upset. Primary type 2 diabetes maintenance.',
    category: 'Tablet',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
    isHighRisk: false,
    therapeuticClass: 'Diabetes / Biguanide',
    purpose: 'For controlling blood sugar in type 2 diabetes',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Recommended starting dose: 500 mg once or twice daily with meals.\n• Titration: Increase by 500 mg weekly up to max 2,000 mg/day.',
  ),

  // -------------------------------------------------------------
  // 2. High-Risk Injections (Insulin & Anticoagulant)
  // -------------------------------------------------------------
  MaintenanceMedicationPreset(
    name: 'Insulin Glargine (Lantus)',
    defaultDosage: '10 Units',
    defaultInstructions: 'Inject subcutaneously once daily at bedtime. Rotate injection sites across the abdomen, thighs, and upper arms.',
    category: 'Injection',
    defaultSchedule: 'Every 1 Day (09:00 PM)',
    isHighRisk: true,
    emergencySafetyInfo: 'CRITICAL HYPOGLYCEMIA RISK: Overdose causes life-threatening hypoglycemia, loss of consciousness, and seizures. Check blood glucose before administering.',
    therapeuticClass: 'Long-Acting Basal Insulin (Diabetes)',
    purpose: 'For all-day blood sugar control in diabetes',
    recommendedDosageGuide: '🔴 HIGH-ALERT DOSAGE GUIDE:\n• Initial basal dose: 10 Units (or 0.1–0.2 units/kg) subcutaneously once daily at bedtime.\n• Always use an insulin syringe marked in UNITS (never measure in mL).\n• Check blood glucose before every injection. Keep fast-acting glucose or glucagon available at all times.',
  ),
  MaintenanceMedicationPreset(
    name: 'Insulin Lispro (Humalog)',
    defaultDosage: '4 Units',
    defaultInstructions: 'Inject subcutaneously within 15 minutes before or immediately after starting a meal.',
    category: 'Injection',
    defaultSchedule: '08:00 AM',
    isHighRisk: true,
    emergencySafetyInfo: 'RAPID HYPOGLYCEMIA RISK: Fast-acting insulin. Overdose causes acute hypoglycemia within minutes. Never inject without eating a meal.',
    therapeuticClass: 'Rapid-Acting Mealtime Insulin',
    purpose: 'For controlling mealtime blood sugar spikes in diabetes',
    recommendedDosageGuide: '🔴 HIGH-ALERT DOSAGE GUIDE:\n• Typical dose: 4–8 Units subcutaneously 15 minutes before meals.\n• Administer only if a meal containing carbohydrates is consumed immediately.\n• Rotate injection sites and verify syringe calibration.',
  ),
  MaintenanceMedicationPreset(
    name: 'Semaglutide (Ozempic)',
    defaultDosage: '0.25 mg',
    defaultInstructions: 'Inject subcutaneously once weekly on the same day each week, any time of day, with or without food.',
    category: 'Injection',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
    isHighRisk: false,
    therapeuticClass: 'GLP-1 Receptor Agonist (Diabetes/Weight)',
    purpose: 'For type 2 diabetes blood sugar and weight management',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Starting dose: 0.25 mg subcutaneously once weekly for 4 weeks.\n• After 4 weeks, maintenance dose is typically increased to 0.5 mg once weekly under medical supervision.',
  ),
  MaintenanceMedicationPreset(
    name: 'Enoxaparin (Lovenox)',
    defaultDosage: '40 mg (0.4 mL)',
    defaultInstructions: 'Deep subcutaneous injection in the abdomen. Do not rub injection site after administration.',
    category: 'Injection',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
    isHighRisk: true,
    emergencySafetyInfo: 'HIGH BLEEDING ALERT: Low molecular weight heparin. Risk of severe internal hemorrhage, hematoma, and spinal bleeding.',
    therapeuticClass: 'Anticoagulant / Low Molecular Weight Heparin',
    purpose: 'For preventing and treating dangerous blood clots (DVT)',
    recommendedDosageGuide: '🔴 HIGH-ALERT DOSAGE GUIDE:\n• DVT Prophylaxis: 40 mg subcutaneously once daily.\n• Administer in the left or right anterolateral and posterolateral abdominal wall.',
  ),

  // -------------------------------------------------------------
  // 3. Common Allergy Medications (Every 1 Day)
  // -------------------------------------------------------------
  MaintenanceMedicationPreset(
    name: 'Benadryl (Diphenhydramine 25mg)',
    defaultDosage: '1-2 Tablets (25-50 mg)',
    defaultInstructions: 'Take every 1 day or every 4-6 hours with water. Causes significant drowsiness. Do not drive or operate machinery.',
    category: 'Tablet',
    defaultSchedule: 'Every 1 Day (09:00 PM)',
    isHighRisk: false,
    therapeuticClass: 'Antihistamine (Allergy & Sleep)',
    purpose: 'For allergies, itching, sneezing, and short-term sleep aid',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Adults & Seniors: 25–50 mg every 1 day (or every 4–6 hours as needed).\n• Maximum daily limit: 300 mg in 24 hours.\n• Take with food or milk if stomach upset occurs.',
  ),

  // -------------------------------------------------------------
  // 4. Skin Patches (Transdermal)
  // -------------------------------------------------------------
  MaintenanceMedicationPreset(
    name: 'Nicotine Patch (NicoDerm CQ)',
    defaultDosage: '21 mg / 24 Hours',
    defaultInstructions: 'Apply 1 patch daily to clean, dry, non-hairy skin on the upper chest or outer arm. Replace every 24 hours.',
    category: 'Skin Patch',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
    isHighRisk: false,
    therapeuticClass: 'Smoking Cessation / Nicotine Replacement',
    purpose: 'For reducing nicotine cravings and helping quit smoking',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Step 1 (>10 cigarettes/day): 21 mg/day for 4–6 weeks.\n• Step 2: 14 mg/day for 2 weeks.\n• Step 3: 7 mg/day for 2 weeks.\n• Rotate application sites daily to prevent skin irritation.',
  ),
  MaintenanceMedicationPreset(
    name: 'Fentanyl Patch (Duragesic)',
    defaultDosage: '25 mcg / Hour',
    defaultInstructions: 'Apply 1 patch every 72 hours to intact, flat skin. Never cut patch. Avoid exposing patch to external heat.',
    category: 'Skin Patch',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
    isHighRisk: true,
    emergencySafetyInfo: 'CRITICAL FATAL OVERDOSE ALERT: Potent opioid patch. Exposure to heating pads, hot water, or fevers increases drug absorption exponentially, causing fatal respiratory arrest.',
    therapeuticClass: 'High-Alert Transdermal Opioid Analgesic',
    purpose: 'For severe, round-the-clock chronic pain relief',
    recommendedDosageGuide: '🔴 HIGH-ALERT DOSAGE GUIDE:\n• Standard initial patch: 25 mcg/hr applied every 72 hours (3 days).\n• Strict warning: Strictly for opioid-tolerant chronic pain only.\n• Never apply direct heat (heating pads, electric blankets, saunas). Fold adhesive sides together when disposing.',
  ),
  MaintenanceMedicationPreset(
    name: 'Nitroglycerin Patch (Nitro-Dur)',
    defaultDosage: '0.2 mg / Hour',
    defaultInstructions: 'Apply 1 patch daily in the morning for 12-14 hours. Remove at bedtime to maintain nitrate-free interval.',
    category: 'Skin Patch',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
    isHighRisk: false,
    therapeuticClass: 'Vasodilator / Angina Prophylaxis',
    purpose: 'For preventing chest pain (angina) in heart conditions',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Recommended starting dose: 0.2–0.4 mg/hr applied for 12–14 hours daily.\n• Crucial: A 10–12 hour patch-free interval (typically overnight) is required to prevent nitrate tolerance.',
  ),

  // -------------------------------------------------------------
  // 5. Liquid Drops (Ophthalmic & Otic)
  // -------------------------------------------------------------
  MaintenanceMedicationPreset(
    name: 'Latanoprost Eye Drops (Xalatan)',
    defaultDosage: '1 Drop (0.005%)',
    defaultInstructions: 'Instill 1 drop into the affected eye(s) once daily in the evening. Compress tear duct for 1 minute.',
    category: 'Liquid Drops',
    defaultSchedule: 'Every 1 Day (09:00 PM)',
    isHighRisk: false,
    therapeuticClass: 'Prostaglandin Analog (Glaucoma / Eye Pressure)',
    purpose: 'For lowering high eye pressure in glaucoma',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Recommended dose: 1 drop into conjunctival sac of affected eye(s) once daily in the evening.\n• Do not exceed once daily administration as more frequent drops decrease IOP-lowering effect.',
  ),
  MaintenanceMedicationPreset(
    name: 'Timolol Eye Drops (Timoptic)',
    defaultDosage: '1 Drop (0.5%)',
    defaultInstructions: 'Instill 1 drop into affected eye(s) once or twice daily. Close eye gently and press tear duct for 1 minute.',
    category: 'Liquid Drops',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
    isHighRisk: false,
    therapeuticClass: 'Beta-Blocker Eye Drops (Glaucoma)',
    purpose: 'For reducing eye pressure in glaucoma and ocular hypertension',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Recommended starting dose: 1 drop of 0.25% or 0.5% in the affected eye(s) once or twice daily.\n• Nasolacrimal occlusion (pressing inner corner of eye) reduces systemic absorption.',
  ),
  MaintenanceMedicationPreset(
    name: 'Artificial Tears Eye Drops',
    defaultDosage: '1-2 Drops',
    defaultInstructions: 'Instill 1-2 drops into affected eye(s) as needed for moisture and lubrication.',
    category: 'Liquid Drops',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
    isHighRisk: false,
    therapeuticClass: 'Ocular Lubricant (Dry Eyes)',
    purpose: 'For soothing dry, irritated, or tired eyes',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Recommended use: 1–2 drops in affected eye(s) 3–4 times daily or as needed.\n• Wait 5 minutes between different ophthalmic preparations.',
  ),

  // -------------------------------------------------------------
  // 6. Additional Maintenance Tablets & High-Risk Medications
  // -------------------------------------------------------------
  MaintenanceMedicationPreset(
    name: 'Atorvastatin (Lipitor)',
    defaultDosage: '20 mg',
    defaultInstructions:
        'Take once daily every 1 day in the evening. Lowers LDL cholesterol.',
    category: 'Tablet',
    defaultSchedule: 'Every 1 Day (08:00 PM)',
    isHighRisk: false,
    therapeuticClass: 'Cholesterol / Statin',
    purpose: 'For lowering bad cholesterol (LDL) and heart protection',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Recommended starting dose: 10–20 mg once daily.\n• Maintenance range: 10–80 mg once daily at bedtime.',
  ),
  MaintenanceMedicationPreset(
    name: 'Levothyroxine (Synthroid)',
    defaultDosage: '50 mcg',
    defaultInstructions: 'Take once every 1 day on an empty stomach with water, 30-60 minutes before breakfast.',
    category: 'Tablet',
    defaultSchedule: 'Every 1 Day (07:00 AM)',
    isHighRisk: false,
    therapeuticClass: 'Thyroid Hormone',
    purpose: 'For treating underactive thyroid (hypothyroidism)',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Starting dose: 25–50 mcg daily, titrated by 12.5–25 mcg increments every 6–8 weeks based on TSH lab levels.\n• Take with a full glass of water 30–60 minutes prior to eating.',
  ),
  MaintenanceMedicationPreset(
    name: 'Warfarin (Coumadin)',
    defaultDosage: '2 mg',
    defaultInstructions: 'Take once daily in evening. Strictly adhere to schedule and routine INR blood tests.',
    category: 'Tablet',
    defaultSchedule: 'Every 1 Day (06:00 PM)',
    isHighRisk: true,
    emergencySafetyInfo: 'HIGH OVERDOSE BLEEDING RISK: Narrow therapeutic index. Risk of severe internal hemorrhage. Seek emergency care immediately if double-dosed.',
    therapeuticClass: 'High-Alert Anticoagulant',
    purpose: 'For preventing blood clots, strokes, and heart valve clots',
    recommendedDosageGuide: '🔴 HIGH-ALERT DOSAGE GUIDE:\n• Initial dose: 2–5 mg once daily, individualized to maintain target INR (typically 2.0–3.0).\n• Strictly take at the exact same time every evening. Never take an extra dose if missed.',
  ),
  MaintenanceMedicationPreset(
    name: 'Painkillers (Tramadol 50mg)',
    defaultDosage: '1 Capsule (50 mg)',
    defaultInstructions: 'Take as strictly prescribed. Never crush or double-dose under any circumstances.',
    category: 'Tablet',
    defaultSchedule: 'Every 8 Hours',
    isHighRisk: true,
    emergencySafetyInfo: 'STRICT OVERDOSE WARNING: High risk of severe respiratory depression, seizures, and fatal overdose. Never exceed prescribed dose.',
    therapeuticClass: 'High-Alert Opioid Analgesic',
    purpose: 'For moderate to severe acute or post-surgical pain',
    recommendedDosageGuide: '🔴 HIGH-ALERT DOSAGE GUIDE:\n• Recommended dose: 50–100 mg every 4–6 hours as needed for acute pain.\n• Maximum daily limit: 400 mg in 24 hours (300 mg for elderly patients).',
  ),
  MaintenanceMedicationPreset(
    name: 'Paracetamol (Acetaminophen 500mg)',
    defaultDosage: '1-2 Tablets (500-1000 mg)',
    defaultInstructions: 'Take every 4-6 hours with water. Do not exceed 4,000 mg within a 24-hour period.',
    category: 'Tablet',
    defaultSchedule: 'Every 6 Hours',
    isHighRisk: false,
    therapeuticClass: 'Analgesic / Antipyretic',
    purpose: 'For headaches, fever, and mild to moderate pain',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Recommended dose: 500–1000 mg every 4–6 hours.\n• Absolute maximum limit: 4,000 mg (8 tablets of 500mg) within any 24-hour window.',
  ),

  // -------------------------------------------------------------
  // 7. Popular Maintenance, OTC, Pain, Cold & Vitamin Medicines
  // -------------------------------------------------------------
  MaintenanceMedicationPreset(
    name: 'Biogesic (Paracetamol 500mg)',
    defaultDosage: '500 mg (1 Tablet)',
    defaultInstructions: 'Take 1 to 2 tablets every 4 to 6 hours as needed for fever or headache, with or without food.',
    category: 'Tablet',
    defaultSchedule: 'Every 4 Hours',
    isHighRisk: false,
    therapeuticClass: 'Pain Relief & Fever Reducer (Paracetamol)',
    purpose: 'For headaches, fever, and mild to moderate body pain',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Adults & 12+ yrs: 1–2 tablets (500–1000 mg) every 4 to 6 hours as needed.\n• Maximum limit: 8 tablets (4,000 mg) in 24 hours.',
  ),
  MaintenanceMedicationPreset(
    name: 'Neozep Forte',
    defaultDosage: '1 Tablet',
    defaultInstructions: 'Take 1 tablet every 6 hours for clogged nose, sneezing, and headache. May cause drowsiness.',
    category: 'Tablet',
    defaultSchedule: 'Every 6 Hours',
    isHighRisk: false,
    therapeuticClass: 'Decongestant / Cold & Sinus Relief',
    purpose: 'For clogged nose, sneezing, runny nose, and cold headaches',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Adults: 1 tablet every 6 hours.\n• Caution: Contains phenylephrine and chlorphenamine (avoid combining with other paracetamol/cold medicines).',
  ),
  MaintenanceMedicationPreset(
    name: 'Bioflu',
    defaultDosage: '1 Tablet',
    defaultInstructions: 'Take 1 tablet every 6 hours for fever, body aches, cough, and flu symptoms.',
    category: 'Tablet',
    defaultSchedule: 'Every 6 Hours',
    isHighRisk: false,
    therapeuticClass: 'Multi-Symptom Flu Relief',
    purpose:
        'For flu symptoms including fever, body aches, cough, and clogged nose',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Adults: 1 tablet every 6 hours after meals.\n• Do not take together with Biogesic or other paracetamol products.',
  ),
  MaintenanceMedicationPreset(
    name: 'Alaxan FR (Ibuprofen + Paracetamol)',
    defaultDosage: '1 Capsule',
    defaultInstructions: 'Take 1 capsule every 6 hours with food for muscle pain, tension headache, or body aches.',
    category: 'Tablet',
    defaultSchedule: 'Every 6 Hours',
    isHighRisk: false,
    therapeuticClass: 'Dual Analgesic / Anti-Inflammatory',
    purpose: 'For muscle aches, tension headaches, joint pain, and body pain',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Adults: 1 capsule every 6 hours as needed, taken after meals.\n• Avoid on an empty stomach to prevent gastric irritation.',
  ),
  MaintenanceMedicationPreset(
    name: 'Medicol Advance (Ibuprofen 200mg)',
    defaultDosage: '200 mg (1 Softgel)',
    defaultInstructions: 'Take 1 softgel every 4-6 hours with food or milk for headache, toothache, or fever.',
    category: 'Tablet',
    defaultSchedule: 'Every 6 Hours',
    isHighRisk: false,
    therapeuticClass: 'NSAID / Fast Pain Relief',
    purpose: 'For headaches, toothaches, fever, and body pain',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Adults: 1–2 softgels (200–400 mg) every 4–6 hours after food.\n• Maximum OTC limit: 1,200 mg per day.',
  ),
  MaintenanceMedicationPreset(
    name: 'Solmux (Carbocisteine 500mg)',
    defaultDosage: '500 mg (1 Capsule)',
    defaultInstructions: 'Take 1 capsule every 8 hours with water to loosen phlegm and ease productive cough.',
    category: 'Tablet',
    defaultSchedule: 'Every 8 Hours',
    isHighRisk: false,
    therapeuticClass: 'Mucolytic / Phlegm Cough Relief',
    purpose: 'For loosening thick phlegm and easing wet cough',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Adults: 1 capsule (500 mg) every 8 hours.\n• Drink plenty of water throughout the day to help thin mucus.',
  ),
  MaintenanceMedicationPreset(
    name: 'Kremil-S (Antacid + Simeticone)',
    defaultDosage: '1-2 Tablets',
    defaultInstructions: 'Chew 1-2 tablets 1 hour after meals and at bedtime for hyperacidity, heartburn, or gas.',
    category: 'Tablet',
    defaultSchedule: 'Every 8 Hours',
    isHighRisk: false,
    therapeuticClass: 'Antacid / Acid & Gas Relief',
    purpose: 'For hyperacidity, heartburn, sour stomach, and gas relief',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Chew thoroughly before swallowing: 1–2 tablets 1 hour after meals or when symptoms appear.\n• Leave 2 hours apart from other maintenance tablets.',
  ),
  MaintenanceMedicationPreset(
    name: 'Diatabs (Loperamide 2mg)',
    defaultDosage: '2 mg (1 Capsule)',
    defaultInstructions: 'Take 2 capsules initially, then 1 capsule after each loose stool. Hydrate well with water.',
    category: 'Tablet',
    defaultSchedule: 'Every 6 Hours',
    isHighRisk: false,
    therapeuticClass: 'Antidiarrheal',
    purpose: 'For quick relief of acute diarrhea and loose stools',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Initial dose: 2 capsules (4 mg), followed by 1 capsule (2 mg) after each loose bowel movement.\n• Maximum: 8 capsules (16 mg) in 24 hours.',
  ),
  MaintenanceMedicationPreset(
    name: 'Clopidogrel (Plavix 75mg)',
    defaultDosage: '75 mg',
    defaultInstructions: 'Take once daily every 1 day with or without food. Prevents blood clots and protects heart/brain.',
    category: 'Tablet',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
    isHighRisk: false,
    therapeuticClass: 'Antiplatelet / Heart & Stroke Maintenance',
    purpose: 'For preventing blood clots, heart attacks, and strokes',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Standard maintenance: 75 mg once daily at the same time every day.\n• Do not stop taking without consulting your cardiologist.',
  ),
  MaintenanceMedicationPreset(
    name: 'Telmisartan (Micardis 40mg)',
    defaultDosage: '40 mg',
    defaultInstructions: 'Take once daily every 1 day in the morning with water for blood pressure maintenance.',
    category: 'Tablet',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
    isHighRisk: false,
    therapeuticClass: 'Hypertension / ARB Maintenance',
    purpose: 'For daily high blood pressure control and heart protection',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Recommended starting/maintenance dose: 40 mg once daily (range 20–80 mg daily).\n• Keep tablets in blister pack until right before taking.',
  ),
  MaintenanceMedicationPreset(
    name: 'Bisoprolol (Concor 5mg)',
    defaultDosage: '5 mg',
    defaultInstructions: 'Take once daily every 1 day in the morning with or after breakfast. Controls heart rate and BP.',
    category: 'Tablet',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
    isHighRisk: false,
    therapeuticClass: 'Cardioselective Beta-Blocker',
    purpose: 'For controlling high blood pressure and heart rate',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Typical starting/maintenance dose: 2.5–5 mg once daily in the morning (max 10–20 mg).\n• Never stop abruptly without doctor guidance.',
  ),
  MaintenanceMedicationPreset(
    name: 'Glimepiride (Amaryl 2mg)',
    defaultDosage: '2 mg',
    defaultInstructions: 'Take once daily with breakfast or the first main meal to control blood sugar.',
    category: 'Tablet',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
    isHighRisk: false,
    therapeuticClass: 'Diabetes / Sulfonylurea Maintenance',
    purpose: 'For lowering blood sugar in type 2 diabetes',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Initial dose: 1–2 mg once daily with breakfast.\n• Maintenance range: 1–4 mg daily (max 8 mg). Always eat a meal right after taking.',
  ),
  MaintenanceMedicationPreset(
    name: 'Gliclazide (Diamicron 30mg)',
    defaultDosage: '30 mg',
    defaultInstructions: 'Swallow whole once daily with breakfast. Do not crush or chew modified-release tablets.',
    category: 'Tablet',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
    isHighRisk: false,
    therapeuticClass: 'Diabetes / Modified-Release Sulfonylurea',
    purpose: 'For steady blood sugar control in type 2 diabetes',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Starting dose: 30 mg once daily with breakfast.\n• Maintenance range: 30–120 mg once daily with breakfast.',
  ),
  MaintenanceMedicationPreset(
    name: 'Montelukast (Singulair 10mg)',
    defaultDosage: '10 mg',
    defaultInstructions: 'Take 1 tablet once daily in the evening for asthma and allergic rhinitis prevention.',
    category: 'Tablet',
    defaultSchedule: 'Every 1 Day (08:00 PM)',
    isHighRisk: false,
    therapeuticClass: 'Leukotriene Receptor Antagonist (Asthma/Allergy)',
    purpose:
        'For daily prevention of allergic rhinitis and breathing flare-ups',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Adults & 15+ yrs: 10 mg once daily in the evening.\n• Use consistently every day; not for sudden acute attacks.',
  ),
  MaintenanceMedicationPreset(
    name: 'Allopurinol (Zyloprim 100mg)',
    defaultDosage: '100 mg',
    defaultInstructions: 'Take once daily after meals with a full glass of water to lower uric acid and prevent gout.',
    category: 'Tablet',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
    isHighRisk: false,
    therapeuticClass: 'Xanthine Oxidase Inhibitor / Gout Maintenance',
    purpose: 'For lowering uric acid and preventing gout attacks',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Starting dose: 100 mg once daily after food, titrated per serum uric acid levels (typical 100–300 mg/day).\n• Drink plenty of water daily.',
  ),
  MaintenanceMedicationPreset(
    name: 'Vitamin C (Ascorbic Acid 500mg)',
    defaultDosage: '500 mg',
    defaultInstructions: 'Take 1 tablet once daily with or after a meal for daily immunity support.',
    category: 'Tablet',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
    isHighRisk: false,
    therapeuticClass: 'Vitamin Supplement / Immunity',
    purpose: 'For daily immune system support and vitamin C supplementation',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Daily maintenance: 500 mg once daily with water.\n• Taking with food reduces mild stomach acidity.',
  ),
  MaintenanceMedicationPreset(
    name: 'Calcium + Vitamin D3',
    defaultDosage: '500 mg / 400 IU',
    defaultInstructions: 'Take once daily with meals to support bone health and calcium absorption.',
    category: 'Tablet',
    defaultSchedule: 'Every 1 Day (12:00 PM)',
    isHighRisk: false,
    therapeuticClass: 'Bone Health Supplement',
    purpose: 'For strengthening bones and supporting calcium absorption',
    recommendedDosageGuide: 'DOSAGE GUIDE:\n• Standard maintenance: 1 tablet once or twice daily with food.\n• Take at least 2 hours apart from thyroid or iron tablets.',
  ),
];

/// Represents a structured medicine suggestion for real-time live predictive typing.
class MedicineSuggestion {
  final String name;
  final String category; // 'Tablet', 'Skin Patch', 'Injection', 'Liquid Drops'
  final String? defaultDosage;
  final String? defaultInstructions;
  final bool isHighRisk;
  final String? emergencySafetyInfo;
  final String? defaultSchedule;
  final String? subtitle;
  final String? purpose;

  const MedicineSuggestion({
    required this.name,
    this.category = 'Tablet',
    this.defaultDosage,
    this.defaultInstructions,
    this.isHighRisk = false,
    this.emergencySafetyInfo,
    this.defaultSchedule,
    this.subtitle,
    this.purpose,
  });
}

/// Supplementary clinical medication library providing suggestions for common OTC and Rx drugs.
const List<MedicineSuggestion> extendedMedicineLibrary = [
  MedicineSuggestion(
    name: 'Aspirin Low-Dose (81mg)',
    category: 'Tablet',
    defaultDosage: '81 mg',
    defaultInstructions:
        'Take once daily with food. Cardiovascular protection.',
    subtitle: 'Cardiovascular / Antiplatelet',
    purpose: 'For heart attack and stroke prevention',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
  ),
  MedicineSuggestion(
    name: 'Ibuprofen (Advil / Motrin 400mg)',
    category: 'Tablet',
    defaultDosage: '400 mg',
    defaultInstructions:
        'Take with food or milk to prevent stomach irritation.',
    subtitle: 'NSAID / Pain & Inflammation',
    purpose: 'For headaches, body aches, swelling, and fever',
    defaultSchedule: 'Every 6 Hours',
  ),
  MedicineSuggestion(
    name: 'Tylenol (Acetaminophen 500mg)',
    category: 'Tablet',
    defaultDosage: '500 mg',
    defaultInstructions:
        'Take every 4-6 hours. Do not exceed 4,000 mg in 24 hours.',
    subtitle: 'Analgesic / Fever Reducer',
    purpose: 'For headaches, fever, and mild pain',
    defaultSchedule: 'Every 6 Hours',
  ),
  MedicineSuggestion(
    name: 'Amoxicillin (500mg)',
    category: 'Tablet',
    defaultDosage: '500 mg',
    defaultInstructions:
        'Take every 8 hours with water until course is completed.',
    subtitle: 'Antibiotic / Penicillin',
    purpose: 'For treating bacterial infections',
    defaultSchedule: 'Every 8 Hours',
  ),
  MedicineSuggestion(
    name: 'Azithromycin (Z-Pak 250mg)',
    category: 'Tablet',
    defaultDosage: '250 mg',
    defaultInstructions:
        'Take 2 tablets on day 1, then 1 tablet daily for 4 days.',
    subtitle: 'Antibiotic / Macrolide',
    purpose: 'For treating bacterial respiratory and ear infections',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
  ),
  MedicineSuggestion(
    name: 'Ciprofloxacin (Cipro 500mg)',
    category: 'Tablet',
    defaultDosage: '500 mg',
    defaultInstructions: 'Take every 12 hours with plenty of fluids.',
    subtitle: 'Antibiotic / Fluoroquinolone',
    purpose: 'For treating urinary tract and bacterial infections',
    defaultSchedule: 'Every 12 Hours',
  ),
  MedicineSuggestion(
    name: 'Cephalexin (Keflex 500mg)',
    category: 'Tablet',
    defaultDosage: '500 mg',
    defaultInstructions: 'Take every 6 hours with or without meals.',
    subtitle: 'Antibiotic / Cephalosporin',
    purpose: 'For treating skin and respiratory bacterial infections',
    defaultSchedule: 'Every 6 Hours',
  ),
  MedicineSuggestion(
    name: 'Doxycycline (100mg)',
    category: 'Tablet',
    defaultDosage: '100 mg',
    defaultInstructions:
        'Take with a full glass of water. Do not lie down for 30 minutes.',
    subtitle: 'Antibiotic / Tetracycline',
    purpose: 'For treating bacterial infections',
    defaultSchedule: 'Every 12 Hours',
  ),
  MedicineSuggestion(
    name: 'Gabapentin (Neurontin 300mg)',
    category: 'Tablet',
    defaultDosage: '300 mg',
    defaultInstructions: 'Take with water as prescribed for nerve pain.',
    subtitle: 'Neuropathic Pain / Anticonvulsant',
    purpose: 'For relieving nerve pain and managing seizures',
    defaultSchedule: 'Every 8 Hours',
  ),
  MedicineSuggestion(
    name: 'Lisinopril (Zestril 10mg)',
    category: 'Tablet',
    defaultDosage: '10 mg',
    defaultInstructions:
        'Take once daily in morning. Report persistent dry cough.',
    subtitle: 'ACE Inhibitor / Blood Pressure',
    purpose: 'For lowering high blood pressure and protecting the heart',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
  ),
  MedicineSuggestion(
    name: 'Metoprolol (Lopressor 50mg)',
    category: 'Tablet',
    defaultDosage: '50 mg',
    defaultInstructions: 'Take with or immediately following a meal.',
    subtitle: 'Beta-Blocker / Heart Rate',
    purpose: 'For controlling high blood pressure and heart rhythm',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
  ),
  MedicineSuggestion(
    name: 'Omeprazole (Prilosec 20mg)',
    category: 'Tablet',
    defaultDosage: '20 mg',
    defaultInstructions: 'Take 30-60 minutes before breakfast with water.',
    subtitle: 'Proton Pump Inhibitor / Acid Reflux',
    purpose: 'For acid reflux, heartburn, and stomach ulcers',
    defaultSchedule: 'Every 1 Day (07:30 AM)',
  ),
  MedicineSuggestion(
    name: 'Pantoprazole (Protonix 40mg)',
    category: 'Tablet',
    defaultDosage: '40 mg',
    defaultInstructions: 'Take once daily before breakfast.',
    subtitle: 'PPI / Gastrointestinal',
    purpose: 'For reducing stomach acid and healing acid reflux',
    defaultSchedule: 'Every 1 Day (07:30 AM)',
  ),
  MedicineSuggestion(
    name: 'Simvastatin (Zocor 20mg)',
    category: 'Tablet',
    defaultDosage: '20 mg',
    defaultInstructions: 'Take once daily in evening at bedtime.',
    subtitle: 'Statin / Cholesterol',
    purpose: 'For lowering cholesterol and reducing heart disease risk',
    defaultSchedule: 'Every 1 Day (08:00 PM)',
  ),
  MedicineSuggestion(
    name: 'Rosuvastatin (Crestor 10mg)',
    category: 'Tablet',
    defaultDosage: '10 mg',
    defaultInstructions:
        'Take once daily at any time of day with or without food.',
    subtitle: 'Statin / Cholesterol',
    purpose: 'For lowering LDL cholesterol and triglycerides',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
  ),
  MedicineSuggestion(
    name: 'Hydrochlorothiazide (HCTZ 25mg)',
    category: 'Tablet',
    defaultDosage: '25 mg',
    defaultInstructions:
        'Take once daily in the morning to prevent nighttime urination.',
    subtitle: 'Thiazide Diuretic / Blood Pressure',
    purpose: 'For lowering blood pressure and reducing fluid retention',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
  ),
  MedicineSuggestion(
    name: 'Furosemide (Lasix 20mg)',
    category: 'Tablet',
    defaultDosage: '20 mg',
    defaultInstructions:
        'Take in the morning with water. Monitor fluid intake.',
    subtitle: 'Loop Diuretic / Edema',
    purpose: 'For reducing excess fluid swelling (edema) and blood pressure',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
  ),
  MedicineSuggestion(
    name: 'Prednisone (Deltasone 10mg)',
    category: 'Tablet',
    defaultDosage: '10 mg',
    defaultInstructions: 'Take with food or breakfast in the morning.',
    subtitle: 'Corticosteroid / Anti-inflammatory',
    purpose: 'For reducing severe inflammation and allergic reactions',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
  ),
  MedicineSuggestion(
    name: 'Loratadine (Claritin 10mg)',
    category: 'Tablet',
    defaultDosage: '10 mg',
    defaultInstructions:
        'Take once daily with water. Non-drowsy allergy relief.',
    subtitle: 'Antihistamine / Allergy',
    purpose: 'For non-drowsy relief of sneezing, runny nose, and allergies',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
  ),
  MedicineSuggestion(
    name: 'Fexofenadine (Allegra 180mg)',
    category: 'Tablet',
    defaultDosage: '180 mg',
    defaultInstructions: 'Take once daily with water. Avoid fruit juices.',
    subtitle: 'Antihistamine / Allergy',
    purpose: 'For seasonal allergies and hives without drowsiness',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
  ),
  MedicineSuggestion(
    name: 'EpiPen (Epinephrine 0.3mg)',
    category: 'Injection',
    defaultDosage: '0.3 mg',
    defaultInstructions: 'Inject into outer thigh during acute anaphylaxis. Call 911 immediately.',
    subtitle: 'Emergency Auto-Injector / Anaphylaxis',
    purpose: 'For emergency treatment of severe allergic reactions',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
  ),
  MedicineSuggestion(
    name: 'Decolgen Forte',
    category: 'Tablet',
    defaultDosage: '1 Tablet',
    defaultInstructions: 'Take 1 tablet every 6 hours for nasal congestion, headache, and fever.',
    subtitle: 'Decongestant & Analgesic',
    purpose: 'For clogged nose, sinus headache, and fever',
    defaultSchedule: 'Every 6 Hours',
  ),
  MedicineSuggestion(
    name: 'Tuseran Forte',
    category: 'Tablet',
    defaultDosage: '1 Capsule',
    defaultInstructions: 'Take 1 capsule every 6 hours for dry cough, clogged nose, and body aches.',
    subtitle: 'Cough & Cold Relief',
    purpose: 'For dry cough, clogged nose, and cold body aches',
    defaultSchedule: 'Every 6 Hours',
  ),
  MedicineSuggestion(
    name: 'Buscopan (Hyoscine 10mg)',
    category: 'Tablet',
    defaultDosage: '10 mg',
    defaultInstructions: 'Take 1-2 tablets up to 3-4 times daily with water for abdominal cramps.',
    subtitle: 'Antispasmodic / Stomach Cramps',
    purpose: 'For stomach cramps and abdominal spasms',
    defaultSchedule: 'Every 8 Hours',
  ),
  MedicineSuggestion(
    name: 'Gaviscon (Alginate Antacid)',
    category: 'Liquid Drops',
    defaultDosage: '10 ml (1 Sachet)',
    defaultInstructions:
        'Take after meals and at bedtime for acid reflux and heartburn relief.',
    subtitle: 'Reflux Suppressant / Heartburn',
    purpose: 'For heartburn, acid reflux, and indigestion',
    defaultSchedule: 'Every 8 Hours',
  ),
  MedicineSuggestion(
    name: 'Erceflora (Bacillus clausii)',
    category: 'Liquid Drops',
    defaultDosage: '1 Vial (5 ml)',
    defaultInstructions: 'Shake vial well and drink directly once or twice daily for gut flora balance.',
    subtitle: 'Probiotic / Digestive Care',
    purpose: 'For restoring healthy gut bacteria and diarrhea recovery',
    defaultSchedule: 'Every 12 Hours',
  ),
  MedicineSuggestion(
    name: 'Mefenamic Acid (Ponstan / Dolfenal 500mg)',
    category: 'Tablet',
    defaultDosage: '500 mg',
    defaultInstructions: 'Take 1 tablet every 8 hours with food for short-term pain or toothache.',
    subtitle: 'NSAID / Acute Pain Relief',
    purpose: 'For toothaches, menstrual cramps, and short-term pain',
    defaultSchedule: 'Every 8 Hours',
  ),
  MedicineSuggestion(
    name: 'Tempra (Paracetamol 500mg)',
    category: 'Tablet',
    defaultDosage: '500 mg',
    defaultInstructions:
        'Take every 4-6 hours with water as needed for fever or mild pain.',
    subtitle: 'Analgesic / Fever Reducer',
    purpose: 'For fever, headaches, and mild pain',
    defaultSchedule: 'Every 6 Hours',
  ),
  MedicineSuggestion(
    name: 'Enervon / Multivitamins',
    category: 'Tablet',
    defaultDosage: '1 Tablet',
    defaultInstructions: 'Take 1 tablet once daily after breakfast for energy and nutritional support.',
    subtitle: 'Multivitamin + B-Complex Supplement',
    purpose: 'For daily energy, immunity, and vitamin B-complex support',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
  ),
  MedicineSuggestion(
    name: 'Empagliflozin (Jardiance 10mg)',
    category: 'Tablet',
    defaultDosage: '10 mg',
    defaultInstructions: 'Take once daily in the morning with or without food. Stay well hydrated.',
    subtitle: 'SGLT2 Inhibitor / Diabetes & Heart',
    purpose: 'For type 2 diabetes blood sugar control and heart protection',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
  ),
  MedicineSuggestion(
    name: 'Sitagliptin (Januvia 100mg)',
    category: 'Tablet',
    defaultDosage: '100 mg',
    defaultInstructions:
        'Take once daily at the same time each day, with or without meals.',
    subtitle: 'DPP-4 Inhibitor / Diabetes Maintenance',
    purpose: 'For daily blood sugar control in type 2 diabetes',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
  ),
  MedicineSuggestion(
    name: 'Febuxostat (40mg)',
    category: 'Tablet',
    defaultDosage: '40 mg',
    defaultInstructions: 'Take once daily with water regardless of meals to manage gout and uric acid.',
    subtitle: 'Uric Acid Lowering / Gout',
    purpose: 'For lowering high uric acid and preventing gout flares',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
  ),
  MedicineSuggestion(
    name: 'Valsartan (Diovan 80mg)',
    category: 'Tablet',
    defaultDosage: '80 mg',
    defaultInstructions: 'Take once daily at the same time every day for blood pressure maintenance.',
    subtitle: 'Hypertension / ARB Maintenance',
    purpose: 'For lowering high blood pressure and protecting the heart',
    defaultSchedule: 'Every 1 Day (08:00 AM)',
  ),
];
