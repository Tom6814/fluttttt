import 'package:flutter/material.dart';

import '../widgets/lazy_network_image.dart';

class FullscreenImageScreen extends StatelessWidget {
  final String url;
  final String title;
  final int? width;
  final int? height;

  const FullscreenImageScreen({
    super.key,
    required this.url,
    required this.title,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final wh = (width != null && height != null) ? ' $width×$height' : '';
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('$title$wh', style: const TextStyle(color: Colors.white)),
      ),
      body: Center(
        child: InteractiveViewer(
          panEnabled: true,
          scaleEnabled: false,
          child: LazyNetworkImage(
            url: url,
            fit: BoxFit.contain,
            cacheWidth: null,
          ),
        ),
      ),
    );
  }
}
