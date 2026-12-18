part of '../home_page.dart';

class _TypeChip extends StatelessWidget {
  final String label;
  final bool small;

  const _TypeChip({required this.label, this.small = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: small ? 8 : 12,
        vertical: small ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: small ? const Color(0xCC0B0B0C) : const Color(0x334A6FC3),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: small ? const Color(0x33FFFFFF) : AppColors.lightBlue,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: small ? Colors.white : AppColors.lightBlue,
          fontSize: small ? 10.5 : 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Tombol di hero. [filled] = tombol utama, selain itu tombol garis tepi.
class _HeroButton extends StatelessWidget {
  final String label;
  final bool filled;
  final VoidCallback onTap;

  const _HeroButton({
    required this.label,
    required this.filled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: filled ? AppColors.lightBlue : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: filled ? AppColors.lightBlue : const Color(0x66FFFFFF),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: filled ? const Color(0xFF0B0B0C) : Colors.white,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

/// Panah kiri/kanan di hero.
class _HeroArrow extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _HeroArrow({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0x660B0B0C),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0x33FFFFFF)),
          ),
          child: Icon(icon, color: Colors.white, size: 28),
        ),
      ),
    );
  }
}
