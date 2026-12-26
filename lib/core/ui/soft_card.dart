import 'package:material_ui/material_ui.dart';
import 'ui.dart';

/// The raised card used across Home.
BoxDecoration softCard([double radius = 20]) => BoxDecoration(
      color: surface,
      border: Border.all(color: inkLine.withValues(alpha: 0.7)),
      borderRadius: BorderRadius.circular(radius),
      boxShadow: const [
        BoxShadow(
            color: Color(0x14000000), blurRadius: 22, offset: Offset(0, 8)),
      ],
    );

/// The warm gradient used for highlights.
const warmGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF5A36), Color(0xFFEC4899), Color(0xFF7C3AED)]);
