import 'package:flutter/material.dart';

import '../../../core/theme/widgets.dart';
import '../../intervention_reports/presentation/reports_tab.dart';
import 'crew_tab.dart';

/// Onglet E6 de l'espace équipe : rapports d'intervention et composition des équipages.
class CrewAndReportsTab extends StatefulWidget {
  const CrewAndReportsTab({super.key});

  @override
  State<CrewAndReportsTab> createState() => _CrewAndReportsTabState();
}

class _CrewAndReportsTabState extends State<CrewAndReportsTab> {
  int _segment = 0;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.only(top: AppSpace.x4),
        child: ContentFrame(
          child: SegmentBar(
            labels: const ['Rapports', 'Équipages'],
            selected: _segment,
            onSelected: (i) => setState(() => _segment = i),
          ),
        ),
      ),
      Expanded(child: _segment == 0 ? const ReportsTab() : const CrewTab()),
    ],
  );
}
