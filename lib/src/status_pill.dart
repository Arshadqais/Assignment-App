part of '../main.dart';

/// Displays a compact status label and uses an amber fill for pending states.
class StatusPill extends StatelessWidget {
  const StatusPill(this.label, {super.key, this.pending = false});
  final String label;
  final bool pending;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: pending ? const Color(0xffffecac) : const Color(0xffcef2de),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: pending ? ink : const Color(0xff075b36),
      ),
    ),
  );
}
