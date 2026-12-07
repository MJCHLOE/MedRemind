/// Standard glass size in milliliters.
const int kGlassSizeMl = 250;

/// Supported daily glass goal options.
const List<int> kGlassTargetOptions = [8, 11, 12];

/// Supported bottled water unit sizes in milliliters.
const List<int> kBottleSizeOptionsMl = [350, 500, 750, 1000, 1500];

/// Supported tumbler unit sizes in milliliters (predominantly in liters).
const List<int> kTumblerSizeOptionsMl = [500, 750, 1000, 1200, 1500, 2000];

/// Container types supported by the Hydration tracker.
enum HydrationContainerType {
  glass,
  bottle,
  tumbler;

  /// Key persisted in SQLite `app_settings`.
  String get storageKey {
    switch (this) {
      case HydrationContainerType.glass:
        return 'glass';
      case HydrationContainerType.bottle:
        return 'bottle';
      case HydrationContainerType.tumbler:
        return 'tumbler';
    }
  }

  /// Human-readable singular label.
  String get label {
    switch (this) {
      case HydrationContainerType.glass:
        return 'Glass';
      case HydrationContainerType.bottle:
        return 'Bottled';
      case HydrationContainerType.tumbler:
        return 'Tumbler';
    }
  }

  /// Human-readable plural unit label.
  String get pluralLabel {
    switch (this) {
      case HydrationContainerType.glass:
        return 'glasses';
      case HydrationContainerType.bottle:
        return 'bottles';
      case HydrationContainerType.tumbler:
        return 'tumblers';
    }
  }

  /// Parses a stored key back into [HydrationContainerType], defaulting to [glass].
  static HydrationContainerType fromStorageKey(String? key) {
    switch (key) {
      case 'bottle':
        return HydrationContainerType.bottle;
      case 'tumbler':
        return HydrationContainerType.tumbler;
      case 'glass':
      default:
        return HydrationContainerType.glass;
    }
  }
}
