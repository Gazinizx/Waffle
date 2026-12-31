import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Use the matching category illustration only when a product has no photo.
class DessertArt extends StatelessWidget {
  const DessertArt(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) {
    final lower = name.toLowerCase();
    const categories = {
      'waffle': 'waffle',
      'dondurma': 'dondurma',
      'ekler': 'ekler',
      'pancake': 'pancake',
      'pankek': 'pancake',
      'brownie': 'brownie',
      'browni': 'brownie',
      'milkshake': 'milkshake',
    };
    final key = categories.keys.where(lower.contains).firstOrNull;
    return ExcludeSemantics(
      child: ColoredBox(
        color: const Color(0xFFFFEBEF),
        child: Center(
          child: FractionallySizedBox(
            heightFactor: .76,
            widthFactor: .76,
            child: key == null
                ? const Icon(
                    Icons.cake_rounded,
                    color: Color(0xFFB62651),
                    size: 36,
                  )
                : SvgPicture.asset('assets/desserts/${categories[key]}.svg'),
          ),
        ),
      ),
    );
  }
}
