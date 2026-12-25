import 'dart:async';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';

class AppointmentSearchBar extends StatefulWidget {
  const AppointmentSearchBar({
    super.key,
    required this.initialQuery,
    required this.onSearchChanged,
    required this.onOpenFilterSheet,
    required this.activeFilterCount,
  });

  final String? initialQuery;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onOpenFilterSheet;
  final int activeFilterCount;

  @override
  State<AppointmentSearchBar> createState() => _AppointmentSearchBarState();
}

class _AppointmentSearchBarState extends State<AppointmentSearchBar> {
  late final TextEditingController _controller;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery ?? '');
  }

  @override
  void didUpdateWidget(covariant AppointmentSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialQuery != _controller.text && _debounceTimer == null) {
      _controller.text = widget.initialQuery ?? '';
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onTextChanged(String val) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      widget.onSearchChanged(val.trim());
      _debounceTimer = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            onChanged: _onTextChanged,
            decoration: InputDecoration(
              hintText: 'Rechercher par hôpital ou service…',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _controller.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () {
                        _controller.clear();
                        widget.onSearchChanged('');
                      },
                    )
                  : null,
              contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.x3, vertical: AppSpace.x3),
            ),
          ),
        ),
        const SizedBox(width: AppSpace.x2),
        Stack(
          clipBehavior: Clip.none,
          children: [
            IconButton.outlined(
              icon: Icon(
                Icons.tune_rounded,
                color: widget.activeFilterCount > 0 ? c.action : c.ink,
              ),
              style: IconButton.styleFrom(
                side: BorderSide(
                  color: widget.activeFilterCount > 0 ? c.action : c.line,
                  width: widget.activeFilterCount > 0 ? 1.5 : 1.0,
                ),
                padding: const EdgeInsets.all(12),
              ),
              onPressed: widget.onOpenFilterSheet,
              tooltip: 'Filtres avancés',
            ),
            if (widget.activeFilterCount > 0)
              Positioned(
                top: -4,
                right: -4,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: c.action,
                    shape: BoxShape.circle,
                  ),
                  constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                  child: Text(
                    '${widget.activeFilterCount}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
