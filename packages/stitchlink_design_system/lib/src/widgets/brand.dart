import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../tokens.dart';

const _package = 'stitchlink_design_system';

/// A line icon from the design asset pack, tinted by the surrounding icon theme.
class SlIcon extends StatelessWidget {
  const SlIcon(this.name, {super.key, this.size, this.color});

  final String name;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final tint = color ?? theme.color ?? Theme.of(context).colorScheme.primary;
    return SvgPicture.asset(
      'assets/icons/$name.svg',
      package: _package,
      width: size ?? theme.size ?? 22,
      height: size ?? theme.size ?? 22,
      colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
    );
  }
}

/// The tailoring illustrations of the asset pack.
enum SlArtwork { sewingMachine, mannequin, thread, fabricRolls, tape, pinCushion }

const _artFiles = {
  SlArtwork.sewingMachine: 'sewing_machine',
  SlArtwork.mannequin: 'mannequin',
  SlArtwork.thread: 'thread',
  SlArtwork.fabricRolls: 'fabric_rolls',
  SlArtwork.tape: 'tape',
  SlArtwork.pinCushion: 'pin_cushion',
};

/// One illustration, decorative only.
class SlArt extends StatelessWidget {
  const SlArt(this.art, {super.key, this.height = 160});

  final SlArtwork art;
  final double height;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/art/${_artFiles[art]}.png',
    package: _package,
    height: height,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );
}

/// Needle-and-thread mark.
class SlMark extends StatelessWidget {
  const SlMark({super.key, this.size = 32, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _MarkPainter(color ?? SlColors.primary));
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 8 * s;
    canvas.drawLine(Offset(14 * s, 92 * s), Offset(70 * s, 28 * s), paint);
    final loop = Path()
      ..moveTo(66 * s, 32 * s)
      ..cubicTo(36 * s, 20 * s, 42 * s, -2 * s, 62 * s, 9 * s)
      ..cubicTo(72 * s, 15 * s, 74 * s, 26 * s, 66 * s, 32 * s)
      ..cubicTo(80 * s, 6 * s, 100 * s, 14 * s, 90 * s, 28 * s)
      ..cubicTo(84 * s, 36 * s, 74 * s, 36 * s, 66 * s, 32 * s);
    canvas.drawPath(loop, paint..strokeWidth = 6 * s);
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.color != color;
}

class SlLogo extends StatelessWidget {
  const SlLogo({super.key, this.height = 32, this.color, this.caption, this.stacked = false});

  final double height;
  final Color? color;
  final String? caption;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? Theme.of(context).colorScheme.primary;
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: stacked ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text(
          'StitchLink',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontFamilyFallback: const ['Times New Roman', 'serif'],
            fontWeight: FontWeight.w700,
            fontSize: height * 0.75,
            height: 1.1,
            color: tint,
          ),
        ),
        if (caption != null)
          Text(
            caption!,
            style: TextStyle(fontSize: height * 0.36, color: tint, fontWeight: FontWeight.w600),
          ),
      ],
    );
    final children = [SlMark(size: height, color: tint), SizedBox(width: height * 0.2, height: height * 0.2), words];
    return Semantics(
      label: 'StitchLink',
      excludeSemantics: true,
      // Shrinks as one mark rather than overflowing narrow bars or large text settings.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: stacked
            ? Column(mainAxisSize: MainAxisSize.min, children: children)
            : Row(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}
