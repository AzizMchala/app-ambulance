import 'package:flutter/material.dart';

class StatusBadge extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final Color textColor;
  final IconData? icon;

  const StatusBadge({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.textColor,
    this.icon,
  });

  factory StatusBadge.draft() {
    return const StatusBadge(
      label: "Brouillon",
      backgroundColor: Color(0xFFFFF3E0),
      textColor: Color(0xFFE65100),
      icon: Icons.edit_note_rounded,
    );
  }

  factory StatusBadge.submitted() {
    return const StatusBadge(
      label: "Soumis à l'hôpital",
      backgroundColor: Color(0xE8E8F5E9),
      textColor: Color(0xFF2E7D32),
      icon: Icons.check_circle_rounded,
    );
  }

  factory StatusBadge.activeTeam() {
    return const StatusBadge(
      label: "Équipe assignée",
      backgroundColor: Color(0xFFE3F2FD),
      textColor: Color(0xFF1565C0),
      icon: Icons.people_alt_rounded,
    );
  }

  factory StatusBadge.noTeam() {
    return const StatusBadge(
      label: "Aucune équipe",
      backgroundColor: Color(0xFFFFEBEE),
      textColor: Color(0xFFC62828),
      icon: Icons.person_off_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: textColor),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
