import 'package:flutter/material.dart';

import '../domain/metal.dart';

export '../domain/metal.dart';

extension MetalPalette on Metal {
  Color get accent => switch (this) {
        Metal.gold => const Color(0xFFB8892E),
        Metal.silver => const Color(0xFF53647B),
        Metal.platinum => const Color(0xFF3D4D65),
      };

  Color get tint => switch (this) {
        Metal.gold => const Color(0xFFFBF7EE),
        Metal.silver => const Color(0xFFF4F5F7),
        Metal.platinum => const Color(0xFFF0F4F8),
      };
}
