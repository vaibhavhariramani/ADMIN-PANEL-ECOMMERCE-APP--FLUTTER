import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'theme.dart';

Future<void> openPrivacyPolicy(BuildContext context) async {
  final ok = await launchUrl(Uri.parse('https://ecom-admin-demo-vh.web.app/privacy.html'),
      mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) toast(context, 'Could not open the page', error: true);
}

void toast(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? Brand.red : null,
    ));
}

String errorText(Object e) {
  final s = '$e';
  if (s.contains('permission-denied')) {
    return "You don't have permission to do this.";
  }
  return s.replaceFirst(RegExp(r'^\[[^\]]+\]\s*'), '').replaceFirst('Exception: ', '');
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  String action = 'Confirm',
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(
          style: destructive ? FilledButton.styleFrom(backgroundColor: Brand.red) : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok == true;
}

Future<String?> askText(
  BuildContext context, {
  required String title,
  required String label,
  String initial = '',
  TextInputType? keyboard,
  String action = 'Save',
}) {
  var value = initial;
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextFormField(
        initialValue: initial,
        autofocus: true,
        keyboardType: keyboard,
        decoration: InputDecoration(labelText: label),
        onChanged: (v) => value = v,
        onFieldSubmitted: (v) => Navigator.pop(context, v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, value.trim()), child: Text(action)),
      ],
    ),
  );
}

/// A button that shows a spinner and ignores taps while its action runs, and
/// reports failures, so no screen has to track that itself.
class BusyButton extends StatefulWidget {
  const BusyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.outlined = false,
    this.color,
    this.expand = false,
  });

  final String label;
  final Future<void> Function()? onPressed;
  final IconData? icon;
  final bool outlined;
  final Color? color;
  final bool expand;

  @override
  State<BusyButton> createState() => _BusyButtonState();
}

class _BusyButtonState extends State<BusyButton> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      await widget.onPressed!();
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (_busy)
          const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2))
        else if (widget.icon != null)
          Icon(widget.icon, size: 18),
        if (_busy || widget.icon != null) const SizedBox(width: 8),
        Flexible(child: Text(widget.label, overflow: TextOverflow.ellipsis)),
      ],
    );
    final onPressed = _busy || widget.onPressed == null ? null : _run;
    final button = widget.outlined
        ? OutlinedButton(
            style: widget.color == null
                ? null
                : OutlinedButton.styleFrom(foregroundColor: widget.color),
            onPressed: onPressed,
            child: child,
          )
        : FilledButton(
            style: widget.color == null
                ? null
                : FilledButton.styleFrom(backgroundColor: widget.color),
            onPressed: onPressed,
            child: child,
          );
    return widget.expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// Shimmering placeholder shown while data loads.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.rows = 6, this.height = 76});
  final int rows;
  final double height;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _anim =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.surfaceContainerHighest;
    final shine = Color.lerp(base, scheme.surface, 0.75)!;
    Widget bar(double width, double height) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6)),
        );
    return Semantics(
      label: 'Loading',
      child: AnimatedBuilder(
        animation: _anim,
        builder: (context, child) => ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (rect) {
            final x = _anim.value * 3 - 1.5;
            return LinearGradient(
              begin: Alignment(x - 1, 0),
              end: Alignment(x + 1, 0),
              colors: [base, shine, base],
            ).createShader(rect);
          },
          child: child,
        ),
        child: ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          itemCount: widget.rows,
          itemBuilder: (context, i) => SizedBox(
            height: widget.height,
            child: Row(children: [
              bar(48, 48),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [bar(double.infinity, 13), const SizedBox(height: 10), bar(140, 11)],
                ),
              ),
              const SizedBox(width: 40),
              bar(56, 16),
            ]),
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 40, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(height: 16),
          Text(title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!,
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
          ],
          if (action != null) ...[const SizedBox(height: 18), action!],
        ]),
      ),
    );
  }
}

/// Stream results with skeleton and error states. The stream is created once
/// so rebuilds don't re-subscribe and flash the skeleton.
class Live<T> extends StatefulWidget {
  const Live({super.key, required this.stream, required this.builder, this.skeleton});
  final Stream<T> Function() stream;
  final Widget Function(BuildContext context, T data) builder;
  final Widget? skeleton;

