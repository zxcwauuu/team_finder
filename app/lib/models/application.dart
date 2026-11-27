class Application {
  const Application({
    required this.id,
    required this.projectId,
    required this.applicant,
    required this.about,
    required this.skills,
    required this.status,
  });

  factory Application.fromJson(Map<String, dynamic> json) {
    return Application(
      id: json['id'] as int,
      projectId: json['projectId'] as int,
      applicant: json['applicant'] as String,
      about: json['about'] as String,
      skills: json['skills'] as String,
      status: json['status'] as String,
    );
  }

  final int id;
  final int projectId;
  final String applicant;
  final String about;
  final String skills;
  final String status;
}
