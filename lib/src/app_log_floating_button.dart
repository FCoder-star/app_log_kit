import 'package:flutter/material.dart';

class AppLogFloatingButton extends StatefulWidget {
  const AppLogFloatingButton({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  State<AppLogFloatingButton> createState() => _AppLogFloatingButtonState();
}

class _AppLogFloatingButtonState extends State<AppLogFloatingButton> {
  Offset _offset = const Offset(16, 120);

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: _offset.dx,
      top: _offset.dy,
      child: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanUpdate: (details) {
            final size = MediaQuery.sizeOf(context);
            setState(() {
              _offset = Offset(
                (_offset.dx + details.delta.dx).clamp(0, size.width - 56),
                (_offset.dy + details.delta.dy).clamp(0, size.height - 56),
              );
            });
          },
          onTap: () {
            widget.onTap?.call();
          },
          child: const Material(
            color: Colors.black87,
            elevation: 8,
            shape: CircleBorder(),
            child: SizedBox(
              width: 52,
              height: 52,
              child: Icon(
                Icons.article_outlined,
                color: Colors.white,
                size: 24,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
