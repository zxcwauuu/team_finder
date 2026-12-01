class TeamNotification {
  const TeamNotification({
    required this.type,
    required this.projectTitle,
    required this.actorName,
    required this.createdAt,
    this.memberName,
    this.reason,
  });

  factory TeamNotification.fromJson(Map<String, dynamic> json) =>
      TeamNotification(
        type: json['type'] as String,
        projectTitle: json['projectTitle'] as String,
        actorName: json['actorName'] as String,
        memberName: json['memberName'] as String?,
        reason: json['reason'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );

  final String type;
  final String projectTitle;
  final String actorName;
  final String? memberName;
  final String? reason;
  final DateTime createdAt;

  String get description => switch (type) {
        'APPLICATION_RECEIVED' => 'Новая заявка от пользователя $actorName',
        'APPLICATION_ACCEPTED' => 'Твою заявку приняли',
        'MEMBER_REMOVED' => 'Участника $memberName исключили из команды',
        'MEMBER_LEFT' => 'Участник $memberName покинул команду',
        _ => 'Обновление проекта',
      };
}
