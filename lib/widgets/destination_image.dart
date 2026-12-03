import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/storage/image_cache_service.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/app_icons.dart';
import '../data/models/destination.dart';

class DestinationImage extends StatefulWidget {
  const DestinationImage({
    super.key,
    required this.destination,
    this.borderRadius = BorderRadius.zero,
    this.showFallbackLabel = false,
  });

  final Destination destination;
  final BorderRadius borderRadius;
  final bool showFallbackLabel;

  @override
  State<DestinationImage> createState() => _DestinationImageState();
}

class _DestinationImageState extends State<DestinationImage> {
  Future<Uint8List?>? _future;
  Uint8List? _initial;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant DestinationImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.destination.imageUrl != widget.destination.imageUrl)
      _resolve();
  }

  void _resolve() {
    final url = widget.destination.imageUrl;
    if (url == null || url.isEmpty) {
      _future = null;
      _initial = null;
      return;
    }
    final cache = context.read<ImageCacheService>();
    _initial = cache.peek(url);
    _future = _initial != null ? null : cache.load(url);
  }

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (_initial != null) {
      child = _image(_initial!);
    } else if (_future == null) {
      child = _fallback(context);
    } else {
      child = FutureBuilder<Uint8List?>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done)
            return _shimmer(context);
          final bytes = snap.data;
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: bytes == null ? _fallback(context) : _image(bytes),
          );
        },
      );
    }
    return ClipRRect(borderRadius: widget.borderRadius, child: child);
  }

  Widget _image(Uint8List bytes) => Semantics(
        image: true,
        label: 'Photo of ${widget.destination.name}',
        child: Image.memory(
          bytes,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          gaplessPlayback: true,
          errorBuilder: (context, _, __) => _fallback(context),
        ),
      );

  Widget _shimmer(BuildContext context) => Container(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
      );

  Widget _fallback(BuildContext context) {
    final d = widget.destination;
    return Container(
      decoration:
          BoxDecoration(gradient: AppColors.categoryGradient(d.category.slug)),
      child: Stack(
        children: [
          Positioned(
            right: -24,
            bottom: -24,
            child: Icon(AppIcons.category(d.category.icon),
                size: 150, color: Colors.white.withValues(alpha: 0.16)),
          ),
          Center(
            child: Icon(AppIcons.category(d.category.icon),
                size: 40, color: Colors.white.withValues(alpha: 0.9)),
          ),
          if (widget.showFallbackLabel)
            Positioned(
              left: 16,
              top: 16,
              child: Text(d.category.name.toUpperCase(),
                  style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w600)),
            ),
        ],
      ),
    );
  }
}
