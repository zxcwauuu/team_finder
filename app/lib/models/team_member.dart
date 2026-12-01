class TeamMember {
  const TeamMember({required this.applicationId, required this.displayName});

  factory TeamMember.fromJson(Map<String, dynamic> json) => TeamMember(
        applicationId: json['applicationId'] as int,
        displayName: json['displayName'] as String,
      );

  final int applicationId;
  final String displayName;
}
