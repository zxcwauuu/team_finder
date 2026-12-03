class Application {
  const Application({
    required this.id,
    required this.projectId,
    required this.applicant,
    required this.about,
    required this.skills,
    required this.status,
    this.contacts = '',
    this.projectTitle = '',
    this.ownerName,
    this.ownerContacts,
  });

  factory Application.fromJson(Map<String, dynamic> json) {
    return Application(
      id: json['id'] as int,
      projectId: json['projectId'] as int,
      applicant: json['applicant'] as String,
      about: json['about'] as String,
      skills: json['skills'] as String,
      status: json['status'] as String,
      contacts: json['contacts'] as String? ?? '',
      projectTitle: json['projectTitle'] as String? ?? 'Проект',
      ownerName: json['ownerName'] as String?,
      ownerContacts: json['ownerContacts'] as String?,
    );
  }

  final int id;
  final int projectId;
  final String applicant;
  final String about;
  final String skills;
  final String status;
  final String contacts;
  final String projectTitle;
  final String? ownerName;
  final String? ownerContacts;

  String get statusLabel => switch (status) {
        'PENDING' => 'На рассмотрении',
        'ACCEPTED' => 'Принята',
        'REJECTED' => 'Отклонена',
        'LEFT' => 'Покинул команду',
        'REMOVED' => 'Исключён из команды',
        _ => status,
      };
}
