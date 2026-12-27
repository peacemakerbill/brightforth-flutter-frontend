import 'package:material_ui/material_ui.dart';
import '../network/api.dart';
import 'friendly.dart';

/// What a message is about, which decides its colour: green for done, red for a refusal or a failure, amber for something to check, blue for a note.
enum ToastKind { success, error, warning, info }

class ToastItem {
  ToastItem(this.id, this.kind, this.title, this.text);
  final int id;
  final ToastKind kind;
  final String title;
  final String text;
}

/// The messages on screen. They live above every page, panel and dialog, so none is ever hidden behind one.
class Toasts {
  static final ValueNotifier<List<ToastItem>> items =
      ValueNotifier<List<ToastItem>>(const []);
  static int _next = 0;

  /// Newest first, at most five at once, and the same message is not shown twice at the same time.
  static void show(String text, {ToastKind? kind, String? title}) {
    final said = kind == ToastKind.info ? text.trim() : friendly(text);
    if (said.isEmpty) return;
    final (k, t) = kind == null ? _classify(said) : (kind, title ?? _name(kind));
    // After the current work, so a message asked for while a screen is being built cannot disturb it.
    Future.microtask(() {
      final now = items.value;
      if (now.any((x) => x.text == said && x.kind == k)) return;
      items.value = [ToastItem(_next++, k, title ?? t, said), ...now]
          .take(5)
          .toList(growable: false);
    });
  }

  static void remove(int id) =>
      items.value = [for (final x in items.value) if (x.id != id) x];

  static String _name(ToastKind k) => switch (k) {
        ToastKind.success => 'Success',
        ToastKind.error => 'Error',
        ToastKind.warning => 'Warning',
        ToastKind.info => 'Note',
      };

  /// Errors from the server are told apart by their status. Other words are read for what they say.
  static (ToastKind, String) _classify(String text) {
    if (text == Api.lastText) {
      final s = Api.lastStatus;
      if (s == null) return (ToastKind.error, 'No connection');
      return switch (s) {
        401 => (ToastKind.error, 'Unauthorized'),
        403 => (ToastKind.error, 'Not allowed'),
        404 => (ToastKind.error, 'Not found'),
        408 => (ToastKind.error, 'Timed out'),
        400 || 409 || 422 => (ToastKind.warning, 'Check this'),
        429 => (ToastKind.warning, 'Slow down'),
        >= 500 => (ToastKind.error, 'Server error'),
        _ => (ToastKind.error, 'Error'),
      };
    }
    final low = text.toLowerCase();
    bool has(List<String> words) => words.any(low.contains);
    if (has(const [
      'could not',
      'cannot',
      'can not',
      'failed',
      'not allowed',
      'unable',
      'error',
      'denied',
      'invalid',
      'wrong',
      'expired',
      'forbidden',
      'unauthor',
      'not found',
    ])) {
      return (ToastKind.error, 'Error');
    }
    if (has(const [
      'please',
      'enter ',
      'choose ',
      'select ',
      'must ',
      'required',
      'at least',
      'too short',
      'too long',
      'do not match',
      'does not match',
    ])) {
      return (ToastKind.warning, 'Check this');
    }
    if (has(const [
      'nothing was changed',
      'nothing to',
      'opening',
      'checking',
      'sending',
      'loading',
      'starting',
      'cancelled',
      'canceled',
    ])) {
      return (ToastKind.info, 'Note');
    }
    return (ToastKind.success, 'Success');
  }
}

const _green = Color(0xFF51A351);
const _red = Color(0xFFBD362F);
const _blue = Color(0xFF2F96B4);
const _amber = Color(0xFFF89406);

Color _colorOf(ToastKind k) => switch (k) {
      ToastKind.success => _green,
      ToastKind.error => _red,
      ToastKind.warning => _amber,
      ToastKind.info => _blue,
    };

IconData _iconOf(ToastKind k) => switch (k) {
      ToastKind.success => Icons.check_circle_outline,
      ToastKind.error => Icons.error_outline,
      ToastKind.warning => Icons.warning_amber_outlined,
      ToastKind.info => Icons.info_outline,
    };

/// Where the messages are drawn: the top right of the window, or across the top on a phone. Put it over the whole app.
class ToastLayer extends StatelessWidget {
  const ToastLayer({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<List<ToastItem>>(
        valueListenable: Toasts.items,
        builder: (context, list, _) {
          if (list.isEmpty) return const SizedBox.shrink();
          final width = MediaQuery.sizeOf(context).width;
          final narrow = width < 600;
          return SafeArea(
            child: Align(
              alignment: narrow ? Alignment.topCenter : Alignment.topRight,
              child: Padding(
                padding: EdgeInsets.all(narrow ? 10 : 16),
                child: ConstrainedBox(
                  constraints:
                      BoxConstraints(maxWidth: narrow ? width - 20 : 380),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final t in list)
                            Padding(
                              key: ValueKey(t.id),
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _ToastCard(item: t),
                            ),
                        ]),
                  ),
                ),
              ),
            ),
          );
        },
      );
}

class _ToastCard extends StatefulWidget {
  const _ToastCard({required this.item});
  final ToastItem item;

  @override
  State<_ToastCard> createState() => _ToastCardState();
}

class _ToastCardState extends State<_ToastCard>
    with SingleTickerProviderStateMixin {
  // Five seconds on screen, and a second more once the pointer has left, as in toastr.
  static const _stay = 5000;
  static const _extra = 1000;
  late final AnimationController clock = AnimationController(
      vsync: this, duration: const Duration(milliseconds: _stay));
  bool shown = false;
  bool hovering = false;

  @override
  void initState() {
    super.initState();
    clock.addStatusListener((s) {
      if (s == AnimationStatus.completed) close();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => shown = true);
      clock.forward();
    });
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  Future<void> close() async {
    if (!mounted) return;
    setState(() => shown = false);
    await Future<void>.delayed(const Duration(milliseconds: 260));
    Toasts.remove(widget.item.id);
  }

  void enter() {
    hovering = true;
    clock.stop();
    setState(() {});
  }

  void leave() {
    hovering = false;
    final floor = 1 - _extra / _stay;
    if (clock.value < floor) clock.value = floor;
    clock.forward();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.item;
    final color = _colorOf(t.kind);
    return MouseRegion(
      onEnter: (_) => enter(),
      onExit: (_) => leave(),
      child: AnimatedSlide(
        offset: shown ? Offset.zero : const Offset(0.15, 0),
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
        child: AnimatedOpacity(
          opacity: shown ? (hovering ? 1 : 0.95) : 0,
          duration: const Duration(milliseconds: 240),
          child: Semantics(
            liveRegion: true,
            label: '${t.title}. ${t.text}',
            child: Container(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(4),
                boxShadow: const [
                  BoxShadow(
                      color: Color(0x55000000),
                      blurRadius: 12,
                      offset: Offset(0, 2)),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 13, 8, 12),
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(_iconOf(t.kind), color: Colors.white, size: 24),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(t.title,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700)),
                                const SizedBox(height: 2),
                                Text(t.text,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13.5,
                                        height: 1.35)),
                              ]),
                        ),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: close,
                          child: const Padding(
                            padding: EdgeInsets.fromLTRB(8, 0, 4, 8),
                            child: Icon(Icons.close,
                                size: 18, color: Colors.white70),
                          ),
                        ),
                      ]),
                ),
                AnimatedBuilder(
                  animation: clock,
                  builder: (context, _) => Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: (1 - clock.value).clamp(0.0, 1.0),
                      child: Container(
                          height: 4, color: const Color(0x66000000)),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
