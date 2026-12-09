part of '../main.dart';

/// Applies consistent spacing and decoration around a child widget.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.flagged = false});
  final Widget child;
  final bool flagged;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      color: flagged ? const Color(0xffffedef) : Colors.white,
      border: Border.all(color: flagged ? warning : stroke),
      borderRadius: BorderRadius.circular(16),
    ),
    child: child,
  );
}

/// Builds a styled single-line or multiline text input.
Widget field(
  String label,
  TextEditingController controller, {
  int lines = 1,
  FocusNode? focusNode,
  ValueChanged<String>? onChanged,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: TextField(
    controller: controller,
    focusNode: focusNode,
    maxLines: lines,
    keyboardType: lines > 1 ? TextInputType.multiline : TextInputType.text,
    textInputAction: lines > 1 ? TextInputAction.newline : null,
    onChanged: onChanged,
    decoration: InputDecoration(
      labelText: label,
      alignLabelWithHint: lines > 1,
    ),
  ),
);

/// Builds a section title with consistent spacing.
Widget title(String text) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: Text(
    text,
    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
  ),
);

/// Gives headings placed over the campus photo a solid, readable surface.
Widget portalHeading(String text, IconData icon) => Align(
  alignment: Alignment.centerLeft,
  child: Container(
    constraints: const BoxConstraints(maxWidth: 340),
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    decoration: BoxDecoration(
      color: const Color(0xff092957),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Icon(icon, color: Colors.white, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    ),
  ),
);

mixin RequestState<T extends StatefulWidget> on State<T> {
  bool pending = false;
  String? issue;

  Future<void> run(Future<void> Function() action) async {
    setState(() {
      pending = true;
      issue = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted)
        setState(() => issue = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => pending = false);
    }
  }

  /// Shows the progress or error for the current request.
  Widget status() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (pending) const LinearProgressIndicator(),
      if (issue != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(issue!, style: const TextStyle(color: Color(0xffa42e37))),
        ),
    ],
  );
}

/// Gives application dialogs the same navy heading and white content surface.
class StudioDialog extends StatelessWidget {
  const StudioDialog({
    super.key,
    required this.title,
    required this.content,
    required this.actions,
  });

  final Widget title;
  final Widget content;
  final List<Widget> actions;

  static const headerColor = Color(0xff062550);

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    clipBehavior: Clip.antiAlias,
    titlePadding: EdgeInsets.zero,
    title: ColoredBox(
      color: headerColor,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
        child: DefaultTextStyle.merge(
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
          child: title,
        ),
      ),
    ),
    contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
    content: content,
    actionsPadding: const EdgeInsets.fromLTRB(20, 8, 24, 18),
    actions: actions,
  );
}
