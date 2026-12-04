part of '../main.dart';

/// Groups related findings under a colored heading and icon.
class FindingsSection extends StatelessWidget {
  const FindingsSection({
    super.key,
    required this.label,
    required this.icon,
    required this.foreground,
    required this.background,
    required this.children,
  });

  final String label;
  final IconData icon;
  final Color foreground;
  final Color background;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: foreground.withValues(alpha: .25)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: foreground, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: foreground,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...children,
      ],
    ),
  );
}

/// Pairs a location label with selectable evidence text.
class FindingExcerpt extends StatelessWidget {
  const FindingExcerpt({
    super.key,
    required this.location,
    required this.excerpt,
  });
  final String location;
  final String excerpt;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(location, style: const TextStyle(fontWeight: FontWeight.w700)),
        SelectableText(excerpt),
      ],
    ),
  );
}
