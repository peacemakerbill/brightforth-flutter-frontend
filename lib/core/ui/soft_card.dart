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

/// The orange of the logo, used flat wherever something should stand out.
const brandColor = Color(0xFFFF5A36);

/// The quiet band behind a face when there is no cover picture.
final brandWash = brandColor.withValues(alpha: 0.12);
