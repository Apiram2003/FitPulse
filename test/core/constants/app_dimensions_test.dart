import 'package:fitpulse/core/constants/app_dimensions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Spacing and component dimensions use approved logical pixels', () {
    expect(AppDimensions.space4, 4);
    expect(AppDimensions.space8, 8);
    expect(AppDimensions.space12, 12);
    expect(AppDimensions.space16, 16);
    expect(AppDimensions.space24, 24);
    expect(AppDimensions.space32, 32);
    expect(AppDimensions.space48, 48);
    expect(AppDimensions.screenPadding, 16);
    expect(AppDimensions.cardPadding, 16);
    expect(AppDimensions.cardGap, 12);
    expect(AppDimensions.fieldGap, 16);
    expect(AppDimensions.sectionGap, 24);
    expect(AppDimensions.iconGap, 8);
    expect(AppDimensions.buttonRadius, 12);
    expect(AppDimensions.cardRadius, 16);
    expect(AppDimensions.dialogRadius, 24);
    expect(AppDimensions.smallRadius, 8);
    expect(AppDimensions.minButtonHeight, 48);
    expect(AppDimensions.minTouchTarget, 48);
  });
}
