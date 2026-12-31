import 'package:material_ui/material_ui.dart';

/// A consistent heading for decisions and short forms. Keep the icon beside
/// the title to leave vertical space for keyboards on compact phones.
class DialogHeading extends StatelessWidget {
  const DialogHeading(this.icon, this.title, {super.key, this.caution = false});

  final IconData icon;
  final Widget title;
  final bool caution;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          color: caution ? const Color(0xFFFFEAE2) : const Color(0xFFFFE5EE),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(
            icon,
            size: 22,
            color: caution ? const Color(0xFFA33520) : const Color(0xFFAB204C),
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(child: title),
    ],
  );
}

class PageNotice extends StatelessWidget {
  const PageNotice({
    required this.icon,
    required this.title,
    required this.body,
    this.action,
    super.key,
  });

  final IconData icon;
  final String title, body;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      gradient: const LinearGradient(
                        colors: [Color(0xFFBE2C58), Color(0xFF77213E)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x2477213E),
                          offset: Offset(0, 6),
                          blurRadius: 18,
                        ),
                      ],
                    ),
                    child: Icon(icon, color: Colors.white, size: 36),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.5,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  body,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.5,
                    color: Color(0xFF71515D),
                  ),
                ),
                if (action != null) ...[const SizedBox(height: 22), action!],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// The result of showDialog is available before its exit transition ends.
/// Wait for removal before callers dispose controllers used by the form.
Future<T?> showEditorDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) async {
  ModalRoute<dynamic>? route;
  final result = await showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: (dialog) {
      route = ModalRoute.of(dialog);
      return builder(dialog);
    },
  );
  await route?.completed;
  return result;
}
