import '../maintenance_medications.dart';

/// Result of non-medicine validation.
class MedicineValidationResult {
  final bool isValid;
  final String? errorMessage;

  const MedicineValidationResult({
    required this.isValid,
    this.errorMessage,
  });
}

/// Comprehensive validator that verifies if an entered medication name is a valid pharmaceutical
/// product, prescription drug, patch, injection, or medical drop, rejecting non-medicines
/// as well as removed/unsupported entries (Cetirizine and Inhalers).
MedicineValidationResult validateMedicineName(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) {
    return const MedicineValidationResult(
      isValid: false,
      errorMessage: 'Please enter a medication name.',
    );
  }

  if (trimmed.length < 2) {
    return const MedicineValidationResult(
      isValid: false,
      errorMessage: 'Medication name is too short. Please enter a valid medicine name.',
    );
  }

  final lower = trimmed.toLowerCase();

  // 0. Explicitly reject removed/unsupported entries (Cetirizine and Inhalers)
  const removedOrUnsupportedKeywords = [
    'cetirizine',
    'zyrtec',
    'inhaler',
    'inhalers',
    'albuterol',
    'ventolin',
    'fluticasone',
    'flovent',
    'budesonide',
    'pulmicort',
  ];

  for (final removed in removedOrUnsupportedKeywords) {
    if (lower.contains(removed)) {
      return MedicineValidationResult(
        isValid: false,
        errorMessage:
            '"$trimmed" is not supported in MedRemind. Cetirizine and inhaler medications have been removed from this app.',
      );
    }
  }

  // 1. List of clear non-medicine keywords (food, electronics, household items, animals, random words)
  const nonMedicineKeywords = [
    'pizza', 'burger', 'apple', 'banana', 'orange', 'fruit', 'vegetable', 'meat', 'chicken',
    'pork', 'fish', 'rice', 'bread', 'pasta', 'cookie', 'cookies', 'candy', 'chocolate',
    'coffee', 'tea', 'juice', 'soda', 'coke', 'beer', 'wine', 'alcohol', 'water bottle',
    'shoes', 'shoe', 'shirt', 'pants', 'jeans', 'hat', 'cap', 'jacket', 'socks', 'sock',
    'phone', 'iphone', 'android', 'laptop', 'computer', 'keyboard', 'mouse', 'monitor',
    'tv', 'television', 'radio', 'camera', 'charger', 'cable', 'battery',
    'chair', 'table', 'desk', 'bed', 'couch', 'sofa', 'door', 'window', 'wall', 'floor',
    'pen', 'pencil', 'paper', 'notebook', 'book', 'bag', 'backpack', 'wallet', 'money',
    'car', 'bicycle', 'bike', 'motorcycle', 'truck', 'bus', 'train', 'plane', 'airplane',
    'dog', 'cat', 'puppy', 'kitten', 'bird', 'horse', 'cow', 'pig', 'animal', 'pet',
    'toy', 'game', 'ball', 'doll', 'card', 'box', 'package', 'key', 'keys', 'watch',
    'asdf', 'qwerty', 'xyz', 'test', 'testing', 'sample', 'fake', 'random', 'nonsense',
    'nothing', 'something', 'anything', 'stuff', 'thing', 'person', 'people', 'human',
  ];

  for (final nonMed in nonMedicineKeywords) {
    final reg = RegExp(r'\b' + RegExp.escape(nonMed) + r'\b');
    if (reg.hasMatch(lower)) {
      return MedicineValidationResult(
        isValid: false,
        errorMessage:
            '"$trimmed" is not recognized as a medicine or pharmaceutical product. MedRemind is exclusively for medications, patches, injections, and medical drops.',
      );
    }
  }

  // 2. Direct match with preset maintenance medications
  for (final preset in commonMaintenanceMedications) {
    final cleanPreset = preset.name.toLowerCase();
    if (lower.contains(cleanPreset.split(' ').first)) {
      return const MedicineValidationResult(isValid: true);
    }
  }

  // 3. Recognized common pharmaceutical drugs & brands list
  const recognizedMedicines = [
    'tylenol', 'advil', 'motrin', 'aleve', 'aspirin', 'paracetamol', 'acetaminophen',
    'ibuprofen', 'naproxen', 'benadryl', 'diphenhydramine',
    'claritin', 'loratadine', 'allegra', 'fexofenadine', 'sudafed', 'pseudoephedrine',
    'mucinex', 'guaifenesin', 'dextromethorphan', 'pepto', 'imodium', 'loperamide',
    'tums', 'omeprazole', 'pantoprazole', 'famotidine', 'ranitidine', 'amlodipine',
    'losartan', 'lisinopril', 'metoprolol', 'atenolol', 'carvedilol', 'atorvastatin',
    'simvastatin', 'rosuvastatin', 'metformin', 'glipizide', 'insulin', 'levothyroxine',
    'synthroid', 'montelukast', 'singulair', 'warfarin',
    'coumadin', 'eliquis', 'apixaban', 'xarelto', 'rivaroxaban', 'pradaxa', 'plavix',
    'clopidogrel', 'gabapentin', 'pregabalin', 'lyrica', 'tramadol', 'oxycodone',
    'hydrocodone', 'codeine', 'morphine', 'fentanyl', 'amoxicillin', 'penicillin',
    'azithromycin', 'ciprofloxacin', 'cipro', 'cephalexin', 'doxycycline', 'augmentin',
    'prednisone', 'prednisolone', 'hydrocortisone', 'latanoprost', 'timolol', 'nicotine',
    'nitroglycerin', 'semaglutide', 'ozempic', 'wegovy', 'mounjaro', 'tirzepatide',
    'digoxin', 'lithium', 'spironolactone', 'furosemide', 'lasix', 'hydrochlorothiazide',
    'hctz', 'duloxetine', 'cymbalta', 'sertraline', 'zoloft', 'fluoxetine', 'prozac',
    'escitalopram', 'lexapro', 'citalopram', 'venlafaxine', 'effexor', 'bupropion',
    'wellbutrin', 'alprazolam', 'xanax', 'lorazepam', 'ativan', 'clonazepam', 'klonopin',
    'diazepam', 'valium', 'zolpidem', 'ambien', 'hydroxyzine', 'vistaril', 'ondansetron',
    'zofran', 'esomeprazole', 'nexium', 'diltiazem', 'verapamil',
    'clonidine', 'potassium', 'vitamin', 'vitamins', 'supplement', 'folic acid',
    'iron', 'ferrous', 'calcium', 'magnesium', 'melatonin', 'zinc', 'multivitamin',
    'probiotic', 'saline', 'heparin', 'enoxaparin', 'lovenox', 'epinephrine', 'epipen',
    'biogesic', 'neozep', 'bioflu', 'alaxan', 'medicol', 'kremil', 'solmux', 'diatabs',
    'decolgen', 'tuseran', 'tempra', 'buscopan', 'gaviscon', 'erceflora', 'enervon',
    'berocca', 'centrum', 'telmisartan', 'valsartan', 'bisoprolol', 'glimepiride',
    'gliclazide', 'sitagliptin', 'empagliflozin', 'jardiance', 'allopurinol', 'febuxostat',
    'carbocisteine', 'mefenamic', 'ponstan', 'dolfenal', 'flanax', 'saridon',
    'robitussin', 'ascorbic', 'omega', 'concor', 'micardis', 'diamicron', 'amaryl',
    'zyloprim', 'norvasc', 'cozaar', 'glucophage', 'lipitor', 'crestor',
  ];

  for (final med in recognizedMedicines) {
    if (lower.contains(med)) {
      return const MedicineValidationResult(isValid: true);
    }
  }

  // 4. Recognized pharmaceutical roots and suffixes (WHO International Nonproprietary Names)
  const pharmaSuffixes = [
    'cillin', 'statin', 'olol', 'pril', 'sartan', 'dipine', 'prazole', 'tidine',
    'floxacin', 'cycline', 'mycin', 'micin', 'asone', 'nide', 'mab', 'nib', 'zole',
    'pam', 'lam', 'ine', 'one', 'ide', 'ate', 'caine', 'dopa', 'drine', 'afil',
    'semide', 'gliptin', 'glitazone', 'gliflozin', 'vir', 'sone', 'thromycin',
    'profen', 'triptan', 'xaban',
  ];

  for (final suffix in pharmaSuffixes) {
    if (lower.contains(suffix)) {
      return const MedicineValidationResult(isValid: true);
    }
  }

  // 5. Recognized medicinal formulation keywords
  const medicalDeliveryKeywords = [
    'tablet', 'tablets', 'capsule', 'capsules', 'pill', 'pills',
    'injection', 'injections', 'patch', 'patches', 'drop', 'drops', 'ointment',
    'cream', 'syrup', 'solution', 'vaccine', 'suspension', 'spray', 'mcg', 'mg',
    'iu', 'units', 'unit', 'eye drops', 'ear drops',
  ];

  for (final keyword in medicalDeliveryKeywords) {
    if (lower.contains(keyword)) {
      return const MedicineValidationResult(isValid: true);
    }
  }

  return MedicineValidationResult(
    isValid: false,
    errorMessage:
        '"$trimmed" is not recognized as a medicine or pharmaceutical product. Please enter a recognized medication name (e.g., Amlodipine, Biogesic, Insulin, Eye Drops).',
  );
}
