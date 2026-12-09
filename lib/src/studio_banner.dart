part of '../main.dart';

/// Shows the studio heading and paints a patterned background behind it.
class StudioBanner extends StatelessWidget {
  const StudioBanner({
    super.key,
    required this.heading,
    required this.caption,
    this.welcome = false,
    this.compactGreeting = false,
  });
  final String heading;
  final String caption;
  final bool welcome;
  final bool compactGreeting;

  @override
  Widget build(BuildContext context) {
    final centered = welcome || compactGreeting;
    final banner = ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: BannerPaint())),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 22,
              vertical: welcome ? 34 : (compactGreeting ? 26 : 20),
            ),
            child: Column(
              crossAxisAlignment: centered
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Text(
                    heading,
                    textAlign: centered ? TextAlign.center : TextAlign.start,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: welcome ? 34 : 24,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  caption,
                  textAlign: centered ? TextAlign.center : TextAlign.start,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (compactGreeting) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: banner,
        ),
      );
    }
    if (!welcome || MediaQuery.disableAnimationsOf(context)) return banner;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      child: banner,
      builder: (context, progress, child) => Opacity(
        opacity: progress,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - progress)),
          child: child,
        ),
      ),
    );
  }
}

/// Draws the decorative banner pattern within the available canvas.
class BannerPaint extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff204897), Color(0xff176fc2), Color(0xff13a4a0)],
        ).createShader(rect),
    );
    final wave = Path()
      ..moveTo(0, size.height * .88)
      ..cubicTo(
        size.width * .30,
        size.height * .60,
        size.width * .65,
        size.height * 1.12,
        size.width,
        size.height * .61,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(wave, Paint()..color = const Color(0x307ddcff));
  }

  @override
  bool shouldRepaint(covariant BannerPaint oldDelegate) => false;
}
