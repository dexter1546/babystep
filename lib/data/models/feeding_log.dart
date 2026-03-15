import 'package:equatable/equatable.dart';

enum FeedingType { breastfeeding, bottle, babyFood }

enum BreastSide { left, right, both }

enum BottleContent { breastMilk, formula }

enum BabyFoodType {
  vegetablePuree,
  fruitPuree,
  grainPuree,
  meatPuree,
  yogurt,
  soup,
  blw,
  other,
}

extension BabyFoodTypeLabel on BabyFoodType {
  String get label => switch (this) {
        BabyFoodType.vegetablePuree => 'Veggie purée',
        BabyFoodType.fruitPuree => 'Fruit purée',
        BabyFoodType.grainPuree => 'Grain purée',
        BabyFoodType.meatPuree => 'Meat purée',
        BabyFoodType.yogurt => 'Yogurt',
        BabyFoodType.soup => 'Soup',
        BabyFoodType.blw => 'BLW / Finger food',
        BabyFoodType.other => 'Other',
      };

  String get emoji => switch (this) {
        BabyFoodType.vegetablePuree => '🥕',
        BabyFoodType.fruitPuree => '🍎',
        BabyFoodType.grainPuree => '🌾',
        BabyFoodType.meatPuree => '🍖',
        BabyFoodType.yogurt => '🫙',
        BabyFoodType.soup => '🍲',
        BabyFoodType.blw => '🥦',
        BabyFoodType.other => '🍽️',
      };
}

class FeedingLog extends Equatable {
  final String id;
  final DateTime timestamp;
  final FeedingType type;

  // Breastfeeding
  final BreastSide? breastSide;
  final int? durationSeconds;

  // Bottle
  final int? bottleMl;
  final BottleContent? bottleContent;
  final int? waterMl;   // formula only
  final int? scoops;    // formula only

  // Baby food
  final BabyFoodType? foodType;
  final int? foodGrams;

  const FeedingLog({
    required this.id,
    required this.timestamp,
    required this.type,
    this.breastSide,
    this.durationSeconds,
    this.bottleMl,
    this.bottleContent,
    this.waterMl,
    this.scoops,
    this.foodType,
    this.foodGrams,
  });

  String get summary => switch (type) {
        FeedingType.breastfeeding => '$_sideLabel · $_durationLabel',
        FeedingType.bottle => _bottleSummary,
        FeedingType.babyFood => '${foodType?.label ?? ""} · ${foodGrams ?? 0} g',
      };

  String get _bottleSummary {
    final content = bottleContent == BottleContent.breastMilk ? 'Breast milk' : 'Formula';
    if (bottleContent == BottleContent.formula && scoops != null) {
      return '${bottleMl ?? 0} ml · $content · $scoops scoops';
    }
    return '${bottleMl ?? 0} ml · $content';
  }

  String get _sideLabel => switch (breastSide) {
        BreastSide.left => 'Left',
        BreastSide.right => 'Right',
        BreastSide.both => 'Both',
        null => '',
      };

  String get _durationLabel {
    final s = durationSeconds ?? 0;
    if (s < 60) return '${s}s';
    final m = s ~/ 60;
    final rem = s % 60;
    return rem > 0 ? '${m}m ${rem}s' : '$m min';
  }

  @override
  List<Object?> get props => [
        id, timestamp, type, breastSide, durationSeconds,
        bottleMl, bottleContent, waterMl, scoops,
        foodType, foodGrams,
      ];
}