  @override
  State<Live<T>> createState() => _LiveState<T>();
}

class _LiveState<T> extends State<Live<T>> {
  late Stream<T> _stream = widget.stream();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<T>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return EmptyState(
            icon: Icons.cloud_off_rounded,
            title: "Couldn't load this",
            message: errorText(snapshot.error!),
            action: OutlinedButton(
              onPressed: () => setState(() => _stream = widget.stream()),
              child: const Text('Try again'),
            ),
          );
        }
        final data = snapshot.data;
        if (data == null) return widget.skeleton ?? const Skeleton();
        return widget.builder(context, data);
      },
    );
  }
}

/// Centres content and caps its width on wide screens.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.child, this.maxWidth = 1040});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}

class CardList<T> extends StatelessWidget {
  const CardList({super.key, required this.items, required this.itemBuilder, required this.empty});
  final List<T> items;
  final Widget Function(BuildContext, T) itemBuilder;
  final Widget empty;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return empty;
    return PageBody(
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, i) => itemBuilder(context, items[i]),
      ),
    );
  }
}

class CardGrid<T> extends StatelessWidget {
  const CardGrid(
      {super.key,
      required this.items,
      required this.itemBuilder,
      required this.empty,
      required this.tileHeight});
  final List<T> items;
  final Widget Function(BuildContext, T) itemBuilder;
  final Widget empty;
  final double tileHeight;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return empty;
    return PageBody(
      maxWidth: 1200,
      child: GridView.builder(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 220,
            mainAxisExtent: tileHeight,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10),
        itemCount: items.length,
        itemBuilder: (context, i) => itemBuilder(context, items[i]),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final s = status.toLowerCase();
    final color = s.contains('approved') || s.contains('complete') || s == 'active'
        ? Brand.green
        : s.contains('reject') || s.contains('cancel')
            ? Brand.red
            : s == 'pending' || s.contains('placed')
                ? Brand.amber
                : s == 'ended'
                    ? Colors.grey
                    : Brand.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        status.isEmpty ? '—' : status[0].toUpperCase() + status.substring(1),
        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class NetThumb extends StatelessWidget {
  const NetThumb(this.url, {super.key, this.size = 52, this.icon = Icons.image_outlined});
  final String url;
  final double size;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).colorScheme.surfaceContainerHighest;
    final fallback = Container(
        width: size, height: size, color: bg, child: Icon(icon, size: size * 0.45));
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: url.isEmpty
          ? fallback
          : CachedNetworkImage(
              imageUrl: url,
              width: size,
              height: size,
              fit: BoxFit.cover,
              memCacheWidth: (size * 3).round(),
              placeholder: (_, __) => Container(width: size, height: size, color: bg),
              errorWidget: (_, __, ___) => fallback,
            ),
    );
  }
}

/// A product picture filling its box, shown whole on white.
class NetPhoto extends StatelessWidget {
  const NetPhoto(this.url, {super.key});
  final String url;

  @override
  Widget build(BuildContext context) {
    const fallback = Icon(Icons.image_outlined, size: 36, color: Colors.black26);
    return ColoredBox(
      color: Colors.white,
      child: url.isEmpty
          ? fallback
          : CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.contain,
              memCacheWidth: 660,
              errorWidget: (_, __, ___) => fallback,
            ),
    );
  }
}

class SearchField extends StatefulWidget {
  const SearchField({super.key, required this.hint, required this.onChanged, this.trailing});
  final String hint;
  final ValueChanged<String> onChanged;
  final Widget? trailing;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  Timer? _pause;

  /// Filters once typing pauses, not on every key.
  void _changed(String v) {
    _pause?.cancel();
    _pause = Timer(const Duration(milliseconds: 200),
        () => widget.onChanged(v.trim().toLowerCase()));
  }

  @override
  void dispose() {
    _pause?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageBody(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: TextField(
            onChanged: _changed,
            decoration: InputDecoration(
              hintText: widget.hint,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: widget.trailing,
            ),
          ),
        ),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 20, 2, 10),
        child: Text(text,
            style:
                Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      );
}
