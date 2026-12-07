import 'dart:convert';
import 'package:flutter/material.dart';

class PetImageWidget extends StatelessWidget {
  final bool cachePublica;
  final String fotoBase64;
  final String fotoUrl;
  final double? width;
  final double? height;
  final BoxFit fit;

  const PetImageWidget({
    super.key,
    this.cachePublica = false,
    this.fotoBase64 = '',
    this.fotoUrl = '',
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    if (width case final largura? when largura.isFinite) {
      return _imagem(context, largura);
    }
    return LayoutBuilder(
      builder: (context, constraints) => _imagem(
        context,
        constraints.hasBoundedWidth ? constraints.maxWidth : null,
      ),
    );
  }

  Widget _imagem(BuildContext context, double? largura) {
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final cacheWidth = largura != null && largura > 0
        ? (largura * pixelRatio).ceil().clamp(1, 2048).toInt()
        : null;
    if (fotoBase64.isNotEmpty) {
      try {
        return Image.memory(
          base64Decode(fotoBase64),
          width: width,
          height: height,
          fit: fit,
          cacheWidth: cacheWidth,
          errorBuilder: (context, error, stackTrace) => _placeholder(),
        );
      } catch (_) {
        if (fotoUrl.isEmpty) return _placeholder();
      }
    }

    if (fotoUrl.isNotEmpty) {
      return Image.network(
        fotoUrl,
        width: width,
        height: height,
        fit: fit,
        cacheWidth: cacheWidth,
        errorBuilder: (context, error, stackTrace) => _placeholder(),
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return SizedBox(
            width: width,
            height: height,
            child: const Center(child: CircularProgressIndicator()),
          );
        },
      );
    }

    return _placeholder();
  }

  Widget _placeholder() {
    return Container(
      width: width,
      height: height,
      color: const Color(0xFFD4CFCF),
      child: Icon(
        Icons.pets,
        size: (width ?? height ?? 80) / 2,
        color: const Color(0xFF7E7C79),
      ),
    );
  }
}
