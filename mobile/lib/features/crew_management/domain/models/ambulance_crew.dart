import 'crew_member.dart';

class AmbulanceCrew {
  final String ambulanceId;
  final String ambulanceRegistration;
  final String ambulanceLabel;
  final bool hasAssignedTeam;
  final int teamCount;
  final String compositionSummary;
  final List<CrewMember> members;

  const AmbulanceCrew({
    required this.ambulanceId,
    required this.ambulanceRegistration,
    required this.ambulanceLabel,
    required this.hasAssignedTeam,
    required this.teamCount,
    required this.compositionSummary,
    required this.members,
  });

  factory AmbulanceCrew.fromJson(Map<String, dynamic> json) {
    var rawMembers = json['members'] as List? ?? [];
    List<CrewMember> memberList = rawMembers.map((m) => CrewMember.fromJson(m)).toList();

    return AmbulanceCrew(
      ambulanceId: json['ambulanceId'] ?? '',
      ambulanceRegistration: json['ambulanceRegistration'] ?? '',
      ambulanceLabel: json['ambulanceLabel'] ?? '',
      hasAssignedTeam: json['hasAssignedTeam'] ?? memberList.isNotEmpty,
      teamCount: json['teamCount'] ?? memberList.length,
      compositionSummary: json['compositionSummary'] ?? 'Aucune équipe',
      members: memberList,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'ambulanceId': ambulanceId,
      'ambulanceRegistration': ambulanceRegistration,
      'ambulanceLabel': ambulanceLabel,
      'hasAssignedTeam': hasAssignedTeam,
      'teamCount': teamCount,
      'compositionSummary': compositionSummary,
      'members': members.map((m) => m.toJson()).toList(),
    };
  }
}
