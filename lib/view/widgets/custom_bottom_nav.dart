import 'package:flutter/material.dart';

class CustomBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const CustomBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final compacto = MediaQuery.sizeOf(context).width < 340;
    return Material(
      color: const Color(0xFFF9A86B),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
      elevation: 12,
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _buildNavItem(Icons.home, 'Início', 0, compacto)),
              Expanded(child: _buildNavItem(Icons.pets, 'Pets', 1, compacto)),
              Expanded(child: _buildNavItem(Icons.add, 'Anunciar', 2, compacto)),
              Expanded(child: _buildNavItem(Icons.person_outline, 'Perfil', 3, compacto)),
              Expanded(child: _buildNavItem(Icons.settings, 'Config.', 4, compacto)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, int index, bool compacto) {
    final isSelected = currentIndex == index;
    final isCenter = index == 2;

    return Semantics(
      button: true,
      selected: isSelected,
      child: InkWell(
        onTap: () => onTap(index),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: compacto ? 42 : 48,
                child: Center(
                  child: isCenter
                      ? Container(
                          width: compacto ? 38 : 46,
                          height: compacto ? 38 : 46,
                          decoration: const BoxDecoration(
                            color: Color(0xFF4285F4),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.add, color: Colors.white, size: 30),
                        )
                      : Icon(icon, color: Colors.white, size: 28),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: compacto ? 11 : 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
