import 'package:flutter/material.dart';
import 'captain_locale.dart';

class AcceptOrderSlider extends StatefulWidget {
  const AcceptOrderSlider({super.key, required this.onAccept, this.busy = false, this.enabled = true});
  final VoidCallback onAccept;
  final bool busy, enabled;
  @override State<AcceptOrderSlider> createState() => _AcceptOrderSliderState();
}

class _AcceptOrderSliderState extends State<AcceptOrderSlider> {
  double progress = 0;
  bool submitted = false;
  bool get enabled => widget.enabled && !widget.busy && !submitted;
  @override void didUpdateWidget(AcceptOrderSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.busy && !widget.busy) { submitted = false; progress = 0; }
    if (!widget.enabled) { submitted = false; progress = 0; }
  }
  void finish() {
    if (!enabled) return;
    final complete = progress >= .8;
    setState(() { progress = complete ? 1 : 0; submitted = complete; });
    if (complete) widget.onAccept();
  }
  @override Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final travel = (constraints.maxWidth - 58).clamp(0.0, double.infinity);
    return Semantics(button: true, enabled: enabled,
      label: 'Accept Order', onTap: enabled ? () { setState(() => progress = 1); finish(); } : null,
      excludeSemantics: true, child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: enabled ? (details) {
          if (travel <= 0) return;
          setState(() => progress = (progress + details.delta.dx / travel).clamp(0, 1));
        } : null,
        onHorizontalDragEnd: enabled ? (_) => finish() : null,
        onHorizontalDragCancel: () { if (!submitted) setState(() => progress = 0); },
        child: Opacity(opacity: widget.enabled ? 1 : .5, child: Container(height: 58,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(32),
            gradient: const LinearGradient(colors: [Color(0xFF00C6AD), Color(0xFF003C83)])),
          child: Stack(alignment: Alignment.center, children: [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 62), child: CaptainText(
              widget.busy || submitted ? 'Accepting…' : 'Swipe Right to Accept',
              textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14))),
            Positioned(left: 2 + travel * progress, top: 2, child: Container(width: 54, height: 54,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: widget.busy || submitted ? const Padding(padding: EdgeInsets.all(15), child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.keyboard_double_arrow_right, color: Color(0xFF00B49F)))),
          ]))),
      ));
  });
}
