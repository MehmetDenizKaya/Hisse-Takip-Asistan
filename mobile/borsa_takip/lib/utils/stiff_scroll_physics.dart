import 'package:flutter/material.dart';
import 'dart:math' as math;

class StiffBouncingScrollPhysics extends BouncingScrollPhysics {
  const StiffBouncingScrollPhysics({super.parent});

  @override
  StiffBouncingScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return StiffBouncingScrollPhysics(parent: buildParent(ancestor));
  }

  @override
  double frictionFactor(double overscrollFraction) {
    return 0.05 * math.pow(1 - overscrollFraction, 2);
  }
}
