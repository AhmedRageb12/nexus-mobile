import 'package:material_ui/material_ui.dart';
import 'package:nexus/utils/app_theme.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    required this.imageUrl,
    this.size = 48,
    this.online = false,
    this.border = false,
    super.key,
  });
  final String imageUrl;
  final double size;
  final bool online;
  final bool border;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(border ? 2 : 0),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: border ? Border.all(color: violet, width: 1.5) : null,
        ),
        child: ClipOval(
          child: imageUrl.isEmpty
              ? _placeholder()
              : Image.network(
                  imageUrl,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _placeholder(),
                ),
        ),
      ),
      if (online)
        Positioned(
          right: 0,
          bottom: 1,
          child: Container(
            width: size * .24,
            height: size * .24,
            decoration: BoxDecoration(
              color: const Color(0xFF3BC58A),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
        ),
    ],
  );

  Widget _placeholder() => Container(
    color: const Color(0xFFE9E6FF),
    alignment: Alignment.center,
    child: Icon(Icons.person_rounded, size: size * .52, color: violet),
  );
}
