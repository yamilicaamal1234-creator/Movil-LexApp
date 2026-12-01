import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';

/// Foto del abogado. Si no tiene, la ocultó o no carga, muestra el ícono.
class LawyerAvatar extends StatelessWidget {
  final Object? photoUrl;
  final double radius;

  const LawyerAvatar({super.key, required this.photoUrl, this.radius = 28});

  @override
  Widget build(BuildContext context) {
    final url = photoUrl?.toString() ?? '';
    final size = radius * 2;
    final placeholder = Icon(
      Icons.person_outline,
      color: AppColors.textPrimary,
      size: radius * 1.2,
    );

    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.line,
      child: url.startsWith('http')
          ? ClipOval(
              child: Image.network(
                url,
                width: size,
                height: size,
                fit: BoxFit.cover,
                semanticLabel: 'Foto del abogado',
                // Las fotos pueden pesar varios MB: se decodifican a tamaño reducido.
                cacheWidth: (size * MediaQuery.devicePixelRatioOf(context) * 2)
                    .round(),
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child : placeholder,
                errorBuilder: (context, error, stackTrace) => placeholder,
              ),
            )
          : placeholder,
    );
  }
}
