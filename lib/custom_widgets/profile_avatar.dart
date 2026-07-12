import 'dart:io';

import 'package:flutter/material.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.imagePath,
    this.radius = 28,
    this.onTap,
    this.showEditBadge = false,
  });

  final String imagePath;
  final double radius;
  final VoidCallback? onTap;
  final bool showEditBadge;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(imagePath);
    final localFile = uri?.scheme == 'file'
        ? File.fromUri(uri!)
        : File(imagePath);
    final hasLocalFile =
        !imagePath.startsWith('http') && localFile.existsSync();
    final ImageProvider imageProvider;
    if (imagePath.startsWith('http')) {
      imageProvider = NetworkImage(imagePath);
    } else if (hasLocalFile) {
      imageProvider = FileImage(localFile);
    } else {
      imageProvider = const NetworkImage(
        'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?auto=format&fit=crop&w=200&q=80',
      );
    }

    final avatar = Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(radius: radius, backgroundImage: imageProvider),
        if (showEditBadge)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: radius * 0.78,
              height: radius * 0.78,
              decoration: BoxDecoration(
                color: const Color(0xFF1877F2),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Icon(
                Icons.edit_rounded,
                color: Colors.white,
                size: radius * 0.38,
              ),
            ),
          ),
      ],
    );

    if (onTap == null) return avatar;

    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: avatar,
    );
  }
}
